import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nova_files/src/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('NovaFiles application boots cleanly', (tester) async {
    await tester.pumpWidget(const NovaFilesApp());
    await tester.pumpAndSettle();

    expect(find.text('NovaFiles'), findsOneWidget);
  });
}
