import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:view_once/view_once.dart';

void main() {
  late int openedCount;
  late List<ViewOnceCloseReason> closeReasons;

  setUp(() {
    openedCount = 0;
    closeReasons = [];
  });

  Widget buildViewOnce({
    bool consumed = false,
    bool closeOnBackground = true,
    Duration duration = const Duration(seconds: 10),
  }) {
    return MaterialApp(
      home: Scaffold(
        body: ViewOnce(
          duration: duration,
          consumed: consumed,
          closeOnBackground: closeOnBackground,
          onOpened: () => openedCount++,
          onClosed: closeReasons.add,
          sealedBuilder: (context, open) =>
              TextButton(onPressed: open, child: const Text('Tap to view')),
          contentBuilder: (context, remaining, close) => Column(
            children: [
              ViewOnceProgressBar(remaining: remaining),
              const Text('Secret'),
              TextButton(onPressed: close, child: const Text('Close')),
            ],
          ),
          consumedBuilder: (context) => const Text('Opened'),
        ),
      ),
    );
  }

  group('ViewOnce', () {
    testWidgets('starts sealed', (tester) async {
      await tester.pumpWidget(buildViewOnce());

      expect(find.text('Tap to view'), findsOneWidget);
      expect(find.text('Secret'), findsNothing);
      expect(openedCount, 0);
    });

    testWidgets('starts consumed when consumed is true', (tester) async {
      await tester.pumpWidget(buildViewOnce(consumed: true));

      expect(find.text('Opened'), findsOneWidget);
      expect(find.text('Tap to view'), findsNothing);
    });

    testWidgets('opens, then closes when the time is up', (tester) async {
      await tester.pumpWidget(buildViewOnce());

      await tester.tap(find.text('Tap to view'));
      await tester.pump();
      expect(find.text('Secret'), findsOneWidget);
      expect(openedCount, 1);

      await tester.pump(const Duration(seconds: 9));
      expect(find.text('Secret'), findsOneWidget);

      // The countdown reports "done" on the first frame after 10 seconds.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('Secret'), findsNothing);
      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.timeout]);
    });

    testWidgets('remaining goes from 1.0 to 0.0', (tester) async {
      await tester.pumpWidget(buildViewOnce());
      await tester.tap(find.text('Tap to view'));
      await tester.pump();

      double remaining() {
        final bar = tester.widget<ViewOnceProgressBar>(
          find.byType(ViewOnceProgressBar),
        );
        return (bar.listenable as Animation<double>).value;
      }

      expect(remaining(), 1.0);
      await tester.pump(const Duration(seconds: 5));
      expect(remaining(), closeTo(0.5, 0.01));
    });

    testWidgets('close callback closes early', (tester) async {
      await tester.pumpWidget(buildViewOnce());
      await tester.tap(find.text('Tap to view'));
      await tester.pump();

      await tester.tap(find.text('Close'));
      await tester.pump();

      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.closed]);

      // The countdown is stopped, so no second close is reported.
      await tester.pump(const Duration(seconds: 20));
      expect(closeReasons, [ViewOnceCloseReason.closed]);
    });

    testWidgets('closes when the app leaves the foreground', (tester) async {
      await tester.pumpWidget(buildViewOnce());
      await tester.tap(find.text('Tap to view'));
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();

      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.background]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('stays open in the background when closeOnBackground is false',
        (tester) async {
      await tester.pumpWidget(buildViewOnce(closeOnBackground: false));
      await tester.tap(find.text('Tap to view'));
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('Secret'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('cannot be opened twice', (tester) async {
      late VoidCallback savedOpen;
      await tester.pumpWidget(
        MaterialApp(
          home: ViewOnce(
            duration: const Duration(seconds: 1),
            onOpened: () => openedCount++,
            sealedBuilder: (context, open) {
              savedOpen = open;
              return const Text('Sealed');
            },
            contentBuilder: (context, remaining, close) => const Text('Open'),
            consumedBuilder: (context) => const Text('Opened'),
          ),
        ),
      );

      savedOpen();
      await tester.pump();
      savedOpen();
      await tester.pump(const Duration(seconds: 2));
      savedOpen();
      await tester.pump();

      expect(find.text('Opened'), findsOneWidget);
      expect(openedCount, 1);
    });

    testWidgets('becomes consumed when consumed changes to true while sealed',
        (tester) async {
      await tester.pumpWidget(buildViewOnce());
      await tester.pumpWidget(buildViewOnce(consumed: true));

      expect(find.text('Opened'), findsOneWidget);
    });

    testWidgets('does not throw when removed while open', (tester) async {
      await tester.pumpWidget(buildViewOnce());
      await tester.tap(find.text('Tap to view'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));

      expect(closeReasons, isEmpty);
    });
  });

  group('ViewOnce fullscreen', () {
    late ValueNotifier<bool> showViewOnce;

    setUp(() => showViewOnce = ValueNotifier(true));

    Widget buildFullscreen() {
      return MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: showViewOnce,
            builder: (context, show, _) {
              if (!show) return const SizedBox();
              return ViewOnce(
                duration: const Duration(seconds: 10),
                fullscreen: true,
                onOpened: () => openedCount++,
                onClosed: closeReasons.add,
                sealedBuilder: (context, open) => TextButton(
                  onPressed: open,
                  child: const Text('Tap to view'),
                ),
                contentBuilder: (context, remaining, close) => Column(
                  children: [
                    const Text('Secret'),
                    TextButton(onPressed: close, child: const Text('Close')),
                  ],
                ),
                consumedBuilder: (context) => const Text('Opened'),
              );
            },
          ),
        ),
      );
    }

    Future<void> openPage(WidgetTester tester) async {
      await tester.pumpWidget(buildFullscreen());
      await tester.tap(find.text('Tap to view'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('shows the content on a new page', (tester) async {
      await openPage(tester);

      expect(find.text('Secret'), findsOneWidget);
      expect(find.text('Tap to view'), findsNothing);
      expect(openedCount, 1);
    });

    testWidgets('closes the page when the time is up', (tester) async {
      await openPage(tester);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Secret'), findsNothing);
      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.timeout]);
    });

    testWidgets('close callback closes the page', (tester) async {
      await openPage(tester);

      await tester.tap(find.text('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Secret'), findsNothing);
      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.closed]);
    });

    testWidgets('leaving the page with back counts as closed', (tester) async {
      await openPage(tester);

      Navigator.of(tester.element(find.text('Secret'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Secret'), findsNothing);
      expect(find.text('Opened'), findsOneWidget);
      expect(closeReasons, [ViewOnceCloseReason.closed]);

      // The countdown is stopped, so no second close is reported.
      await tester.pump(const Duration(seconds: 20));
      expect(closeReasons, [ViewOnceCloseReason.closed]);
    });

    testWidgets('closes the page when the app leaves the foreground',
        (tester) async {
      await openPage(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Secret'), findsNothing);
      expect(closeReasons, [ViewOnceCloseReason.background]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('removes the page when the widget is removed', (tester) async {
      await openPage(tester);

      showViewOnce.value = false;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Secret'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
