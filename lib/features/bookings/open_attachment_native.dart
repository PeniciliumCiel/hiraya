import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/booking_attachment.dart';

Future<void> presentAttachment(BookingAttachment attachment) async {
  final cache = await getTemporaryDirectory();
  final directory = await cache.createTemp('consultation-');
  final file = File.fromUri(
    directory.uri.resolveUri(Uri(pathSegments: [attachment.name])),
  );
  await file.writeAsBytes(attachment.bytes, flush: true);
  final result = await OpenFilex.open(file.path, type: attachment.contentType);
  if (result.type != ResultType.done) {
    await directory.delete(recursive: true);
    throw const AttachmentFailure(
      'Install an app that can open this file type, then try again.',
    );
  }
}
