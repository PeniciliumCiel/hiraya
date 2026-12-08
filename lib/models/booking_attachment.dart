import 'dart:typed_data';

class AttachmentFailure implements Exception {
  const AttachmentFailure(this.message);

  final String message;
}

/// File bytes selected for a new booking. Persist only its name and Storage path.
class BookingAttachment {
  BookingAttachment(this.name, this.bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const AttachmentFailure('Choose a non-empty file up to 10 MB.');
    }
    if (name.length > 255 ||
        name.contains(RegExp(r'[/\\\x00-\x1f]')) ||
        contentTypeFor(name) == null) {
      throw const AttachmentFailure('Choose a PDF, PNG, or JPEG file.');
    }
  }

  static const maxBytes = 10 * 1024 * 1024;
  static const extensions = ['pdf', 'png', 'jpg', 'jpeg'];

  final String name;
  final Uint8List bytes;

  String get contentType => contentTypeFor(name)!;

  static String? contentTypeFor(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return null;
    return switch (name.substring(dot + 1).toLowerCase()) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => null,
    };
  }
}
