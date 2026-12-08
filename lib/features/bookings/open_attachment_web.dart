import 'package:file_picker/file_picker.dart';

import '../../models/booking_attachment.dart';

Future<void> presentAttachment(BookingAttachment attachment) async {
  await FilePicker.saveFile(
    fileName: attachment.name,
    bytes: attachment.bytes,
    mimeType: attachment.contentType,
  );
}
