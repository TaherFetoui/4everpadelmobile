import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/screens/admin/admin_booking_payments_screen.dart';

void main() {
  group('bookingPaymentStatus', () {
    test('distinguishes unpaid, partially paid, and paid bookings', () {
      expect(
        bookingPaymentStatus({'paid_players': 0, 'players_count': 4}),
        BookingPaymentFilter.unpaid,
      );
      expect(
        bookingPaymentStatus({'paid_players': '2', 'players_count': '4'}),
        BookingPaymentFilter.partial,
      );
      expect(
        bookingPaymentStatus({'paid_players': 4, 'players_count': 4}),
        BookingPaymentFilter.paid,
      );
    });
  });

  testWidgets('payment method dialog only offers tokens when allowed', (
    tester,
  ) async {
    String? selectedMethod;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedMethod = await showPaymentMethodDialog(
                  context,
                  allowToken: false,
                );
              },
              child: const Text('Open payment options'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open payment options'));
    await tester.pumpAndSettle();
    expect(find.text('Espèces'), findsOneWidget);
    expect(find.text('Jeton'), findsNothing);
    expect(
      find.textContaining('consommations restent séparées'),
      findsOneWidget,
    );

    await tester.tap(find.text('Espèces'));
    await tester.pumpAndSettle();
    expect(selectedMethod, 'cash');
  });

  testWidgets('payment method dialog allows a token when eligible', (
    tester,
  ) async {
    String? selectedMethod;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedMethod = await showPaymentMethodDialog(
                  context,
                  allowToken: true,
                );
              },
              child: const Text('Open payment options'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open payment options'));
    await tester.pumpAndSettle();
    expect(find.text('Jeton'), findsOneWidget);

    await tester.tap(find.text('Jeton'));
    await tester.pumpAndSettle();
    expect(selectedMethod, 'token');
  });

  testWidgets('booking list switches from cards to a table at wide widths', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const booking = {'id': 1, 'players_count': 4, 'paid_players': 1};

    Future<void> pumpAtWidth(double width) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsivePaymentBookingList(
              bookings: [booking],
              compactBuilder: (_) => const Text('Booking card'),
              wideBuilder: (_) => const Text('Bookings table'),
            ),
          ),
        ),
      );
    }

    await pumpAtWidth(600);
    expect(find.text('Booking card'), findsOneWidget);
    expect(find.text('Bookings table'), findsNothing);

    await pumpAtWidth(1000);
    expect(find.text('Bookings table'), findsOneWidget);
    expect(find.text('Booking card'), findsNothing);
  });
}
