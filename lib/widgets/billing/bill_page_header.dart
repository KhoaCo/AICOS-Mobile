import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../aicos_logo.dart';

class BillPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const BillPageHeader({required this.title, this.actions, super.key});
  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(126);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 126,
    foregroundColor: Colors.white,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    backgroundColor: AppColors.primary,
    automaticallyImplyLeading: false,
    flexibleSpace: const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    ),
    titleSpacing: 0,
    title: Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AicosLogo(width: 58),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AICOS',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
                Text('Smart Coffee Chain', style: TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const BackButton(),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (actions?.isNotEmpty == true)
              ...actions!
            else
              const SizedBox(width: 48),
          ],
        ),
      ],
    ),
  );
}
