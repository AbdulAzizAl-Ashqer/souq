import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../products/application/products_providers.dart';
import '../../products/domain/product.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../application/admin_providers.dart';

// ============================================================
// إضافة / تعديل منتج.
// الصورة: بتختارها من جهازك ← بتنرفع لـ Storage (رف الصور)
// ← Supabase بيعطينا رابط ← بنحفظ الرابط بعمود image_url.
// (الصورة نفسها مش بالجدول! الجدول بيحمل "عنوانها" بس)
// ============================================================
class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({super.key, this.productId});

  /// null = منتج جديد
  final int? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productId == null) return const _Form(product: null);

    final products = ref.watch(adminProductsProvider);
    return products.when(
      loading:
          () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
      error:
          (_, __) =>
              const Scaffold(body: Center(child: Text('تعذّر تحميل المنتج'))),
      data: (list) {
        final p = list.where((e) => e.id == productId).firstOrNull;
        if (p == null) {
          return const Scaffold(body: Center(child: Text('المنتج غير موجود')));
        }
        return _Form(product: p);
      },
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.product});

  final Product? product;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _desc = TextEditingController(text: widget.product?.description);
  late final _price = TextEditingController(
    text:
        widget.product == null
            ? ''
            : (widget.product!.priceCents / 100).toStringAsFixed(2),
  );
  late final _stock = TextEditingController(
    text: widget.product?.stock.toString() ?? '',
  );
  late ProductCategory _category =
      widget.product?.category ?? ProductCategory.home;
  late bool _active = widget.product?.isActive ?? true;

  Uint8List? _pickedBytes;
  String? _pickedMime;
  bool _saving = false;

  bool get _isNew => widget.product == null;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    // maxWidth + imageQuality ← بنصغّر الصورة قبل الرفع (أسرع وأوفر)
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      if (mounted) {
        showAppSnackBar(context, 'حجم الصورة أكبر من 5MB', isError: true);
      }
      return;
    }
    setState(() {
      _pickedBytes = bytes;
      _pickedMime = file.mimeType ?? _guessMime(file.name);
    });
  }

  String _guessMime(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// "12.5" ← 1250 سنت
  int? _parseCents(String v) {
    final d = double.tryParse(v.trim().replaceAll(',', '.'));
    if (d == null || d <= 0) return null;
    return (d * 100).round();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(adminRepositoryProvider);
    try {
      var imageUrl = widget.product?.imageUrl;
      if (_pickedBytes != null) {
        imageUrl = await repo.uploadImage(_pickedBytes!, _pickedMime!);
      }
      await repo.saveProduct(
        id: widget.product?.id,
        name: _name.text.trim(),
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        priceCents: _parseCents(_price.text)!,
        stock: int.parse(_stock.text.trim()),
        category: _category,
        isActive: _active,
        imageUrl: imageUrl,
      );
      ref.invalidate(adminProductsProvider);
      ref.invalidate(productsProvider);
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isNew ? 'تمت إضافة المنتج' : 'تم حفظ التعديلات',
      );
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        'تعذّر الحفظ. تأكد من الاتصال ومن صلاحيات المسؤول.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      Center(child: _imagePicker()),
      const SizedBox(height: 24),
      _card([
        TextFormField(
          controller: _name,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'اسم المنتج'),
          validator:
              (v) => (v ?? '').trim().length < 2 ? 'أدخل اسم المنتج' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _desc,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'الوصف',
            alignLabelWithHint: true,
          ),
        ),
      ]),
      const SizedBox(height: 12),
      _card([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _price,
                textDirection: TextDirection.ltr,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'السعر',
                  prefixText: '\$ ',
                ),
                validator:
                    (v) => _parseCents(v ?? '') == null ? 'سعر غير صحيح' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _stock,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'الكمية'),
                validator:
                    (v) => int.tryParse(v ?? '') == null ? 'أدخل رقماً' : null,
              ),
            ),
          ],
        ),
      ]),
      const SizedBox(height: 12),
      _card([
        const Text('القسم', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in ProductCategory.values)
              ChoiceChip(
                avatar: Icon(
                  c.icon,
                  size: 16,
                  color: c == _category ? Colors.white : AppColors.muted,
                ),
                label: Text(c.label),
                selected: c == _category,
                onSelected: (_) => setState(() => _category = c),
                showCheckmark: false,
                selectedColor: AppColors.ink,
                backgroundColor: AppColors.ground,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: TextStyle(
                  color: c == _category ? Colors.white : AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ]),
      const SizedBox(height: 12),
      _card([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          onChanged: (v) => setState(() => _active = v),
          activeTrackColor: AppColors.brand,
          title: const Text(
            'معروض في المتجر',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'عند الإيقاف يختفي المنتج من المتجر دون حذفه.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      ]),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew ? 'منتج جديد' : 'تعديل المنتج',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _form,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: sections
                  .animate(interval: 40.ms)
                  .fadeIn(duration: 300.ms)
                  .slideY(begin: 0.08, end: 0, curve: AppMotion.curve),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 528),
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: AppColors.brand.withValues(
                    alpha: 0.85,
                  ),
                  disabledForegroundColor: Colors.white,
                ),
                child:
                    _saving
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                        : Text(_isNew ? 'إضافة المنتج' : 'حفظ التعديلات'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// معاينة الصورة بشكل القوس — زي ما رح تبيّن بالمتجر بالزبط
  Widget _imagePicker() {
    final Widget image;
    if (_pickedBytes != null) {
      image = Image.memory(_pickedBytes!, fit: BoxFit.cover);
    } else if (widget.product != null) {
      image = ProductArtwork(product: widget.product!);
    } else {
      image = const ColoredBox(
        color: Colors.white,
        child: Center(
          child: Icon(
            Icons.add_photo_alternate_outlined,
            size: 40,
            color: AppColors.muted,
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'اختيار صورة المنتج',
      child: GestureDetector(
        onTap: _saving ? null : _pickImage,
        child: Column(
          children: [
            SizedBox(
              width: 170,
              height: 210,
              child: ArchFrame(
                child: AnimatedSwitcher(
                  duration: AppMotion.medium,
                  child: KeyedSubtree(
                    key: ValueKey(_pickedBytes?.hashCode ?? 0),
                    child: SizedBox.expand(child: image),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.photo_library_outlined,
                  size: 18,
                  color: AppColors.brand,
                ),
                const SizedBox(width: 6),
                Text(
                  _pickedBytes != null || widget.product?.imageUrl != null
                      ? 'تغيير الصورة'
                      : 'إضافة صورة',
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const Text(
              'JPG أو PNG أو WEBP، حتى 5MB',
              style: TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: Theme.of(
          context,
        ).inputDecorationTheme.copyWith(fillColor: AppColors.ground),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
