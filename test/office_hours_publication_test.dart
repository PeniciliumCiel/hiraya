import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/data/booking_repository.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/instructor/office_hours_screen.dart';
import 'package:hiraya/models/booking.dart';
import 'package:hiraya/models/instructor_availability.dart';
import 'package:hiraya/models/slot.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  test(
    'publishes four weeks, keeps booked slots, and reuses open slots on retry',
    () async {
      final repo = InMemoryBookingRepository();
      final now = DateTime.now();
      // Weekends have no seeded appointments in the mock repository.
      final daysUntilWeekend = now.weekday == DateTime.saturday
          ? 1
          : (DateTime.saturday - now.weekday) % DateTime.daysPerWeek;
      final day = DateTime(now.year, now.month, now.day + daysUntilWeekend);
      final end = DateTime(now.year, now.month, now.day + 28);
      final bookedSlot = await repo.addSlot(
        'i1',
        DateTime(day.year, day.month, day.day, 15, 15),
        DateTime(day.year, day.month, day.day, 15, 45),
      );
      final booking = await repo.book(
        studentId: 's1',
        slotId: bookedSlot.id,
        topic: 'Review my assignment',
      );
      await repo.reviewRequest(booking.id, approve: true);
      final preservedSlot = await repo.addSlot(
        'i1',
        DateTime(day.year, day.month, day.day + 7, 15, 30),
        DateTime(day.year, day.month, day.day + 7, 16),
      );
      final obsoleteSlot = await repo.addSlot(
        'i1',
        DateTime(day.year, day.month, day.day, 17),
        DateTime(day.year, day.month, day.day, 17, 30),
      );
      final hours = InstructorAvailability(
        instructorId: 'i1',
        weekday: day.weekday,
        isAvailable: true,
        startMinute: 15 * 60,
        endMinute: 16 * 60 + 30,
      );

      Iterable<Slot> published() => repo
          .slotsFor('i1', onlyAvailable: true)
          .where(
            (slot) =>
                slot.start.weekday == day.weekday && slot.start.isBefore(end),
          );

      expect(await repo.saveAvailability(hours), 1);
      expect(repo.availabilityFor('i1')[day.weekday - 1], same(hours));
      expect(published().map((slot) => slot.start), [
        DateTime(day.year, day.month, day.day, 16),
        for (var week = 1; week < 4; week++) ...[
          DateTime(day.year, day.month, day.day + 7 * week, 15),
          DateTime(day.year, day.month, day.day + 7 * week, 15, 30),
          DateTime(day.year, day.month, day.day + 7 * week, 16),
        ],
      ]);
      expect(published().map((slot) => slot.id), contains(preservedSlot.id));
      expect(repo.slotById(obsoleteSlot.id), isNull);

      final publishedIds = published().map((slot) => slot.id).toList();
      expect(await repo.saveAvailability(hours), 1);
      expect(published().map((slot) => slot.id), publishedIds);

      expect(
        await repo.saveAvailability(hours.copyWith(isAvailable: false)),
        1,
      );
      expect(published(), isEmpty);
      expect(booking.status, BookingStatus.confirmed);
      expect(repo.slotById(booking.slotId), same(bookedSlot));
      expect(bookedSlot.isLocked, isTrue);
      await expectLater(
        repo.book(
          studentId: 's2',
          slotId: bookedSlot.id,
          topic: 'Another request',
        ),
        throwsA(isA<SlotUnavailableException>()),
      );
    },
  );

  testWidgets(
    'keeps edits after failure and shows success after retry commits',
    (tester) async {
      final repo = _ControlledAvailabilityRepository();
      final state = AppState(repo);
      addTearDown(state.dispose);
      await state.signInDemo(repo.userById('i1')!);
      final monday = repo.availabilityFor('i1').first;
      final slotsBefore = repo.slotsFor('i1').map((slot) => slot.id).toList();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: const MaterialApp(home: OfficeHoursScreen()),
        ),
      );
      final day = find.text('Monday');
      await tester.scrollUntilVisible(day, 150);
      await tester.tap(day);
      await tester.pumpAndSettle();
      final available = find.byType(SwitchListTile);
      await tester.tap(available);
      await tester.pumpAndSettle();

      final save = find.widgetWithText(FilledButton, 'Save hours');
      final success = find.textContaining(
        'Day marked unavailable for the next 4 weeks.',
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Saving…'))
            .onPressed,
        isNull,
      );
      expect(success, findsNothing);

      repo.saves.single.completeError(StateError('Write failed'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save office hours. Please try again.'),
        findsOneWidget,
      );
      expect(tester.widget<SwitchListTile>(available).value, isFalse);
      expect(repo.availabilityFor('i1').first, same(monday));
      expect(repo.slotsFor('i1').map((slot) => slot.id), slotsBefore);
      expect(success, findsNothing);

      await tester.tap(save);
      expect(repo.saves, hasLength(2));
      repo.saves.last.complete();
      await tester.pumpAndSettle();
      expect(available, findsNothing);
      expect(success, findsOneWidget);
      expect(repo.availabilityFor('i1').first.isAvailable, isFalse);
    },
  );
}

class _ControlledAvailabilityRepository extends InMemoryBookingRepository {
  final saves = <Completer<void>>[];

  @override
  Future<int> saveAvailability(InstructorAvailability availability) async {
    final save = Completer<void>();
    saves.add(save);
    await save.future;
    return super.saveAvailability(availability);
  }
}
