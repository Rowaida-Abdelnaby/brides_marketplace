
import 'package:flutter_test/flutter_test.dart';
import 'package:brides_marketplace/main.dart';

void main() {
  testWidgets('Brides Marketplace app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const BridesApp());

    expect(find.byType(BridesApp), findsOneWidget);
  });
}
