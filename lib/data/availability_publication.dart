import '../models/instructor_availability.dart';
import '../models/slot.dart';

/// Plans the changes for one weekday in the next four calendar weeks.
class AvailabilityPublication {
  AvailabilityPublication(this.schedule, this.now)
    : _firstDay = DateTime(now.year, now.month, now.day),
      _until = DateTime(now.year, now.month, now.day + 28);

  final InstructorAvailability schedule;
  final DateTime now;
  final DateTime _firstDay;
  final DateTime _until;

  bool includes(Slot slot) {
    if (slot.instructorId != schedule.instructorId ||
        !slot.start.isBefore(_until) ||
        !slot.end.isAfter(_firstDay)) {
      return false;
    }
    final start = slot.start.isBefore(_firstDay) ? _firstDay : slot.start;
    final offset = (schedule.weekday - start.weekday) % DateTime.daysPerWeek;
    if (offset == 0) return true;

    // A slot starting on another weekday can still block an overlapping time.
    final editedDay = DateTime(start.year, start.month, start.day + offset);
    return editedDay.isBefore(_until) && editedDay.isBefore(slot.end);
  }

  ({
    List<Slot> remove,
    List<({DateTime start, DateTime end})> add,
    int bookedCount,
  })
  plan(Iterable<Slot> slots) {
    final remove = <Slot>[];
    final kept = <Slot>[];
    var bookedCount = 0;
    for (final slot in slots.where(includes)) {
      final onEditedDay =
          slot.start.weekday == schedule.weekday &&
          !slot.start.isBefore(_firstDay);
      if (onEditedDay && !slot.isLocked) {
        remove.add(slot);
      } else {
        kept.add(slot);
        if (onEditedDay) bookedCount++;
      }
    }

    final add = <({DateTime start, DateTime end})>[];
    if (schedule.isAvailable) {
      for (var offset = 0; offset < 28; offset++) {
        final day = DateTime(now.year, now.month, now.day + offset);
        if (day.weekday != schedule.weekday) continue;
        for (
          var minute = schedule.startMinute;
          minute + schedule.slotMinutes <= schedule.endMinute;
          minute += schedule.slotMinutes
        ) {
          final start = DateTime(day.year, day.month, day.day, 0, minute);
          if (!start.isAfter(now)) continue;
          final end = start.add(Duration(minutes: schedule.slotMinutes));
          if (kept.any(
            (slot) => slot.start.isBefore(end) && start.isBefore(slot.end),
          )) {
            continue;
          }
          final existing = remove.indexWhere(
            (slot) =>
                slot.start.isAtSameMomentAs(start) &&
                slot.end.isAtSameMomentAs(end),
          );
          if (existing >= 0) {
            remove.removeAt(existing);
          } else {
            add.add((start: start, end: end));
          }
        }
      }
    }
    return (remove: remove, add: add, bookedCount: bookedCount);
  }
}
