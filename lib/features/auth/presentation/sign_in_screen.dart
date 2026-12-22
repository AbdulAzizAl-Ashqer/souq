import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../application/auth_providers.dart';
import '../data/auth_error_messages.dart';
import 'widgets/auth_scaffold.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  // مفتاح الفورم: من خلاله منفحص كل الحقول مرة وحدة
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false; // عشان نمنع الضغط مرتين ونعرض دائرة تحميل
  bool _obscure = true; // إخفاء كلمة السر

  @override
  void dispose() {
    // لازم نتخلص من الـ controllers لما الشاشة تنسكر، وإلا بتضل بالذاكرة
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // 1) افحص الحقول بالتطبيق أول
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      // 2) ابعت للسيرفر
      await ref
          .read(authRepositoryProvider)
          .signIn(email: _email.text.trim(), password: _password.text);
      // 3) دخلنا! ← ارجع للمكان اللي جيت منه (أو الرئيسية).
      // ليش منعملها بإيدنا؟ لما الصفحة مفتوحة بـ push (فوق تبويب)،
      // الـ Router ما بيشوفها بفحص الـ redirect ← كانت تضل واقفة.
      if (mounted) AuthScaffold.leave(context);
    } catch (e) {
      if (!mounted) return; // الشاشة ممكن تكون انسكرت وإحنا بنستنى
      showAppSnackBar(context, authErrorMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      mode: AuthMode.signIn,
      title: 'أهلاً من جديد',
      subtitle: 'سجّل دخولك لتكمل من حيث توقفت.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  textDirection: TextDirection.ltr, // الإيميل دايماً إنجليزي
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'إظهار' : 'إخفاء',
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  // بالدخول ما منفحص الطول — بس إنها مش فاضية
                  validator:
                      (v) =>
                          (v == null || v.isEmpty) ? 'أدخل كلمة المرور' : null,
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child:
                      _loading
                          ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                          : const Text('تسجيل الدخول'),
                ),
              ]
              // الحقول بتدخل وحدة ورا التانية
              .animate(interval: 60.ms, delay: 150.ms)
              .fadeIn(duration: 350.ms, curve: AppMotion.curve)
              .slideY(begin: 0.2, end: 0, curve: AppMotion.curve),
        ),
      ),
    );
  }
}
