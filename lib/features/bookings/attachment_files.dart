import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../models/booking_attachment.dart';
import 'open_attachment_web.dart'
    if (dart.library.io) 'open_attachment_native.dart';

Future<BookingAttachment?> pickBookingAttachment() async {
  final picked = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: BookingAttachment.extensions,
  );
  if (picked == null) return null;

  final length = await picked.length();
  if (length != null && (length == 0 || length > BookingAttachment.maxBytes)) {
    throw const AttachmentFailure('Choose a non-empty file up to 10 MB.');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in picked.readAsByteStream()) {
    if (bytes.length + chunk.length > BookingAttachment.maxBytes) {
      throw const AttachmentFailure('Choose a file up to 10 MB.');
    }
    bytes.add(chunk);
  }
  return BookingAttachment(picked.name, bytes.takeBytes());
}

Future<void> openBookingAttachment(String name, Uint8List bytes) async {
  final attachment = BookingAttachment(name, bytes);
  await presentAttachment(attachment);
}
