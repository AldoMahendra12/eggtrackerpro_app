import 'package:flutter_test/flutter_test.dart';
import 'package:eggtrackerpro_app/main.dart';

void main() {
  testWidgets('App launches correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const EggTrackerProApp());
    await tester.pump();
    expect(find.text('Egg Tracker'), findsOneWidget);
  });
}
