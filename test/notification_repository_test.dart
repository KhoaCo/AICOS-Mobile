import 'package:aicos_mobile/repositories/demo_notification_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final repository = DemoNotificationRepository.instance;

  tearDown(repository.resetDemoData);

  test('mark read and mark all read update unread count', () {
    expect(repository.unreadCount, 3);

    repository.markRead('notification_001');
    expect(repository.unreadCount, 2);

    repository.markAllRead();
    expect(repository.unreadCount, 0);
    expect(repository.items.every((item) => item.isRead), isTrue);
  });
}
