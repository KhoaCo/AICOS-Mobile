import 'package:aicos_mobile/models/serving_task.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/demo_serving_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final repository = DemoServingRepository.instance;

  tearDown(repository.resetDemoData);

  test('serving task chỉ được một nhân viên nhận và hoàn tất', () {
    final task = repository.tasks.firstWhere(
      (item) => item.item.status == OrderItemStatus.ready,
    );

    expect(repository.claim(task, 'Minh Anh'), ServingActionResult.success);
    expect(
      repository.claim(task, 'Nhân viên khác'),
      ServingActionResult.alreadyClaimed,
    );

    final claimedTask = repository.tasks.firstWhere(
      (item) => item.id == task.id,
    );
    expect(claimedTask.item.status, OrderItemStatus.serving);
    expect(claimedTask.assignee, 'Minh Anh');
    expect(
      repository.release(claimedTask, 'Nhân viên khác'),
      ServingActionResult.alreadyClaimed,
    );
    expect(
      repository.markServed(claimedTask, 'Minh Anh'),
      ServingActionResult.success,
    );

    final servedTask = repository.tasks.firstWhere(
      (item) => item.id == task.id,
    );
    expect(servedTask.item.status, OrderItemStatus.served);
  });
}
