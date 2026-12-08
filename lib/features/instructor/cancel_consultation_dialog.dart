import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/booking_change_policy.dart';
import '../../state/app_state.dart';

class CancelConsultationDialog extends StatefulWidget {
  const CancelConsultationDialog({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<CancelConsultationDialog> createState() => _CancelConsultationDialogState();
}

class _CancelConsultationDialogState extends State<CancelConsultationDialog> {
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final reason = _reason.text.trim();
    final error = bookingChangeReasonError(reason);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final route = ModalRoute.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().cancelConsultation(
        widget.bookingId,
        reason: reason,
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
        _error = 'Could not cancel the consultation. Check its status and time, then retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Cancel consultation?'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Regular cancellation is available only two or more calendar days before the appointment (Philippine time). This releases the slot immediately and notifies the student.'),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              readOnly: _saving,
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Cancellation reason (required)',
                errorText: _error,
                errorMaxLines: 4,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Keep consultation'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Canceling…' : 'Confirm cancellation'),
        ),
      ],
    ),
  );
}
