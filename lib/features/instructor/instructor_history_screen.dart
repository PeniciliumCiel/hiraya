import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../models/app_user.dart';
import '../../models/booking.dart';
import '../../state/app_state.dart';
import '../bookings/booking_attachment_button.dart';

class InstructorHistoryScreen extends StatelessWidget {
  const InstructorHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bookings = state.repo
        .bookingsForInstructor(state.me.id)
        .where((booking) => booking.status == BookingStatus.completed)
        .toList();
    if (bookings.isEmpty) {
      return const EmptyState(
        icon: Icons.history,
        message: 'No completed consultations yet.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final booking in bookings.reversed)
          Card(
            child: ListTile(
              title: Text(
                booking.topic.isEmpty ? 'Consultation' : booking.topic,
              ),
              subtitle: Text(
                state.repo.userById(booking.studentId)?.name ?? 'Student',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      _CompletedConsultationScreen(booking: booking),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CompletedConsultationScreen extends StatefulWidget {
  const _CompletedConsultationScreen({required this.booking});

  final Booking booking;

  @override
  State<_CompletedConsultationScreen> createState() =>
      _CompletedConsultationScreenState();
}

class _CompletedConsultationScreenState
    extends State<_CompletedConsultationScreen> {
  late Future<String?> _notes;

  @override
  void initState() {
    super.initState();
    _notes = _loadNotes();
  }

  Future<String?> _loadNotes() =>
      context.read<AppState>().readSessionNotes(widget.booking.id);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final booking = widget.booking;
    final user = state.user;
    if (user?.role != UserRole.instructor || user?.id != booking.instructorId) {
      return Scaffold(
        appBar: AppBar(title: const Text('Completed consultation')),
        body: const Center(child: Text('This consultation is unavailable.')),
      );
    }
    final slot = state.repo.slotById(booking.slotId);
    return Scaffold(
      appBar: AppBar(title: const Text('Completed consultation')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (slot != null) Text(fmtDateTime(slot.start)),
          const SectionHeader('Topic'),
          SelectableText(
            booking.topic.isEmpty ? 'No topic recorded.' : booking.topic,
          ),
          const SizedBox(height: 16),
          const SectionHeader('Session notes'),
          FutureBuilder<String?>(
            future: _notes,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator(
                  semanticsLabel: 'Loading session notes',
                );
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Could not load session notes.'),
                    TextButton(
                      onPressed: () => setState(() => _notes = _loadNotes()),
                      child: const Text('Retry'),
                    ),
                  ],
                );
              }
              final text = snapshot.data?.trim() ?? '';
              return SelectableText(
                text.isEmpty ? 'No session notes recorded.' : text,
              );
            },
          ),
          if (booking.attachmentPath != null && booking.fileName != null) ...[
            const SizedBox(height: 16),
            const SectionHeader('Attachment'),
            Align(
              alignment: Alignment.centerLeft,
              child: BookingAttachmentButton(booking: booking),
            ),
          ],
        ],
      ),
    );
  }
}
