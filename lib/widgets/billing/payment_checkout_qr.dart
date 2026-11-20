import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class PaymentCheckoutQr extends StatelessWidget {
  const PaymentCheckoutQr({
    required this.data,
    required this.semanticsLabel,
    super.key,
  });
  final String data, semanticsLabel;

  @override
  Widget build(BuildContext context) => Center(
    child: QrImageView(
      data: data,
      size: 240,
      backgroundColor: Colors.white,
      semanticsLabel: semanticsLabel,
    ),
  );
}
