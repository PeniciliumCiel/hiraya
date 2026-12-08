import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/core/format.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/student/my_bookings_screen.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('each student sees You on their own queue row', (tester) async {
    final repo = InMemoryBookingRepository();
    final state = AppState(repo);
    addTearDown(state.dispose);

    final today = DateTime.now();
    // Beyond the mock's seeded four weeks, so this queue has only two bookings.
    final start = DateTime(today.year, today.month, today.day + 35, 10);
    final next = start.add(const Duration(minutes: 30));
    final earlySlot = await repo.addSlot('i1', start, next);
    final lateSlot = await repo.addSlot(
      'i1',
      next,
      next.add(const Duration(minutes: 30)),
    );
    final lateBooking = await repo.book(
      studentId: 's2',
      slotId: lateSlot.id,
      topic: 'Discussion of my project',
    );
    final earlyBooking = await repo.book(
      studentId: 's1',
      slotId: earlySlot.id,
      topic: 'Feedback on my assignment',
    );
    expect({
      earlyBooking.id,
      lateBooking.id,
      earlySlot.id,
      lateSlot.id,
    }, hasLength(4));

    final screen = ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(home: Scaffold(body: MyBookingsScreen())),
    );
    final sheet = find.byType(BottomSheet);
    for (final (index, booking) in [earlyBooking, lateBooking].indexed) {
      await state.signInDemo(repo.userById(booking.studentId)!);
      await tester.pumpWidget(screen);
      await tester.pumpAndSettle();
      final card = find.ancestor(
        of: find.text('Topic: ${booking.topic}'),
        matching: find.byType(Card),
      );
      final chip = find.descendant(
        of: card,
        matching: find.widgetWithText(
          ActionChip,
          'Queue position #${index + 1}',
        ),
      );
      final bookingList = find.descendant(
        of: find.byType(MyBookingsScreen),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(chip, 200, scrollable: bookingList);
      // A built widget may still be outside the visible viewport.
      await Scrollable.ensureVisible(tester.element(chip), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(chip.hitTestable(), findsOneWidget);
      await tester.tap(chip.hitTestable());
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);

      final rows = tester.widgetList<ListTile>(
        find.descendant(of: sheet, matching: find.byType(ListTile)),
      );
      expect(rows.map((row) => (row.subtitle! as Text).data), [
        fmtTime(earlySlot.start),
        fmtTime(lateSlot.start),
      ]);
      expect(rows.map((row) => (row.title! as Text).data), [
        index == 0 ? 'You' : 'Another student',
        index == 1 ? 'You' : 'Another student',
      ]);

      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
    }
  });
}
