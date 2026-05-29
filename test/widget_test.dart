import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:task_flow/main.dart';

void main() {
  testWidgets('App boots and shows empty state', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TodoApp());
    await tester.pumpAndSettle();
    expect(find.text('TaskFlow'), findsOneWidget);
    expect(find.text('Add Task'), findsOneWidget);
  });
}
