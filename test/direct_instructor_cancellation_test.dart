import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:hiraya/features/instructor/cancel_consultation_dialog.dart';
import 'package:hiraya/features/instructor/instructor_home.dart';
import 'package:hiraya/features/instructor/review_requests_screen.dart';
import 'package:hiraya/features/notifications/notifications_screen.dart';
import 'package:hiraya/features/student/my_bookings_screen.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/models/booking.dart';
import 'package:hiraya/models/booking_change_policy.dart';
import 'package:hiraya/models/slot.dart';

void main() {
  late InMemoryBookingRepository repo;
  late Slot slot;
  late Booking booking;
  const reason = 'Instructor has a scheduling conflict.';

  setUp(() async {
    repo = InMemoryBookingRepository();
    slot = repo.slotsFor('i1', onlyAvailable: true).firstWhere(
      (s) => canCancelNormally(s.start),
    );
    booking = await repo.book(studentId: 's1', slotId: slot.id, topic: 'Test consultation');
    await repo.reviewRequest(booking.id, approve: true);
    await repo.signInDemo('i1');
  });

  test('assigned instructor cancels, releases slot and notifies once', () async {
    final before = repo.notificationsFor('s1').length;
    await repo.cancelConsultation(booking.id, reason: reason);
    expect(booking.status, BookingStatus.canceled);
    expect(booking.cancellationReason, reason);
    expect(slot.isLocked, isFalse);
    expect(slot.inQueue, isFalse);
    expect(repo.queuePosition(booking.id), 0);
    expect(repo.notificationsFor('s1'), hasLength(before + 1));
    expect(repo.notificationsFor('s1').any((n) => n.message.contains(reason)), isTrue);
    await repo.cancelConsultation(booking.id, reason: reason);
    expect(repo.notificationsFor('s1'), hasLength(before + 1));
  });

  test('student and unrelated instructor cannot cancel directly', () async {
    for (final id in ['s1', 'i2']) {
      await repo.signInDemo(id);
      await expectLater(repo.cancelConsultation(booking.id, reason: reason), throwsStateError);
    }
    expect(booking.status, BookingStatus.confirmed);
    expect(slot.isLocked, isTrue);
  });

  test('invalid reason and late cancellation leave booking unchanged', () async {
    await expectLater(repo.cancelConsultation(booking.id, reason: 'short'), throwsStateError);
    slot.start = DateTime.now().add(const Duration(hours: 2));
    await expectLater(repo.cancelConsultation(booking.id, reason: reason), throwsStateError);
    expect(booking.status, BookingStatus.confirmed);
    expect(slot.isLocked, isTrue);
  });

  test('completed consultations cannot be canceled', () async {
    await repo.markCompleted(booking.id, notes: 'Finished.');
    await expectLater(repo.cancelConsultation(booking.id, reason: reason), throwsStateError);
    expect(booking.status, BookingStatus.completed);
  });

  testWidgets('requires a reason and cancels after confirmation', (tester) async {
    final state = AppState(repo);
    addTearDown(state.dispose);
    await state.signInDemo(repo.userById('i1')!);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () => showDialog<bool>(
            context: context,
            builder: (_) => CancelConsultationDialog(bookingId: booking.id),
          ),
          child: const Text('Open cancellation'),
        );
      }))),
    ));
    await tester.tap(find.text('Open cancellation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm cancellation'));
    await tester.pumpAndSettle();
    expect(find.textContaining('at least 10 characters'), findsOneWidget);
    expect(booking.status, BookingStatus.confirmed);
    await tester.enterText(find.byType(TextField), reason);
    await tester.tap(find.text('Confirm cancellation'));
    await tester.pumpAndSettle();
    expect(booking.status, BookingStatus.canceled);
    expect(find.byType(CancelConsultationDialog), findsNothing);
  });

  testWidgets('instructor cancels from the actual Requests screen', (
    tester,
  ) async {
    final state = AppState(repo);
    addTearDown(state.dispose);
    await state.signInDemo(repo.userById('i1')!);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: InstructorHome()),
      ),
    );
    await tester.pumpAndSettle();
    final card = find.byKey(ValueKey(booking.id));
    final cancel = find.descendant(
      of: card,
      matching: find.text('Cancel consultation'),
    );
    final requestList = find.descendant(
      of: find.byType(ReviewRequestsScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(cancel, 250, scrollable: requestList);
    await Scrollable.ensureVisible(tester.element(cancel), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(cancel.hitTestable(), findsOneWidget);
    await tester.tap(cancel.hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(CancelConsultationDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), reason);
    await tester.tap(find.text('Confirm cancellation'));
    await tester.pumpAndSettle();
    expect(booking.status, BookingStatus.canceled);
    expect(slot.isLocked, isFalse);
    expect(find.byType(CancelConsultationDialog), findsNothing);
    expect(card, findsNothing);
  });

  testWidgets('student sees cancellation reason and can read the alert', (
    tester,
  ) async {
    await repo.cancelConsultation(booking.id, reason: reason);
    final state = AppState(repo);
    addTearDown(state.dispose);
    await state.signInDemo(repo.userById('s1')!);
    Future<void> show(Widget body) => tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: Scaffold(body: body)),
      ),
    );
    await show(const MyBookingsScreen());
    await tester.pumpAndSettle();
    final historyReason = find.text('Cancellation reason: $reason');
    await tester.scrollUntilVisible(historyReason, 200);
    expect(historyReason, findsOneWidget);

    await show(const NotificationsScreen());
    await tester.pumpAndSettle();
    final alert = find.text('Your instructor canceled your consultation. Reason: $reason');
    await tester.scrollUntilVisible(alert, 200);
    expect(alert, findsOneWidget);
    expect(state.unreadCount, greaterThan(0));
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(state.unreadCount, 0);
  });

}
