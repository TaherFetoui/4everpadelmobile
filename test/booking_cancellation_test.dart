import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/core/services/booking_cancellation.dart';

void main() {
  final now = DateTime(2026, 12, 11, 12);

  Map<String, dynamic> booking({
    String status = 'confirmed',
    Object isOwner = 1,
    required DateTime startsAt,
  }) => {
    'status': status,
    'is_owner': isOwner,
    'starts_at': startsAt.toIso8601String(),
  };

  test(
    'owner can cancel a confirmed future booking more than two hours out',
    () {
      final item = booking(
        startsAt: now.add(const Duration(hours: 2, seconds: 1)),
      );

      expect(isUpcomingOwnedBooking(item, now: now), isTrue);
      expect(canCancelBooking(item, now: now), isTrue);
    },
  );

  test('booking exactly two hours away cannot be cancelled online', () {
    final item = booking(startsAt: now.add(const Duration(hours: 2)));

    expect(canCancelBooking(item, now: now), isFalse);
  });

  test('joined players and cancelled bookings cannot cancel the booking', () {
    final joined = booking(
      isOwner: 0,
      startsAt: now.add(const Duration(hours: 4)),
    );
    final cancelled = booking(
      status: 'cancelled',
      startsAt: now.add(const Duration(hours: 4)),
    );

    expect(canCancelBooking(joined, now: now), isFalse);
    expect(canCancelBooking(cancelled, now: now), isFalse);
  });
}
