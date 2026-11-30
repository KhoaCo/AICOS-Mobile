String mainTime(DateTime time) =>
    '${time.day.toString().padLeft(2, '0')}/'
    '${time.month.toString().padLeft(2, '0')}/${time.year} '
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String hourMinute(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String formatVnd(int? value) => value == null
    ? 'Chưa có dữ liệu'
    : '${value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]}.')}đ';

/// A long identifier (a table-session UUID) shortened for screens: the first 8 characters. Short values stay as they are.
String shortId(String? value) => value == null
    ? 'Chưa có dữ liệu'
    : (value.length > 12 ? value.substring(0, 8) : value);

/// A transaction reference shortened for slips and screens: its letters prefix plus the last 8 characters (the full value stays in Backend).
String shortTxnRef(String? ref) {
  if (ref == null || ref.trim().isEmpty) return 'Chưa có dữ liệu';
  if (ref.length <= 14) return ref;
  const known = ['AICOS', 'BILL', 'CASH'];
  final upper = ref.toUpperCase();
  final prefix = known.firstWhere(upper.startsWith, orElse: () => '');
  final tail = ref.substring(ref.length - 8).toUpperCase();
  return prefix.isEmpty ? tail : '$prefix-$tail';
}
