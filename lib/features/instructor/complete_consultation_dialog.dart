import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/booking_repository.dart';
import '../../state/app_state.dart';

class CompleteConsultationDialog extends StatefulWidget {
  const CompleteConsultationDialog({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<CompleteConsultationDialog> createState() =>
      _CompleteConsultationDialogState();
}

class _CompleteConsultationDialogState
    extends State<CompleteConsultationDialog> {
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final notes = _notes.text.trim();
    if (notes.length > maxSessionNotesLength) {
      setState(
        () => _error = 'Keep notes under $maxSessionNotesLength characters.',
      );
      return;
    }
    final route = ModalRoute.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().markCompleted(
        widget.bookingId,
        notes: notes,
      );
      if (!mounted || route?.isActive != true) return;
      if (route?.isCurrent == true) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _saving = false);
      }
    } catch (_) {
      if (!mounted || route?.isActive != true) return;
      setState(() {
        _saving = false;
        _error =
            'Could not complete the consultation. Your notes are still here. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Complete consultation'),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: _notes,
          readOnly: _saving,
          maxLength: maxSessionNotesLength,
          minLines: 3,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: 'Session notes (optional)',
            helperText: 'Only you can read these notes.',
            errorText: _error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save and complete'),
        ),
      ],
    ),
  );
}
