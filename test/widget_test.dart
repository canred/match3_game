// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:match3_game/main.dart';

void main() {
  testWidgets('Game loads and shows initial score',
      (WidgetTester tester) async {
    await tester.pumpWidget(const Match3App());
    // Allow FlameGame onLoad & overlay build to finish
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Score: 0'), findsOneWidget);
  });
}
