import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../data/orders_repository.dart';
import '../../domain/order.dart';

const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// "6 ديسمبر 2026"
String formatOrderDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "6 ديسمبر، 9:41"
String formatOrderDateTime(DateTime d) =>
    '${d.day} ${_months[d.month - 1]}، ${d.hour}:${d.minute.toString().padLeft(2, '0')}';

/// كبسولة الحالة: لون لكل حالة
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      OrderStatus.pending => (const Color(0xFFFBEFD9), const Color(0xFF8A5A12)),
      OrderStatus.paid => (const Color(0xFFDDEFEC), AppColors.brand),
      OrderStatus.shipped => (AppColors.ink, Colors.white),
      OrderStatus.cancelled => (
        const Color(0xFFF3E1E1),
        const Color(0xFF9B2C2C),
      ),
    };
    return AnimatedContainer(
      duration: AppMotion.medium,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// افتح صفحة دفع Stripe بنفس التبويب (والزبون بيرجع لتطبيقنا بعد الدفع)
Future<void> openPaymentPage(Uri url) =>
    launchUrl(url, webOnlyWindowName: '_self');

/// إكمال دفع طلب معلّق (لو الزبون سكّر صفحة Stripe قبل ما يدفع)
Future<void> resumePayment(
  BuildContext context,
  OrdersRepository repo,
  int orderId,
) async {
  try {
    final url = await repo.startPayment(orderId);
    await openPaymentPage(url);
  } on OrderException catch (e) {
    if (context.mounted) showAppSnackBar(context, e.message, isError: true);
  }
}
