import 'package:flutter/material.dart';

import 'settings_card.dart';

/// The Barista's card in Cài đặt: how slips and labels are printed. The app never prints by itself; it asks the Backend, which sends the job
/// to the bar's printer and records the result.
class BaristaDevicesCard extends StatelessWidget {
  const BaristaDevicesCard({super.key});

  @override
  Widget build(BuildContext context) => const SettingsCard(
    title: 'Phiếu và tem',
    icon: Icons.print_outlined,
    children: [
      SettingsRow('In tem và phiếu', 'Qua máy in của quầy, do hệ thống gửi'),
      SettingsNote(
        'Ứng dụng chỉ gửi yêu cầu in lên hệ thống, không in trực tiếp và không tự đánh dấu đã in. Xem kết quả in ở chi tiết từng phiếu.',
        valueKey: Key('settings-barista-print-note'),
      ),
    ],
  );
}
