import 'package:flutter/material.dart';

/// Supported payment methods.
enum PaymentMethod {
  cash('Cash', Icons.payments_rounded),
  upi('UPI', Icons.qr_code_2_rounded),
  card('Card', Icons.credit_card_rounded),
  other('Other', Icons.more_horiz_rounded);

  const PaymentMethod(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Parses a stored name; falls back to [other] for unknown values.
  static PaymentMethod fromName(String? name) {
    return PaymentMethod.values.firstWhere(
      (m) => m.name == name,
      orElse: () => PaymentMethod.other,
    );
  }
}
