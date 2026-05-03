import 'package:flutter_test/flutter_test.dart';
import 'package:simple_phone_launcher_app/src/launcher_app.dart';

void main() {
  testWidgets('launcher app renders', (WidgetTester tester) async {
    await tester.pumpWidget(const LauncherApp());
    await tester.pump();

    expect(find.byType(LauncherApp), findsOneWidget);
  });
}
