import 'package:flutter_test/flutter_test.dart';
import 'package:view_once_example/main.dart';

void main() {
  testWidgets('shows the view-once photo and messages', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('Photo · tap to view once'), findsOneWidget);
    expect(find.text('This message stays.'), findsOneWidget);

    await tester.tap(find.text('Photo · tap to view once'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Secret photo'), findsOneWidget);

    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('Photo opened'), findsOneWidget);
    expect(find.text('And this one in 10 seconds.'), findsNothing);
    expect(find.text('This message stays.'), findsOneWidget);
  });
}
