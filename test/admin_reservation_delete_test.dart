import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/screens/admin/reservation_delete_confirmation.dart';

void main() {
  testWidgets('reservation delete requires explicit confirmation', (
    tester,
  ) async {
    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                confirmed = await confirmReservationDeletion(context);
              },
              child: const Text('Open delete confirmation'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open delete confirmation'));
    await tester.pumpAndSettle();
    expect(find.text('SUPPRIMER LA RÉSERVATION ?'), findsOneWidget);
    expect(find.textContaining('lignes de paiement'), findsOneWidget);

    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);

    await tester.tap(find.text('Open delete confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });
}
