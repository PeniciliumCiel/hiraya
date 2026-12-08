import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../models/app_user.dart';
import '../../models/booking.dart';
import '../../models/slot.dart';
import '../../state/app_state.dart';

class AppointmentCalendarScreen extends StatefulWidget {
  const AppointmentCalendarScreen({super.key});

  @override
  State<AppointmentCalendarScreen> createState() =>
      _AppointmentCalendarScreenState();
}

class _AppointmentCalendarScreenState extends State<AppointmentCalendarScreen> {
  late DateTime _month;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _month = DateTime(today.year, today.month);
    _selectedDay = DateTime(today.year, today.month, today.day);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.me;
    final source = user.role == UserRole.student
        ? state.repo.bookingsForStudent(user.id)
        : state.repo.bookingsForInstructor(user.id);
    final now = DateTime.now();
    final appointments = [
      for (final booking in source)
        if (booking.status.isActive)
          if (state.repo.slotById(booking.slotId) case final Slot slot)
            if (slot.end.isAfter(now))
              _CalendarAppointment(
                booking: booking,
                slot: slot,
                otherPerson: user.role == UserRole.student
                    ? state.repo.userById(booking.instructorId)?.name ??
                          'Instructor'
                    : state.repo.userById(booking.studentId)?.name ?? 'Student',
              ),
    ]..sort((a, b) => a.slot.start.compareTo(b.slot.start));
    final dayAppointments = appointments
        .where((appointment) => sameDay(appointment.slot.start, _selectedDay))
        .toList();
    final theme = Theme.of(context);

    final calendar = _MonthCalendar(
      month: _month,
      selectedDay: _selectedDay,
      appointments: appointments,
      onPrevious: () => _changeMonth(-1),
      onNext: () => _changeMonth(1),
      onSelectDay: _selectDay,
      onToday: () => _selectDay(DateTime.now()),
    );
    final agenda = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          fmtDate(_selectedDay),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            '${dayAppointments.length} upcoming ${dayAppointments.length == 1 ? 'meeting' : 'meetings'}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (dayAppointments.isEmpty)
          const EmptyState(
            icon: Icons.event_available_outlined,
            message: 'No upcoming meetings on this day.',
          )
        else
          ...dayAppointments.map(
            (appointment) => _AppointmentCard(appointment: appointment),
          ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Text(
          'Upcoming meetings',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Your consultation schedule at a glance.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 780) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: calendar),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: agenda),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: calendar,
                  ),
                ),
                const SizedBox(height: 22),
                agenda,
              ],
            );
          },
        ),
      ],
    );
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = DateTime(day.year, day.month, day.day);
      _month = DateTime(day.year, day.month);
    });
  }

  void _changeMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      final lastDay = DateTime(_month.year, _month.month + 1, 0).day;
      _selectedDay = DateTime(
        _month.year,
        _month.month,
        _selectedDay.day.clamp(1, lastDay).toInt(),
      );
    });
  }
}

class _CalendarAppointment {
  const _CalendarAppointment({
    required this.booking,
    required this.slot,
    required this.otherPerson,
  });

  final Booking booking;
  final Slot slot;
  final String otherPerson;
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.selectedDay,
    required this.appointments,
    required this.onPrevious,
    required this.onNext,
    required this.onSelectDay,
    required this.onToday,
  });

  final DateTime month;
  final DateTime selectedDay;
  final List<_CalendarAppointment> appointments;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onToday;

  static const _weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _weekdayNames = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];
  static const _monthLabels = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final firstWeekday = DateTime(month.year, month.month, 1).weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cellCount = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${_monthLabels[month.month - 1]} ${month.year}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onToday,
                icon: const Icon(Icons.today_outlined),
                label: const Text('Today'),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < _weekdayLabels.length; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        _weekdayLabels[i],
                        semanticsLabel: _weekdayNames[i],
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cellCount,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 2,
                mainAxisExtent: 24.0 + MediaQuery.textScalerOf(context)
                    .scale(16).clamp(32.0, 64.0).toDouble(),
              ),
              itemBuilder: (context, index) {
                final dayNumber = index - firstWeekday + 1;
                if (dayNumber < 1 || dayNumber > daysInMonth) {
                  return const SizedBox.shrink();
                }

                final day = DateTime(month.year, month.month, dayNumber);
                final isSelected = sameDay(day, selectedDay);
                final isToday = sameDay(day, DateTime.now());
                final dayBookings = appointments.where(
                  (appointment) => sameDay(appointment.slot.start, day),
                ).toList();
                final count = dayBookings.length;
                final confirmed = dayBookings.where(
                  (appointment) => appointment.booking.status == BookingStatus.confirmed,
                ).length;
                final statusDescription = '$count meetings, $confirmed confirmed';
                final marker = isSelected
                    ? colors.onPrimary
                    : confirmed == count ? colors.primary : colors.tertiary;
                final foreground = isSelected
                    ? colors.onPrimary
                    : colors.onSurface;

                return Semantics(
                  label: '${fmtDate(day)}, ${day.year}, $statusDescription${isToday ? ', today' : ''}',
                  selected: isSelected,
                  button: true,
                  onTap: () => onSelectDay(day),
                  excludeSemantics: true,
                  child: Material(
                    color: isSelected ? colors.primary : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: isToday && !isSelected
                          ? BorderSide(color: colors.primary)
                          : BorderSide.none,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelectDay(day),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$dayNumber',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: foreground,
                                    fontWeight: isSelected || isToday
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(height: 2),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${confirmed == count ? '' : '! '}$count',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: marker,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text('Number = meeting count', style: theme.textTheme.labelSmall),
                Text('! = awaiting action', style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.tertiary,
                )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.appointment});

  final _CalendarAppointment appointment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final booking = appointment.booking;
    final slot = appointment.slot;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.event_note_rounded,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appointment.otherPerson,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  StatusChip(booking.status),
                  const SizedBox(height: 5),
                  Text(fmtRange(slot.start, slot.end)),
                  const SizedBox(height: 3),
                  Text(
                    booking.topic,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
