import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:view_once/src/vanishing.dart' show vanishingClock;
import 'package:view_once/view_once.dart';

void main() {
  testWidgets('shrinks along the axis and keeps its start in place',
      (tester) async {
    const box = Key('box');
    for (final axis in Axis.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(
            key: ValueKey(axis),
            alignment: Alignment.topLeft,
            child: Vanishing(
              expiresAt: DateTime.now().add(const Duration(seconds: 1)),
              axis: axis,
              // Goes below 0 on the way, which must not throw.
              curve: Curves.easeInOutBack,
              child: const SizedBox(key: box, width: 100, height: 100),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(Vanishing)), const Size(100, 100));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 150));
      final size = tester.getSize(find.byType(Vanishing));
      expect(axis == Axis.vertical ? size.width : size.height, 100);
      expect(axis == Axis.vertical ? size.height : size.width,
          inExclusiveRange(20, 80));
      expect(tester.getTopLeft(find.byKey(box)), Offset.zero);
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.byKey(box), findsNothing);
    }
  });

  late int vanishedCount;

  setUp(() => vanishedCount = 0);

  Widget buildVanishing(DateTime expiresAt) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          Vanishing(
            expiresAt: expiresAt,
            onVanished: () => vanishedCount++,
            child: const SizedBox(height: 50, child: Text('Message')),
          ),
        ],
      ),
    );
  }

  double messageHeight(WidgetTester tester) =>
      tester.getSize(find.byType(Vanishing)).height;

  group('Vanishing', () {
    testWidgets('shows the child until it expires', (tester) async {
      await tester.pumpWidget(
        buildVanishing(DateTime.now().add(const Duration(seconds: 5))),
      );

      expect(find.text('Message'), findsOneWidget);
      expect(messageHeight(tester), 50);

      await tester.pump(const Duration(seconds: 4));
      expect(messageHeight(tester), 50);
      expect(vanishedCount, 0);
    });

    testWidgets('animates away after it expires', (tester) async {
      await tester.pumpWidget(
        buildVanishing(DateTime.now().add(const Duration(seconds: 5))),
      );

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 150));
      expect(messageHeight(tester), greaterThan(0));
      expect(messageHeight(tester), lessThan(50));

      await tester.pumpAndSettle();
      expect(find.text('Message'), findsNothing);
      expect(messageHeight(tester), 0);
      expect(vanishedCount, 1);
    });

    testWidgets('shows nothing if already expired', (tester) async {
      await tester.pumpWidget(
        buildVanishing(DateTime.now().subtract(const Duration(seconds: 1))),
      );

      expect(find.text('Message'), findsNothing);
      // onVanished runs after the first frame.
      await tester.pump();
      expect(vanishedCount, 1);
    });

    testWidgets('reschedules when expiresAt changes', (tester) async {
      final start = DateTime.now();
      await tester.pumpWidget(
        buildVanishing(start.add(const Duration(seconds: 2))),
      );
      await tester.pumpWidget(
        buildVanishing(start.add(const Duration(seconds: 10))),
      );

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Message'), findsOneWidget);
      expect(vanishedCount, 0);
    });

    testWidgets('does not call onVanished after being removed', (tester) async {
      await tester.pumpWidget(
        buildVanishing(DateTime.now().add(const Duration(seconds: 1))),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));

      expect(vanishedCount, 0);
    });
  });

  group('Vanishing with a controlled clock', () {
    tearDown(() => vanishingClock = DateTime.now);

    testWidgets('vanishes on resume if it expired while suspended',
        (tester) async {
      var now = DateTime(2026, 1, 1, 12);
      vanishingClock = () => now;
      await tester.pumpWidget(
        buildVanishing(now.add(const Duration(hours: 1))),
      );

      // The app was suspended for two hours: the clock moved on, but the
      // timer did not fire.
      now = now.add(const Duration(hours: 2));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Message'), findsNothing);
      expect(vanishedCount, 1);
    });

    testWidgets('handles expiry times further away than a timer allows',
        (tester) async {
      vanishingClock = tester.binding.clock.now;
      await tester.pumpWidget(
        buildVanishing(vanishingClock().add(const Duration(days: 40))),
      );

      await tester.pump(const Duration(days: 39));
      expect(messageHeight(tester), 50);
      expect(vanishedCount, 0);

      await tester.pump(const Duration(days: 1, seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Message'), findsNothing);
      expect(vanishedCount, 1);
    });
  });
}
