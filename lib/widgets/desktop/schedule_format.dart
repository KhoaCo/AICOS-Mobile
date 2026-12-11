/// Words and numbers the schedule page prints.
const scheduleWeekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

String scheduleDm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

String scheduleHoursText(double h) =>
    h == h.roundToDouble() ? '${h.round()}' : h.toStringAsFixed(1);
