import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/instructor/instructor_home.dart';
import 'package:hiraya/features/instructor/review_requests_screen.dart';
import 'package:hiraya/models/booking.dart';
import 'package:hiraya/models/booking_attachment.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  Future<AppState> launch(
    WidgetTester tester,
    InMemoryBookingRepository repo,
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
    return state;
  }

  Future<void> openHistory(WidgetTester tester, String topic) async {
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(topic));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'retries completion and reopens the saved notes, topic and attachment',
    (tester) async {
      final repo = _ControlledCompletionRepository();
      final slot = repo.slotsFor('i1', onlyAvailable: true).first;
      final file = BookingAttachment(
        'follow-up.pdf',
        Uint8List.fromList([1, 2, 3]),
      );
      const topic = 'Review my worksheet';
      const notes = 'Discussed the worksheet and agreed on a follow-up.';
      final booking = await repo.book(
        studentId: 's1',
        slotId: slot.id,
        topic: topic,
        attachment: file,
      );
      await repo.reviewRequest(booking.id, approve: true);
      final alertsBefore = repo.notificationsFor('s1').length;
      await launch(tester, repo);

      final topicCard = find.ancestor(
        of: find.text('Topic: $topic'),
        matching: find.byType(Card),
      );
      final complete = find.descendant(
        of: topicCard,
        matching: find.text('Mark completed'),
      );
      final requestList = find.descendant(
        of: find.byType(ReviewRequestsScreen),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(complete, 250, scrollable: requestList);
      // A built widget can still be clipped by the bottom navigation bar.
      await Scrollable.ensureVisible(tester.element(complete), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(complete.hitTestable(), findsOneWidget);
      await tester.tap(complete.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Complete consultation'), findsOneWidget);
      final field = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(field, findsOneWidget);
      final submit = find.text('Save and complete');
      await tester.enterText(field, notes);
      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repo.attempts, hasLength(1));
      expect(find.text('Saving…'), findsOneWidget);
      repo.attempts.single.completeError(StateError('Write failed'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not complete the consultation'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(field).controller!.text, notes);
      expect(booking.status, BookingStatus.confirmed);
      expect(slot.inQueue, isTrue);
      expect(repo.notificationsFor('s1'), hasLength(alertsBefore));

      await tester.tap(submit);
      repo.attempts.last.complete();
      await tester.pumpAndSettle();
      expect(booking.status, BookingStatus.completed);
      expect(slot.inQueue, isFalse);
      expect(slot.isLocked, isTrue);
      expect(repo.notificationsFor('s1'), hasLength(alertsBefore + 1));
      expect(find.text('Save and complete'), findsNothing);

      final replay = repo.markCompleted(
        booking.id,
        notes: 'Duplicate completion',
      );
      repo.attempts.last.complete();
      await replay;
      expect(repo.notificationsFor('s1'), hasLength(alertsBefore + 1));
      expect(await repo.readSessionNotes(booking.id), notes);

      // Recreate the app state and reopen the record from the same repository.
      await tester.pumpWidget(const SizedBox.shrink());
      final state = await launch(tester, repo);
      await openHistory(tester, topic);
      expect(find.text('Completed consultation'), findsOneWidget);
      expect(find.text(topic), findsOneWidget);
      expect(find.text(notes), findsOneWidget);
      expect(
        find.text('${kIsWeb ? 'Download' : 'Open'} ${file.name}'),
        findsOneWidget,
      );
      expect(await repo.readAttachment(booking), file.bytes);

      await state.signInDemo(repo.userById('i2')!);
      await tester.pumpAndSettle();
      expect(find.text(notes), findsNothing);
      expect(find.text('This consultation is unavailable.'), findsOneWidget);
      await expectLater(repo.readSessionNotes(booking.id), throwsStateError);
      await state.signInDemo(repo.userById('s1')!);
      await expectLater(repo.readSessionNotes(booking.id), throwsStateError);
    },
  );

  testWidgets(
    'an older completed record opens without notes or an attachment',
    (tester) async {
      final repo = InMemoryBookingRepository();
      final slot = repo.slotsFor('i1', onlyAvailable: true).first;
      final booking = await repo.book(
        studentId: 's1',
        slotId: slot.id,
        topic: 'Legacy consultation',
      );
      booking.status =
          BookingStatus.completed; // A record saved before notes existed.

      await launch(tester, repo);
      await openHistory(tester, booking.topic);
      expect(find.text(booking.topic), findsOneWidget);
      expect(find.text('No session notes recorded.'), findsOneWidget);
      expect(find.text('Attachment'), findsNothing);
    },
  );
}

class _ControlledCompletionRepository extends InMemoryBookingRepository {
  final attempts = <Completer<void>>[];

  @override
  Future<void> markCompleted(String bookingId, {required String notes}) async {
    final attempt = Completer<void>();
    attempts.add(attempt);
    await attempt.future;
    await super.markCompleted(bookingId, notes: notes);
  }
}
