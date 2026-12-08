const bookingChangeCutoff = Duration(hours: 3);

bool isBeforeBookingChangeCutoff(DateTime appointmentStart, {DateTime? now}) =>
    appointmentStart.isAfter((now ?? DateTime.now()).add(bookingChangeCutoff));

String? bookingChangeReasonError(String reason) {
  final normalized = reason.trim();
  if (normalized.length < 10) {
    return 'Please provide a reason of at least 10 characters.';
  }
  if (normalized.length > 300) {
    return 'Please keep the reason to 300 characters or fewer.';
  }
  return null;
}

// Campus policy uses Philippine calendar days (UTC+08:00), independent of
// the browser/device timezone. The day before an appointment is protected.
DateTime _campusDate(DateTime value) {
  final pht = value.toUtc().add(const Duration(hours: 8));
  return DateTime.utc(pht.year, pht.month, pht.day);
}

bool canCancelNormally(DateTime start, {DateTime? now}) {
  final current = now ?? DateTime.now();
  return start.isAfter(current) &&
      _campusDate(start).difference(_campusDate(current)).inDays >= 2;
}

bool canRequestCancellation(DateTime start, {required bool emergency, DateTime? now}) {
  final current = now ?? DateTime.now();
  return start.isAfter(current) &&
      (emergency || canCancelNormally(start, now: current));
}

const cancellationPolicyMessage = 'Today and tomorrow require an emergency request and approval from both participants. Past appointments cannot be canceled.';
