import 'package:flutter/material.dart';
import 'package:jiaban/core/providers/language_provider.dart';
import 'package:provider/provider.dart';

import 'payment_section.dart';

/// Wrapper untuk PaymentSection dengan multi-language support
class LocalizedPaymentSection extends StatelessWidget {
  final PaymentSection child;

  const LocalizedPaymentSection({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        return child;
      },
    );
  }
}
