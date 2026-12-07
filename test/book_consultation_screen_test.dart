import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/data/booking_repository.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/student/book_consultation_screen.dart';
import 'package:hiraya/models/booking.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  const topic = 'Review my assignment';
  const success = 'Request sent! Check the Bookings tab.';
  final submit = find.widgetWithText(FilledButton, 'Confirm booking');
  final topicField = find.byType(TextFormField);
  late _ControlledBookingRepository repo;
  late AppState state;

  setUp(() async {
    repo = _ControlledBookingRepository();
    state = AppState(repo);
    await state.signInDemo(repo.userById('s1')!);
  });

  tearDown(() => state.dispose());

  Future<void> openForm(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: Text('Home'))),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Slots'))),
    );
    final slot = repo.slotsFor('i1', onlyAvailable: true).first;
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => BookConsultationScreen(slot: slot)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(topicField, topic);
  }

  testWidgets('prevents a duplicate submit and waits for the save', (
    tester,
  ) async {
    await openForm(tester);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repo.saves, hasLength(1));
    expect(find.byType(BookConsultationScreen), findsOneWidget);
    expect(find.text(success), findsNothing);
    final pendingButton = find.widgetWithText(FilledButton, 'Saving…');
    expect(tester.widget<FilledButton>(pendingButton).onPressed, isNull);
    await tester.tap(pendingButton);
    expect(repo.saves, hasLength(1));

    repo.saves.single.complete();
    await tester.pumpAndSettle();

    expect(find.byType(BookConsultationScreen), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text(success), findsOneWidget);
  });

  for (final (error, message) in [
    (SlotUnavailableException(), 'That slot was just taken.'),
    (
      StateError('Save failed'),
      'Could not save your booking. Please try again.',
    ),
  ]) {
    testWidgets('keeps the topic and allows retry after ${error.runtimeType}', (
      tester,
    ) async {
      await openForm(tester);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      repo.saves.single.completeError(error);
      await tester.pumpAndSettle();

      expect(find.byType(BookConsultationScreen), findsOneWidget);
      expect(tester.widget<TextFormField>(topicField).controller!.text, topic);
      expect(find.text(message), findsOneWidget);
      expect(find.text(success), findsNothing);

      await tester.tap(submit);
      expect(repo.saves, hasLength(2));
      repo.saves.last.complete();
      await tester.pumpAndSettle();
      expect(
        repo.bookingsForStudent('s1').any((booking) => booking.topic == topic),
        isTrue,
      );
    });
  }

  for (final finishAfterDisposal in [false, true]) {
    testWidgets(
      'ignores save completion when leaving (disposed: $finishAfterDisposal)',
      (tester) async {
        await openForm(tester);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        await tester.pageBack();
        if (finishAfterDisposal) await tester.pumpAndSettle();

        repo.saves.single.complete();
        await tester.pumpAndSettle();

        expect(find.text('Slots'), findsOneWidget);
        expect(find.text(success), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _ControlledBookingRepository extends InMemoryBookingRepository {
  final saves = <Completer<void>>[];

  @override
  Future<Booking> book({
    required String studentId,
    required String slotId,
    required String topic,
    String? fileName,
  }) async {
    final save = Completer<void>();
    saves.add(save);
    await save.future;
    return super.book(
      studentId: studentId,
      slotId: slotId,
      topic: topic,
      fileName: fileName,
    );
  }
}
