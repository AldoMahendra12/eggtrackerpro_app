import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eggtrackerpro_app/screens/analytics_screen.dart';

void main() {
  testWidgets('Catch AnalyticsScreen layout errors', (WidgetTester tester) async {
    FlutterError.onError = (FlutterErrorDetails details) {
      print("FLUTTER ERROR CAUGHT:");
      print(details.exceptionAsString());
      print(details.stack);
    };

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AnalyticsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    print("Test finished without exploding!");
  });
}
