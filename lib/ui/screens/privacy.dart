import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Disclaimer & Privacy Policy.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _intro = 'This application is designed strictly for entertainment purposes only.';

  static const _sections = [
    (
      '1. User Responsibility',
      'You use this application entirely at your own risk. We are not responsible for any loss, damage or harm resulting from its use, to the extent permitted by applicable law.',
    ),
    (
      '2. Advertisements',
      'This application may display advertisements provided by third-party advertising partners. We are not responsible for third-party advertisements, products, services or external links.',
    ),
    (
      '3. Privacy',
      'We respect your privacy. The application or its third-party partners may collect certain information for advertising, analytics and app functionality, as described in the applicable privacy policy.',
    ),
    (
      '4. No Guarantee',
      'We do not guarantee uninterrupted, error-free operation or availability of the application. We are not liable for technical issues, device problems or data loss, to the extent permitted by law.',
    ),
    (
      '5. Acceptance',
      'By using this application, you agree to this disclaimer and applicable terms.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return AppBackground(
      digits: false,
      child: SafeArea(
        child: Column(
          children: [
            const TitleBar(title: 'PRIVACY'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                children: [
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('🔒 Disclaimer & Privacy Policy', style: nunito(21, weight: 1000, color: ch.ink)),
                        ),
                        const SizedBox(height: 8),
                        Text(_intro, style: nunito(15, weight: 700, color: ch.sub, height: 1.35)),
                        const SizedBox(height: 16),
                        for (final s in _sections) ...[
                          Semantics(
                            header: true,
                            child: Text(s.$1, style: nunito(18, weight: 900, color: ch.ink)),
                          ),
                          const SizedBox(height: 4),
                          Text(s.$2, style: nunito(15, weight: 600, color: ch.sub, height: 1.35)),
                          const SizedBox(height: 14),
                        ],
                        Text(
                          'Thank you for playing! Enjoy responsibly.',
                          style: nunito(16, weight: 800, color: ch.ink),
                        ),
                        const SizedBox(height: 6),
                        Text('© All Rights Reserved', style: nunito(13, weight: 700, color: ch.sub)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
