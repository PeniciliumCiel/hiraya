import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/instructor/review_requests_screen.dart';
import 'package:hiraya/models/booking_attachment.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('the instructor opens the bytes from the request attachment', (
    tester,
  ) async {
    final repo = InMemoryBookingRepository();
    final slot = repo.slotsFor('i1', onlyAvailable: true).first;
    final attachment = BookingAttachment(
      'worksheet.pdf',
      Uint8List.fromList([1, 2, 3]),
    );
    final booking = await repo.book(
      studentId: 's1',
      slotId: slot.id,
      topic: 'Review my worksheet',
      attachment: attachment,
    );
    final retry = await repo.book(
      studentId: booking.studentId,
      slotId: slot.id,
      topic: booking.topic,
      requestId: booking.id,
    );
    expect(retry, same(booking));
    final state = AppState(repo);
    addTearDown(state.dispose);
    await state.signInDemo(repo.userById('i1')!);

    String? openedName;
    Uint8List? openedBytes;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: ReviewRequestsScreen(
              openAttachment: (name, bytes) async {
                openedName = name;
                openedBytes = bytes;
              },
            ),
          ),
        ),
      ),
    );
    final button = find.text('${kIsWeb ? 'Download' : 'Open'} worksheet.pdf');
    await tester.scrollUntilVisible(button, 200);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(openedName, attachment.name);
    expect(openedBytes, attachment.bytes);
  });
}
