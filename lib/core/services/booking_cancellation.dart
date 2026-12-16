bool isUpcomingOwnedBooking(Object? value, {DateTime? now}) {
  if (value is! Map) return false;
  final startsAt = DateTime.tryParse('${value['starts_at'] ?? ''}');
  return _isOwner(value) &&
      value['status'] == 'confirmed' &&
      startsAt != null &&
      startsAt.isAfter(now ?? DateTime.now());
}

bool canCancelBooking(Object? value, {DateTime? now}) {
  if (value is! Map) return false;
  final currentTime = now ?? DateTime.now();
  final startsAt = DateTime.tryParse('${value['starts_at'] ?? ''}');
  return _isOwner(value) &&
      value['status'] == 'confirmed' &&
      startsAt != null &&
      startsAt.isAfter(currentTime.add(const Duration(hours: 2)));
}

bool _isOwner(Map value) =>
    value['is_owner'] == true || '${value['is_owner'] ?? 1}' == '1';
