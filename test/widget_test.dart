import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/core/services/api_client.dart';
import 'package:forever_padel/main.dart';

void main() {
  testWidgets('ForeverPadelApp renders home screen', (WidgetTester tester) async {
    final auth = AuthState();
    await tester.pumpWidget(ForeverPadelApp(auth: auth));
    await tester.pump();
    expect(find.textContaining('PLAY'), findsWidgets);
  });
}
