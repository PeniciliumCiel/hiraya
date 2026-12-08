// OWNER: Person 3 (Student booking)
// Use cases: "Book consultation" (+ optional "Upload topic & files" extension).
// The repository checks availability and locks the slot; if two students race
// for the same slot, the second gets a SlotUnavailableException.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../data/booking_repository.dart';
import '../../models/booking_attachment.dart';
import '../../models/slot.dart';
import '../../state/app_state.dart';
import '../bookings/attachment_files.dart';

class BookConsultationScreen extends StatefulWidget {
  const BookConsultationScreen({
    super.key,
    required this.slot,
    this.pickAttachment = pickBookingAttachment,
  });

  final Slot slot;
  final Future<BookingAttachment?> Function() pickAttachment;

  @override
  State<BookConsultationScreen> createState() => _BookConsultationScreenState();
}

class _BookConsultationScreenState extends State<BookConsultationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _topicCtrl = TextEditingController();
  BookingAttachment? _attachment;
  String? _requestId;
  bool _isPicking = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _topicCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || _isPicking || !_formKey.currentState!.validate()) return;
    final route = ModalRoute.of(context);
    setState(() => _isSaving = true);

    String? errorMessage;
    try {
      final state = context.read<AppState>();
      await state.book(
        widget.slot,
        _topicCtrl.text.trim(),
        requestId: _requestId ??= state.repo.newBookingId(),
        attachment: _attachment,
      );
    } on SlotUnavailableException catch (e) {
      errorMessage = e.message;
    } on AttachmentFailure catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Could not save your booking. Please try again.';
    }

    if (!mounted || route?.isActive == false) return;
    setState(() => _isSaving = false);
    if (route?.isCurrent == false) return;

    final messenger = ScaffoldMessenger.of(context);
    if (errorMessage != null) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage)));
      return;
    }

    Navigator.of(context).popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      const SnackBar(content: Text('Request sent! Check the Bookings tab.')),
    );
  }

  Future<void> _pickAttachment() async {
    if (_isPicking || _isSaving) return;
    setState(() => _isPicking = true);
    try {
      final selected = await widget.pickAttachment();
      if (selected != null && mounted) setState(() => _attachment = selected);
    } catch (error) {
      if (mounted) {
        final message = error is AttachmentFailure
            ? error.message
            : 'Could not read the selected file. Choose a local copy and try again.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final instructor = state.repo.userById(widget.slot.instructorId);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Book consultation')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.person),
              title: Text(instructor?.name ?? 'Instructor'),
              subtitle: Text(
                '${fmtDate(widget.slot.start)}\n${fmtRange(widget.slot.start, widget.slot.end)}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: TextFormField(
              controller: _topicCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Consultation topic',
                hintText:
                    'e.g. Grade concern, missed assignment, absence excuse',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please enter a topic'
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          if (_attachment == null)
            OutlinedButton.icon(
              onPressed: _isSaving || _isPicking ? null : _pickAttachment,
              icon: const Icon(Icons.attach_file),
              label: const Text('Attach file (optional)'),
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.description, size: 18),
                label: Text(_attachment!.name, overflow: TextOverflow.ellipsis),
                onDeleted: _isSaving
                    ? null
                    : () => setState(() => _attachment = null),
              ),
            ),
          const SizedBox(height: 24),
          const Text('PDF, PNG or JPEG up to 10 MB.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _isSaving || _isPicking ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_isSaving ? 'Saving…' : 'Confirm booking'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your request goes to the instructor for approval.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
