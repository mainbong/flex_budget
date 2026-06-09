import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flex_budget/main.dart';

void main() {
  testWidgets('FlexBudget app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: FlexBudgetApp(),
      ),
    );

    // Verify that the title renders.
    expect(find.text('FlexBudget 가용 가계부'), findsOneWidget);
  });
}
