import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:view_once/view_once.dart';

void main() {
  Widget buildBar(
    double remaining, {
    TextDirection textDirection = TextDirection.ltr,
    String? semanticsLabel,
  }) {
    final animation = AlwaysStoppedAnimation(remaining);
    return Directionality(
      textDirection: textDirection,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: semanticsLabel == null
              ? ViewOnceProgressBar(remaining: animation)
              : ViewOnceProgressBar(
                  remaining: animation,
                  semanticsLabel: semanticsLabel,
                ),
        ),
      ),
    );
  }

  // The filled part is the inner of the two colored boxes.
  Rect filledRect(WidgetTester tester) => tester.getRect(
        find
            .descendant(
              of: find.byType(ViewOnceProgressBar),
              matching: find.byType(ColoredBox),
            )
            .last,
      );

  group('ViewOnceProgressBar', () {
    testWidgets('fills the share of the width that remains', (tester) async {
      await tester.pumpWidget(buildBar(0.5));

      expect(filledRect(tester), const Rect.fromLTWH(0, 0, 100, 3));
    });

    testWidgets('shrinks toward the start in right-to-left layouts',
        (tester) async {
      await tester.pumpWidget(
        buildBar(0.5, textDirection: TextDirection.rtl),
      );

      expect(filledRect(tester), const Rect.fromLTWH(100, 0, 100, 3));
    });

    testWidgets('keeps values outside 0.0 to 1.0 in range', (tester) async {
      await tester.pumpWidget(buildBar(1.2));
      expect(filledRect(tester).width, 200);

      await tester.pumpWidget(buildBar(-0.2));
      expect(filledRect(tester).width, 0);
    });

    testWidgets('tells screen readers the time left in steps of 10%',
        (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildBar(0.43));
      final node = tester.getSemantics(find.bySemanticsLabel('Time remaining'));
      expect(node.value, '40%');

      await tester.pumpWidget(buildBar(0.47));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Time remaining')).value,
        '50%',
      );

      handle.dispose();
    });

    testWidgets('uses the given semantics label', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildBar(1.0, semanticsLabel: 'Kalan süre'));

      expect(find.bySemanticsLabel('Kalan süre'), findsOneWidget);
      expect(find.bySemanticsLabel('Time remaining'), findsNothing);

      handle.dispose();
    });
  });
}
