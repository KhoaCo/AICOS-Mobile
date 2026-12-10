import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_split_bill_repository.dart';
import '../services/main_backend_client.dart';

/// One line of the history of a split plan.
class SplitChange {
  const SplitChange({required this.when, required this.actor});
  final DateTime? when;
  final String actor;
}

/// Sharing what was ordered at a table into payment groups ("Tách bill") on the real Backend, with the repository the phone uses
/// ([MainSplitBillRepository]): the draft is kept here, one save sends the whole plan with the version and fingerprint it was read with,
/// and a save without an answer can only be sent again as the same request.
///
/// The Backend keeps ONE root bill: a plan only says who has which items. Paying a group is not open on the Backend, so nothing here
/// moves money.
class DesktopSplitBillController extends ChangeNotifier {
  DesktopSplitBillController({
    required this.repository,
    required this.names,
    this.onExpired,
  });
  final MainSplitBillRepository repository;
  final Future<Map<String, String>> Function(Iterable<String>) names;
  final VoidCallback? onExpired;

  JsonObject? plan;
  List<JsonObject> groups = [];
  bool busy = false, dirty = false;

  /// Why the last action did not work, in words for the cashier.
  String? error;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  List<JsonObject> get lines => jsonObjects(plan?['lines'] ?? []);

  /// Send again the save that had no answer (nothing else can be saved before).
  bool get uncertain => repository.uncertain;
  bool get stale => plan?['stale'] == true;

  /// The plan can be changed: the Backend allows it, it is not out of date and nothing is running or unsure.
  bool get canEdit =>
      !busy &&
      !uncertain &&
      error == null &&
      plan?['editable'] == true &&
      !stale;
  int get rootTotal => plan == null ? 0 : wholeVnd(plan!['rootTotal']);

  int _price(String orderItemId) {
    final line = lines.where((l) => l['orderItemId'] == orderItemId);
    return line.isEmpty ? 0 : wholeVnd(line.first['unitPrice']);
  }

  /// What the items of one group add up to (before discount, tax and fees).
  int subtotal(JsonObject group) => jsonObjects(group['items']).fold<int>(
    0,
    (sum, slot) =>
        sum + (slot['quantity'] as int) * _price(slot['orderItemId'] as String),
  );

  int get allocated => groups.fold<int>(0, (sum, g) => sum + subtotal(g));
  int get linesTotal => lines.fold<int>(
    0,
    (sum, l) => sum + (l['quantity'] as int) * wholeVnd(l['unitPrice']),
  );

  /// What the Backend says is shared / not shared while the draft is saved, what the draft would make it while it is not.
  int get allocatedShown =>
      dirty ? allocated : wholeVnd(plan?['allocatedSubtotal'] ?? 0);
  int get unallocatedShown => dirty
      ? linesTotal - allocated
      : wholeVnd(plan?['unallocatedSubtotal'] ?? 0);

  /// How many of this line nobody has taken yet, [except] one group's own share not counted as taken.
  int remaining(JsonObject line, {int? except}) {
    var taken = 0;
    for (var g = 0; g < groups.length; g++) {
      if (g == except) continue;
      for (final slot in jsonObjects(groups[g]['items'])) {
        if (slot['orderItemId'] == line['orderItemId']) {
          taken += slot['quantity'] as int;
        }
      }
    }
    return (line['quantity'] as int) - taken;
  }

  static String newGroupId() => MainSplitBillRepository.newId();

  void _accept(JsonObject next) {
    plan = next;
    groups = [
      for (final g in jsonObjects(next['groups']))
        {
          'id': g['id'],
          'name': g['name'],
          'items': [
            for (final i in jsonObjects(g['items']))
              {'orderItemId': i['orderItemId'], 'quantity': i['quantity']},
          ],
        },
    ];
    dirty = false;
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await action();
      return true;
    } on SessionExpiredException {
      onExpired?.call();
      return false;
    } on MainBackendException catch (e) {
      error = uncertain
          ? 'Chưa rõ kết quả lưu. Gửi lại đúng yêu cầu cũ, không lưu bản khác.'
          : e.statusCode == 503
          ? 'Hệ thống chưa bật chia nhóm thanh toán.'
          : 'Phân bổ đã thay đổi hoặc không hợp lệ. Tải lại để đối chiếu.';
      return false;
    } on AuthenticationException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = uncertain
          ? 'Chưa rõ kết quả lưu. Gửi lại đúng yêu cầu cũ, không lưu bản khác.'
          : 'Chưa đọc được phân bổ. Tải lại để đối chiếu.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> load() => _run(() async => _accept(await repository.refresh()));

  /// Reads the plan again; the draft that was not saved is dropped (the screen asks first).
  Future<bool> reload() => uncertain ? Future.value(false) : load();

  Future<bool> save() =>
      _run(() async => _accept(await repository.save(groups)));
  Future<bool> retry() => _run(() async => _accept(await repository.retry()));

  /// A bill that changed after the plan was made: every group is emptied so the items can be chosen again on the new bill.
  Future<bool> restart() => _run(
    () async => _accept(
      await repository.save([
        for (final g in groups)
          {'id': g['id'], 'name': g['name'], 'items': <JsonObject>[]},
      ]),
    ),
  );

  void addGroup(String name) {
    if (!canEdit || groups.length >= 20) return;
    groups.add({'id': newGroupId(), 'name': name, 'items': <JsonObject>[]});
    dirty = true;
    _notify();
  }

  void rename(int index, String name) {
    if (!canEdit) return;
    groups[index]['name'] = name;
    dirty = true;
    _notify();
  }

  /// Only a group with no items is removed.
  void remove(int index) {
    if (!canEdit || jsonObjects(groups[index]['items']).isNotEmpty) return;
    groups.removeAt(index);
    dirty = true;
    _notify();
  }

  void setItems(int index, List<JsonObject> items) {
    if (!canEdit) return;
    groups[index]['items'] = items;
    dirty = true;
    _notify();
  }

  /// The saves of this bill with who made them, newest first as the Backend lists them.
  Future<List<SplitChange>> history() async {
    final rows = await repository.history();
    final who = await names(rows.map((r) => r['actorId']).whereType<String>());
    return [
      for (final r in rows)
        SplitChange(
          when: DateTime.tryParse('${r['createdAtUtc']}')?.toLocal(),
          actor: who[r['actorId']] ?? 'Chưa rõ nhân viên',
        ),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
