import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/booking_repository.dart';
import '../models/app_user.dart';
import '../models/booking.dart';
import '../models/booking_attachment.dart';
import '../models/instructor_availability.dart';
import '../models/slot.dart';

enum AppAppearance { system, light, dark }

/// App-wide state. Screens read data via `state.repo` after calling
/// `context.watch<AppState>()`, and change data ONLY through the methods
/// below. Actions are async: `await` them inside try/catch in the screen.
/// The screens refresh when the repository emits `changes` (and after every
/// action, which covers the mock repository).
class AppState extends ChangeNotifier {
  AppState(this.repo) {
    _sub = repo.changes.listen((_) => notifyListeners());
  }

  final BookingRepository repo;

  AppAppearance _appearance = AppAppearance.system;
  AppAppearance get appearance => _appearance;

  void setAppearance(AppAppearance value) {
    if (_appearance == value) return;
    _appearance = value;
    notifyListeners();
  }

  StreamSubscription<void>? _sub;

  AppUser? _user;
  AppUser? get user => _user;

  /// The logged-in user. Only call this from screens shown after login.
  AppUser get me => _user!;

  bool _booting = true;
  bool _sessionBusy = false;
  String? _sessionError;
  String? get sessionError => _sessionError;
  bool _disposed = false;

  /// True until we know whether a saved session exists.
  bool get booting => _booting;

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }

  // ---- auth ----

  Future<void> restoreSession() async {
    if (_sessionBusy) return;
    _sessionBusy = true;
    _booting = true;
    _sessionError = null;
    _user = null;
    notifyListeners();
    try {
      _user = await repo.restoreSession();
    } on AuthFailure catch (error) {
      _sessionError = error.message;
    } catch (_) {
      _sessionError =
          'Could not restore your session. Check your connection and retry.';
    } finally {
      _sessionBusy = false;
      _booting = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Throws [AuthFailure] with a user-friendly message.
  Future<void> signIn(String email, String password) async {
    if (_sessionBusy) return;
    _sessionBusy = true;
    try {
      _user = await repo.signIn(email, password);
    } on ProfileFailure catch (error) {
      _sessionError = error.message;
    } finally {
      _sessionBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> sendPasswordReset(String email) => repo.sendPasswordReset(email);

  Future<void> logout() async {
    if (_sessionBusy) return;
    _sessionBusy = true;
    _user = null;
    _sessionError = null;
    _booting = true;
    notifyListeners();
    try {
      await repo.signOut();
    } catch (_) {
      _sessionError =
          'Could not sign out. Check your connection and try again.';
    } finally {
      _sessionBusy = false;
      _booting = false;
      if (!_disposed) notifyListeners();
    }
  }

  int get unreadCount => _user == null ? 0 : repo.unreadCount(_user!.id);

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  // ---- student actions ----

  Future<Booking> book(
    Slot slot,
    String topic, {
    String? requestId,
    BookingAttachment? attachment,
  }) => _run(
    () => repo.book(
      studentId: me.id,
      slotId: slot.id,
      topic: topic,
      requestId: requestId,
      attachment: attachment,
    ),
  );

  Future<void> requestBookingChange({
    required String bookingId,
    required String reason,
    String? proposedSlotId,
    bool emergency = false,
    String? counterProposalSlotId,
  }) => _run(
    () => repo.requestBookingChange(
      bookingId: bookingId,
      requesterId: me.id,
      reason: reason,
      proposedSlotId: proposedSlotId,
      emergency: emergency,
      counterProposalSlotId: counterProposalSlotId,
    ),
  );

  Future<void> reviewBookingChange(String bookingId, {required bool approve, String? expectedSlotId, bool verifyProposal = false}) =>
      _run(
        () => repo.reviewBookingChange(
          bookingId: bookingId,
          reviewerId: me.id,
          approve: approve,
          expectedSlotId: expectedSlotId,
          verifyProposal: verifyProposal,
        ),
      );

  // ---- instructor actions ----

  Future<Uint8List> readAttachment(Booking booking) =>
      repo.readAttachment(booking);

  Future<void> addSlot(DateTime start, DateTime end) =>
      _run(() => repo.addSlot(me.id, start, end));

  Future<void> updateSlot(String slotId, DateTime start, DateTime end) =>
      _run(() => repo.updateSlot(slotId, start, end));

  Future<void> removeSlot(String slotId) => _run(() => repo.removeSlot(slotId));

  Future<int> saveAvailability(InstructorAvailability availability) =>
      _run(() => repo.saveAvailability(availability));

  Future<void> reviewRequest(String bookingId, {required bool approve}) =>
      _run(() => repo.reviewRequest(bookingId, approve: approve));

  Future<void> reviewCancellation(String bookingId, {required bool approve}) =>
      _run(() => repo.reviewCancellation(bookingId, approve: approve));

  Future<void> cancelConsultation(String bookingId, {required String reason}) =>
      _run(() => repo.cancelConsultation(bookingId, reason: reason));

  Future<void> markCompleted(String bookingId, {required String notes}) =>
      _run(() => repo.markCompleted(bookingId, notes: notes));

  Future<String?> readSessionNotes(String bookingId) =>
      repo.readSessionNotes(bookingId);

  // ---- notifications ----

  Future<void> markAllRead() => _run(() => repo.markAllRead(me.id));
  Future<void> signInDemo(AppUser user) async {
    if (_sessionBusy) return;
    _sessionBusy = true;
    try {
      _user = await repo.signInDemo(user.id);
    } finally {
      _sessionBusy = false;
      if (!_disposed) notifyListeners();
    }
  }
}
