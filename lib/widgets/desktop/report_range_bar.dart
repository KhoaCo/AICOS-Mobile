import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../theme/app_theme.dart';

/// Opens the date picker for [reports] (at most 93 days) and reads the range the cashier picked.
Future<void> pickReportRange(
  BuildContext context,
  DesktopReportsController reports,
) async {
  final today = reports.today;
  final picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(today.year - 2),
    lastDate: DateTime(today.year, today.month, today.day),
    initialDateRange: DateTimeRange(
      start: reports.period.first,
      end: reports.period.last,
    ),
    helpText:
        'Khoản thu chi nhánh · Tối đa ${DesktopReportsController.maxDays} ngày',
    cancelText: 'Quay lại',
    saveText: 'Áp dụng',
    confirmText: 'Xác nhận',
    fieldStartLabelText: 'Từ ngày',
    fieldEndLabelText: 'Đến ngày',
    errorFormatText: 'Ngày chưa đúng định dạng',
    errorInvalidRangeText: 'Ngày kết thúc phải từ ngày bắt đầu trở đi',
  );
  if (picked != null) await reports.setRange(picked.start, picked.end);
}

/// Above the report: the ready-made ranges, the date picker, a reload, and (at the right) a button that copies the report as CSV.
class ReportRangeBar extends StatelessWidget {
  const ReportRangeBar({required this.reports, super.key});
  final DesktopReportsController reports;

  /// There is no file saver on this app yet: the CSV goes to the clipboard, to be pasted into a spreadsheet.
  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: reports.toCsv()));
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Đã sao chép báo cáo dạng CSV. Dán vào Excel hoặc Google Sheets để lưu.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final preset in ReportPreset.values)
          ChoiceChip(
            key: Key('report-preset-${preset.name}'),
            selected: reports.preset == preset,
            showCheckmark: false,
            selectedColor: AppColors.primaryContainer,
            backgroundColor: AppColors.surfaceContainerLowest,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: reports.preset == preset
                  ? Colors.white
                  : AppColors.onSurface,
            ),
            onSelected: reports.loading
                ? null
                : (_) => reports.usePreset(preset),
            label: Text(preset.label),
          ),
        OutlinedButton.icon(
          key: const Key('report-range'),
          onPressed: reports.loading
              ? null
              : () => pickReportRange(context, reports),
          icon: const Icon(Icons.calendar_month_outlined, size: 18),
          label: Text(reports.period.label),
        ),
        IconButton(
          key: const Key('report-refresh'),
          tooltip: 'Tải lại báo cáo',
          onPressed: reports.loading ? null : reports.load,
          icon: const Icon(Icons.refresh),
        ),
        OutlinedButton.icon(
          key: const Key('report-export'),
          onPressed: reports.data == null ? null : () => _copy(context),
          icon: const Icon(Icons.content_copy_outlined, size: 18),
          label: const Text('Sao chép báo cáo'),
        ),
      ],
    ),
  );
}
