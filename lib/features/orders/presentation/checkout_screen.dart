import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../auth/application/auth_providers.dart';
import '../../cart/application/cart_controller.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../application/orders_providers.dart';
import '../data/orders_repository.dart';
import '../domain/order.dart';
import 'widgets/order_widgets.dart';

// ============================================================
// صفحة إتمام الطلب.
// 1) الزبون بيعبّي عنوان التوصيل
// 2) "ادفع" ← place_order بالقاعدة (طلب pending)
// 3) Edge Function بتفتح صفحة دفع عند Stripe ← بننقل الزبون عليها
// 4) Stripe بيرجّعه على /checkout/success
// ============================================================
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  static const _addressKey = 'address_v1';

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _line = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restoreAddress();
  }

  /// بنتذكّر آخر عنوان ← الطلب الجاي أسرع
  Future<void> _restoreAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_addressKey);
    if (raw != null) {
      final a = ShippingAddress.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (a != null && mounted) {
        _name.text = a.name;
        _phone.text = a.phone;
        _city.text = a.city;
        _line.text = a.line;
        return;
      }
    }
    final profile = await ref.read(profileProvider.future);
    if (mounted && _name.text.isEmpty) _name.text = profile?.fullName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _line.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_busy || !_form.currentState!.validate()) return;
    final lines = ref.read(cartLinesProvider);
    if (lines.isEmpty) return;

    final address = ShippingAddress(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      city: _city.text.trim(),
      line: _line.text.trim(),
    );

    setState(() => _busy = true);
    final repo = ref.read(ordersRepositoryProvider);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_addressKey, jsonEncode(address.toJson()));

      final orderId = await repo.placeOrder(lines, address);
      ref.invalidate(myOrdersProvider);
      final url = await repo.startPayment(orderId);
      await openPaymentPage(url);
      // ما منرجّع _busy = false ← الصفحة رح تنتقل لـ Stripe
    } on OrderException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnackBar(
        context,
        'حدث خطأ غير متوقع. حاول مرة أخرى.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartLinesProvider);
    final totals = ref.watch(cartTotalsProvider);

    if (lines.isEmpty && !_busy) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('السلة فارغة', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.go('/'),
                child: const Text('تصفّح المنتجات'),
              ),
            ],
          ),
        ),
      );
    }

    final sections = <Widget>[
      const _SectionTitle('عنوان التوصيل'),
      _Card(
        child: Form(
          key: _form,
          child: Column(
            children: [
              _field(
                _name,
                'الاسم الكامل',
                Icons.person_outline_rounded,
                autofill: AutofillHints.name,
              ),
              _field(
                _phone,
                'رقم الهاتف',
                Icons.phone_outlined,
                keyboard: TextInputType.phone,
                autofill: AutofillHints.telephoneNumber,
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                ],
                validator:
                    (v) =>
                        (v ?? '').replaceAll(RegExp(r'\D'), '').length < 7
                            ? 'أدخل رقم هاتف صحيح'
                            : null,
                ltr: true,
              ),
              _field(
                _city,
                'المدينة',
                Icons.location_city_outlined,
                autofill: AutofillHints.addressCity,
              ),
              _field(
                _line,
                'العنوان التفصيلي',
                Icons.home_outlined,
                autofill: AutofillHints.streetAddressLine1,
                hint: 'الحي، الشارع، رقم المبنى',
                last: true,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      _SectionTitle('المنتجات (${ref.watch(cartCountProvider)})'),
      _Card(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < lines.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AppColors.line,
                ),
              _LineRow(line: lines[i]),
            ],
          ],
        ),
      ),
      const SizedBox(height: 24),
      const _SectionTitle('الملخص'),
      _Card(
        child: Column(
          children: [
            _row('المجموع الفرعي', formatPrice(totals.subtotal)),
            _row(
              'الشحن',
              totals.shipping == 0 ? 'مجاني' : formatPrice(totals.shipping),
              highlight: totals.shipping == 0,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.line),
            ),
            _row('الإجمالي', formatPrice(totals.total), bold: true),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const _TestModeNote(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'إتمام الطلب',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
                  children: sections
                      .animate(interval: 50.ms)
                      .fadeIn(duration: 350.ms, curve: AppMotion.curve)
                      .slideY(begin: 0.06, end: 0, curve: AppMotion.curve),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _PayBar(total: totals.total, busy: _busy, onPay: _pay),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    String? autofill,
    String? hint,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
    bool ltr = false,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        inputFormatters: formatters,
        textDirection: ltr ? TextDirection.ltr : null,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        autofillHints: autofill == null ? null : [autofill],
        enabled: !_busy,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 20),
        ),
        validator:
            validator ??
            (v) => (v ?? '').trim().length < 2 ? 'هذا الحقل مطلوب' : null,
        onFieldSubmitted: last ? (_) => _pay() : null,
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool bold = false,
    bool highlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: bold ? AppColors.ink : AppColors.muted,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              fontSize: bold ? 16 : 14,
            ),
          ),
          const Spacer(),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              fontSize: bold ? 18 : 14,
              color: highlight ? AppColors.brand : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    // الحقول جوّا البطاقة البيضا لازم تكون رمادية فاتحة
    child: Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: Theme.of(
          context,
        ).inputDecorationTheme.copyWith(fillColor: AppColors.ground),
      ),
      child: child,
    ),
  );
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 54,
            child: ArchFrame(
              bottomRadius: 8,
              child: ProductArtwork(product: line.product),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'الكمية: ${line.qty}',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Text(
            formatPrice(line.totalCents),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// تنبيه الوضع التجريبي + رقم بطاقة الاختبار (بتنسخه بضغطة)
class _TestModeNote extends StatelessWidget {
  const _TestModeNote();

  static const _card = '4242 4242 4242 4242';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 20,
            color: AppColors.brand,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'دفع آمن عبر Stripe',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 4),
                const Text(
                  'وضع تجريبي: لن يُخصم أي مبلغ. استخدم بطاقة الاختبار بأي تاريخ مستقبلي وأي رمز CVC.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Clipboard.setData(
                      const ClipboardData(text: '4242424242424242'),
                    );
                    showAppSnackBar(context, 'تم نسخ رقم البطاقة');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          _card,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PayBar extends StatelessWidget {
  const _PayBar({required this.total, required this.busy, required this.onPay});

  final int total;
  final bool busy;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 588),
              child: FilledButton(
                onPressed: busy ? null : onPay,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: AppColors.brand.withValues(
                    alpha: 0.85,
                  ),
                  disabledForegroundColor: Colors.white,
                ),
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  child:
                      busy
                          ? const Row(
                            key: ValueKey('busy'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('جارٍ تحويلك إلى صفحة الدفع'),
                            ],
                          )
                          : Text(
                            'ادفع ${formatPrice(total)}',
                            key: const ValueKey('pay'),
                          ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
