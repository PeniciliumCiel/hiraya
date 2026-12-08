import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../data/booking_repository.dart';
import '../../models/booking.dart';
import '../../models/booking_change_policy.dart';
import '../../state/app_state.dart';

Future<void> showBookingChangeDialog(
  BuildContext context,
  Booking booking, {
  bool cancellationOnly = false,
  bool counter = false,
}) async {
  final oldProposalId = counter ? booking.proposedSlotId : null;
  if (counter && oldProposalId == null) return;
  final request = await showDialog<_BookingChangeRequest>(
    context: context,
    builder: (_) => _BookingChangeDialog(booking: booking, cancellationOnly: cancellationOnly, counter: counter),
  );
  if (request == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await context.read<AppState>().requestBookingChange(
      bookingId: booking.id,
      reason: request.reason,
      proposedSlotId: request.proposedSlotId,
      emergency: request.emergency,
      counterProposalSlotId: oldProposalId,
    );
    if (context.mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Request sent. The other person must approve it.'),
        ),
      );
    }
  } on SlotUnavailableException catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  } on StateError catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  } on FirebaseException catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Could not send request: ${error.message ?? error.code}',
          ),
        ),
      );
    }
  }
}

Future<void> reviewBookingChangeWithFeedback(
  BuildContext context,
  Booking booking, {
  required bool approve,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await context.read<AppState>().reviewBookingChange(
      booking.id,
      approve: approve,
      expectedSlotId: booking.proposedSlotId,
      verifyProposal: true,
    );
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            approve ? 'Booking change approved.' : 'Booking change declined.',
          ),
        ),
      );
    }
  } on SlotUnavailableException catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  } on StateError catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not review request: ${error.message}')),
      );
    }
  } on FirebaseException catch (error) {
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Could not review request: ${error.message ?? error.code}',
          ),
        ),
      );
    }
  }
}

class _BookingChangeRequest {
  const _BookingChangeRequest({
    required this.reason,
    required this.proposedSlotId,
    required this.emergency,
  });

  final String reason;
  final String? proposedSlotId;
  final bool emergency;
}

class _BookingChangeDialog extends StatefulWidget {
  const _BookingChangeDialog({required this.booking, required this.cancellationOnly, required this.counter});

  final Booking booking;
  final bool cancellationOnly;
  final bool counter;

  @override
  State<_BookingChangeDialog> createState() => _BookingChangeDialogState();
}

class _BookingChangeDialogState extends State<_BookingChangeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  late bool _cancelInstead;
  bool _emergencyAcknowledged = false;

  @override
  void initState() {
    super.initState();
    _cancelInstead = widget.cancellationOnly;
  }
  String? _proposedSlotId;
  String? _selectedDate;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final currentSlot = state.repo.slotById(widget.booking.slotId);
    final canReschedule = currentSlot != null && isBeforeBookingChangeCutoff(currentSlot.start);
    final isFuture = currentSlot != null && currentSlot.start.isAfter(DateTime.now());
    final emergencyOnly = currentSlot != null && !canCancelNormally(currentSlot.start);
    final canRequest = _cancelInstead
        ? isFuture && (!emergencyOnly || _emergencyAcknowledged)
        : canReschedule;
    final availableSlots = state.repo
        .slotsFor(widget.booking.instructorId, onlyAvailable: true)
        .where((slot) => isBeforeBookingChangeCutoff(slot.start) && slot.id != widget.booking.slotId)
        .toList();
    final dates = availableSlots.map((slot) => fmtDate(slot.start)).toSet().toList();
    if (!dates.contains(_selectedDate)) {
      _selectedDate = dates.firstOrNull;
      _proposedSlotId = null;
    }
    final daySlots = availableSlots.where((slot) => fmtDate(slot.start) == _selectedDate).toList();
    if (_proposedSlotId != null &&
        !daySlots.any((slot) => slot.id == _proposedSlotId)) {
      _proposedSlotId = null;
    }

    return AlertDialog(
      title: Text(widget.counter ? 'Suggest another time' : widget.cancellationOnly ? 'Request cancellation' : 'Manage appointment'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (currentSlot != null)
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.event_available),
                      title: const Text('Current appointment'),
                      subtitle: Text('${fmtDate(currentSlot.start)} · ${fmtRange(currentSlot.start, currentSlot.end)}'),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text('Your original time stays reserved until the other participant accepts.'),
                const SizedBox(height: 12),
                if (!widget.counter && !widget.cancellationOnly)
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Reschedule'), icon: Icon(Icons.edit_calendar)),
                      ButtonSegment(value: true, label: Text('Cancel'), icon: Icon(Icons.event_busy)),
                    ],
                    selected: {_cancelInstead},
                    onSelectionChanged: isFuture
                        ? (selection) => setState(() => _cancelInstead = selection.first)
                        : null,
                  ),
                const SizedBox(height: 12),
                if (_cancelInstead) ...[
                  Text(emergencyOnly ? 'Emergency cancellation only' : 'Cancellation request',
                    style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(emergencyOnly ? cancellationPolicyMessage : 'The other participant must approve your request.'),
                  if (emergencyOnly && isFuture)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('I acknowledge this is an emergency'),
                      subtitle: const Text('The other participant must also acknowledge and approve.'),
                      value: _emergencyAcknowledged,
                      onChanged: (value) => setState(() => _emergencyAcknowledged = value ?? false),
                    ),
                ] else ...[
                  Text('Choose a time that works for you', style: Theme.of(context).textTheme.titleMedium),
                  const Text('The other participant must accept this exact time. Rescheduling requires more than 3 hours before both appointments.'),
                  const SizedBox(height: 12),
                ],
                if (!_cancelInstead) ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('date-$_selectedDate'),
                    initialValue: _selectedDate,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Choose a date', prefixIcon: Icon(Icons.calendar_today)),
                    items: [for (final date in dates) DropdownMenuItem(value: date, child: Text(date))],
                    onChanged: canReschedule && dates.isNotEmpty ? (date) => setState(() {
                      _selectedDate = date;
                      _proposedSlotId = null;
                    }) : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey('time-$_selectedDate-$_proposedSlotId'),
                    initialValue:
                        daySlots.any((slot) => slot.id == _proposedSlotId)
                        ? _proposedSlotId
                        : null,
                    isExpanded: true,
                    menuMaxHeight: 420,
                    decoration: const InputDecoration(
                      labelText: 'Choose an available time',
                      prefixIcon: Icon(Icons.schedule),
                    ),
                    items: [
                      for (final slot in daySlots)
                        DropdownMenuItem(
                          value: slot.id,
                          child: Text(
                            fmtRange(slot.start, slot.end),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: canRequest && daySlots.isNotEmpty
                        ? (value) => setState(() => _proposedSlotId = value)
                        : null,
                    validator: (value) => !_cancelInstead && value == null
                        ? 'Choose an open instructor time.'
                        : null,
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reasonController,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    hintText: 'Explain why you need to change the appointment',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => bookingChangeReasonError(value ?? ''),
                ),
                if (!isFuture)
                  const Text('This appointment has already started.')
                else if (!_cancelInstead && !canReschedule)
                  const Text('Rescheduling is closed within 3 hours of the appointment.')
                else if (!_cancelInstead && availableSlots.isEmpty)
                  const Text('No eligible instructor times are currently available.'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: canRequest && (_cancelInstead || _proposedSlotId != null)
              ? () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    _BookingChangeRequest(
                      reason: _reasonController.text.trim(),
                      proposedSlotId: _cancelInstead ? null : _proposedSlotId,
                      emergency: _cancelInstead && emergencyOnly && _emergencyAcknowledged,
                    ),
                  );
                }
              : null,
          child: Text(widget.counter ? 'Send counteroffer' : _cancelInstead && emergencyOnly ? 'Request emergency cancellation' : 'Send for approval'),
        ),
      ],
    );
  }
}

/// A shared, role-neutral review panel makes the held and proposed times clear.
class BookingChangeSummary extends StatelessWidget {
  const BookingChangeSummary({super.key, required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = state.repo;
    final current = repo.slotById(booking.slotId);
    final proposed = booking.proposedSlotId == null ? null : repo.slotById(booking.proposedSlotId!);
    final outgoing = booking.changeRequestedBy == state.me.id;
    final requester = repo.userById(booking.changeRequestedBy ?? '');
    final theme = Theme.of(context);
    final title = booking.changeIsCancellation
        ? (booking.changeEmergency ? 'Emergency cancellation request' : 'Cancellation request')
        : 'Reschedule proposal';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(booking.changeIsCancellation ? Icons.event_busy : Icons.edit_calendar, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
          ]),
          const SizedBox(height: 8),
          Text(outgoing ? 'Awaiting the other participant' : 'Your response is required', style: theme.textTheme.labelLarge),
          if (current != null) Text('Current: ${fmtDate(current.start)} · ${fmtRange(current.start, current.end)}'),
          if (proposed != null) Text('Proposed: ${fmtDate(proposed.start)} · ${fmtRange(proposed.start, proposed.end)}', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Text('Reason from ${requester?.name ?? 'participant'}: ${booking.changeReason ?? 'Not provided'}'),
          const SizedBox(height: 6),
          Text(booking.changeEmergency
              ? 'Approving acknowledges the emergency and cancels the appointment. Until then, the original time stays reserved.'
              : 'The original appointment stays reserved until both participants agree.', style: theme.textTheme.bodySmall),
          if (!outgoing && !canApproveBookingChange(booking, state))
            const Text('Approval is no longer available. Decline to retain the original booking.'),
        ],
      ),
    );
  }
}

bool canApproveBookingChange(Booking booking, AppState state) {
  final current = state.repo.slotById(booking.slotId);
  if (current == null) return false;
  if (booking.changeIsCancellation) {
    return canRequestCancellation(current.start, emergency: booking.changeEmergency);
  }
  final proposed = booking.proposedSlotId == null ? null : state.repo.slotById(booking.proposedSlotId!);
  return proposed != null && isBeforeBookingChangeCutoff(current.start) && isBeforeBookingChangeCutoff(proposed.start);
}
