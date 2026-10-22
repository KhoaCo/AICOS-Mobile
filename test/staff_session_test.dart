import 'package:aicos_mobile/models/staff_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('selects the active demo shift across day boundaries', () {
    final earlyNight = StaffShift.current(DateTime(2026, 10, 22, 2));
    final morning = StaffShift.current(DateTime(2026, 10, 22, 10));
    final afternoon = StaffShift.current(DateTime(2026, 10, 22, 18));
    final lateNight = StaffShift.current(DateTime(2026, 10, 22, 23));

    expect(earlyNight.name, 'Ca Tối');
    expect(earlyNight.startedAt, DateTime(2026, 10, 21, 22));
    expect(earlyNight.endsAt, DateTime(2026, 10, 22, 6));
    expect(morning.name, 'Ca Sáng');
    expect(afternoon.name, 'Ca Chiều');
    expect(lateNight.name, 'Ca Tối');
    expect(lateNight.endsAt, DateTime(2026, 10, 23, 6));
  });

  test('calculates worked and remaining time from shift timestamps', () {
    final shift = StaffShift.current(DateTime(2026, 10, 22, 10));
    final now = DateTime(2026, 10, 22, 10);

    expect(shift.workedAt(now), const Duration(hours: 4));
    expect(shift.remainingAt(now), const Duration(hours: 4));
    expect(shift.progressAt(now), .5);
  });
}
