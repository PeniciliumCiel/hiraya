import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/booking.dart';
import '../../models/booking_attachment.dart';
import '../../state/app_state.dart';
import 'attachment_files.dart';

class BookingAttachmentButton extends StatefulWidget {
  const BookingAttachmentButton({
    super.key,
    required this.booking,
    this.openAttachment = openBookingAttachment,
  });

  final Booking booking;
  final Future<void> Function(String, Uint8List) openAttachment;

  @override
  State<BookingAttachmentButton> createState() =>
      _BookingAttachmentButtonState();
}

class _BookingAttachmentButtonState extends State<BookingAttachmentButton> {
  bool _opening = false;

  Future<void> _open(String name) async {
    if (_opening) return;
    final state = context.read<AppState>();
    final instructor = state.user;
    setState(() => _opening = true);
    try {
      final bytes = await state.readAttachment(widget.booking);
      if (!mounted || state.user != instructor) return;
      await widget.openAttachment(name, bytes);
    } catch (error) {
      if (mounted && state.user == instructor) {
        final message = error is AttachmentFailure
            ? error.message
            : 'Could not open the attachment. Check your connection and try again.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.booking.fileName;
    if (name == null || widget.booking.attachmentPath == null) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: _opening ? null : () => _open(name),
      icon: const Icon(Icons.attach_file, size: 16),
      label: Text(
        _opening ? 'Downloading…' : '${kIsWeb ? 'Download' : 'Open'} $name',
      ),
    );
  }
}
