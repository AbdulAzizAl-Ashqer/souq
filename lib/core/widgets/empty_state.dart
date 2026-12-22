import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

// ============================================================
// شاشة "فاضية" — مش لحظة حزينة، هي دعوة للتصرّف:
// بتقول شو الوضع وشو الخطوة الجاية، بزر واضح.
// ============================================================
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 120),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // القوس — نفس شكل المتجر
              Container(
                    width: 150,
                    height: 180,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(75),
                        bottom: Radius.circular(18),
                      ),
                    ),
                    child: Icon(icon, size: 58, color: AppColors.brand),
                  )
                  .animate()
                  .fadeIn(duration: 450.ms)
                  .scaleXY(
                    begin: 0.85,
                    end: 1,
                    curve: Curves.easeOutBack,
                    duration: 600.ms,
                  ),
              const SizedBox(height: 28),
              ...[
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.7,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(onPressed: onAction, child: Text(actionLabel)),
                  ]
                  .animate(interval: 80.ms, delay: 200.ms)
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: 0.3, end: 0, curve: AppMotion.curve),
            ],
          ),
        ),
      ),
    );
  }
}
