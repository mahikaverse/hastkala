import 'package:flutter_test/flutter_test.dart';

import 'package:rackai/app/app.dart';

void main() {
  testWidgets('App renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const RackAIApp());
    await tester.pumpAndSettle();

    expect(find.byType(RackAIApp), findsOneWidget);
  });
}
