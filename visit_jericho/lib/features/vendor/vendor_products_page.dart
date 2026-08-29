import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'vendor_page_header.dart';
import '../../core/app_palette.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_snackbar.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/image_pick_helper.dart';
import '../../shared/local_image_preview.dart';
import '../auth/auth_locale.dart';

class VendorProductsPage extends ConsumerStatefulWidget {
  const VendorProductsPage({super.key});

  @override
  ConsumerState<VendorProductsPage> createState() =>
      _VendorProductsPageState();
}

class _VendorProductsPageState extends ConsumerState<VendorProductsPage> {
  final _vendor = VendorService();
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final token = await _token();
    if (token == null) return;
    final resp = await _vendor.listMyProducts(token);
    if (!mounted) return;
    final list = resp.statusCode == 200 && resp.data is Map
        ? ((resp.data as Map)['products'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    setState(() {
      _products = list;
      _loading = false;
    });
  }

  Future<void> _openEditor({Map<String, dynamic>? product}) async {
    final token = await _token();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ProductEditorSheet(
        product: product,
        isArabic: _isArabic,
        vendor: _vendor,
        token: token,
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _deleteProduct(String id) async {
    final token = await _token();
    if (token == null) return;
    await _vendor.deleteProduct(token, id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
          children: [
            Padding(
  padding: const EdgeInsets.fromLTRB(
    20,
    14,
    20,
    8,
  ),
  child: VendorPageHeader(
  title: '',
  isArabic: _isArabic,
),
),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _products.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 80),
                                Center(
                                  child: Text(
                                    _t('No products yet', 'لا توجد منتجات بعد'),
                                    style: TextStyle(color: palette.textMuted),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                              itemCount: _products.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                               final p = _products[index];

final available =
    p['isAvailable'] != false;

final stockQuantity =
    int.tryParse(
      (p['stockQuantity'] ?? 0).toString(),
    ) ??
    0;

final maxPerOrder =
    int.tryParse(
      (p['maxPerOrder'] ?? 10).toString(),
    ) ??
    10;

final isOutOfStock =
    stockQuantity <= 0;
                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration:
                                      AppSurface.card(context, radius: 18),
                                  child: Row(
                                    children: [
                                      if ((p['imageUrl'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: LocalImagePreview(
                                            networkUrl:
                                                p['imageUrl'].toString(),
                                            width: 56,
                                            height: 56,
                                          ),
                                        )
                                      else
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            color: palette.primary.withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                              Icons.inventory_2_outlined,
                                              color: palette.primary),
                                        ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              (_isArabic &&
                                                      (p['nameAr'] ?? '')
                                                          .toString()
                                                          .isNotEmpty)
                                                  ? p['nameAr'].toString()
                                                  : p['nameEn'].toString(),
                                              style: TextStyle(
                                                color: palette.textPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${p['price']} ${p['currency'] ?? 'ILS'}',
                                              style: TextStyle(
                                                color: palette.primary,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          const SizedBox(height: 3),

Text(
  !available
      ? _t(
          'Unavailable',
          'غير متوفر',
        )
      : isOutOfStock
          ? _t(
              'Out of stock',
              'نفد من المخزون',
            )
          : _t(
              'Stock: $stockQuantity',
              'المخزون: $stockQuantity',
            ),
  style: TextStyle(
    color: !available
        ? palette.textMuted
        : isOutOfStock
            ? Colors.orange
            : Colors.green,
    fontSize: 12,
    fontWeight: FontWeight.w600,
  ),
),

Text(
  _t(
    'Maximum per order: $maxPerOrder',
    'الحد الأقصى للطلب: $maxPerOrder',
  ),
  style: TextStyle(
    color: palette.textMuted,
    fontSize: 11,
  ),
),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _openEditor(product: p),
                                        icon: const Icon(Icons.edit_rounded),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _deleteProduct(p['id'].toString()),
                                        icon: const Icon(
                                            Icons.delete_outline_rounded),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: Text(_t('Add product', 'إضافة منتج')),
      ),
    );
  }
}

class _ProductEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? product;
  final bool isArabic;
  final VendorService vendor;
  final String? token;

  const _ProductEditorSheet({
    required this.product,
    required this.isArabic,
    required this.vendor,
    required this.token,
  });

  @override
  State<_ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<_ProductEditorSheet> {
  late final TextEditingController _nameEn;
  late final TextEditingController _nameAr;
  late final TextEditingController _descEn;
  late final TextEditingController _price;


  late final TextEditingController _stockQuantity;
late final TextEditingController _maxPerOrder;
  bool _available = true;
  String? _imageUrl;
  bool _saving = false;

  String _t(String en, String ar) => widget.isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameEn = TextEditingController(text: p?['nameEn']?.toString() ?? '');
    _nameAr = TextEditingController(text: p?['nameAr']?.toString() ?? '');
    _descEn = TextEditingController(text: p?['descriptionEn']?.toString() ?? '');
    _price = TextEditingController(text: p?['price']?.toString() ?? '');

    _stockQuantity = TextEditingController(
  text: (p?['stockQuantity'] ?? 0).toString(),
);

_maxPerOrder = TextEditingController(
  text: (p?['maxPerOrder'] ?? 10).toString(),
);
    _available = p?['isAvailable'] != false;
    _imageUrl = p?['imageUrl']?.toString();
  }

  @override
  void dispose() {
    _nameEn.dispose();
    _nameAr.dispose();
    _descEn.dispose();
    _price.dispose();


    _stockQuantity.dispose();
_maxPerOrder.dispose();
    super.dispose();
  }
void _showError(String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
}
  Future<void> _save() async {
  final token = widget.token;

  if (token == null) {
    _showError(
      _t(
        'Authentication token is missing.',
        'بيانات تسجيل الدخول غير موجودة.',
      ),
    );
    return;
  }

  final nameEn = _nameEn.text.trim();
  final nameAr = _nameAr.text.trim();

  if (nameEn.isEmpty && nameAr.isEmpty) {
    _showError(
      _t(
        'Enter the product name.',
        'أدخل اسم المنتج.',
      ),
    );
    return;
  }

  final price = double.tryParse(
    _price.text.trim(),
  );

  if (price == null || price < 0) {
    _showError(
      _t(
        'Enter a valid product price.',
        'أدخل سعرًا صحيحًا للمنتج.',
      ),
    );
    return;
  }

  final stockQuantity = int.tryParse(
    _stockQuantity.text.trim(),
  );

  if (stockQuantity == null ||
      stockQuantity < 0) {
    _showError(
      _t(
        'Stock quantity must be zero or more.',
        'كمية المخزون يجب أن تكون صفرًا أو أكثر.',
      ),
    );
    return;
  }

  final maxPerOrder = int.tryParse(
    _maxPerOrder.text.trim(),
  );

  if (maxPerOrder == null ||
      maxPerOrder <= 0) {
    _showError(
      _t(
        'Maximum per order must be at least 1.',
        'الحد الأقصى لكل طلب يجب أن يكون 1 على الأقل.',
      ),
    );
    return;
  }

  setState(() {
    _saving = true;
  });

  final payload = {
    'name_en': nameEn,
    'name_ar': nameAr,
    'description_en':
        _descEn.text.trim(),
    'price': price,
    'currency': 'ILS',
    'image_url': _imageUrl,
    'is_available': _available,
    'stock_quantity': stockQuantity,
    'max_per_order': maxPerOrder,
  };

  final resp = widget.product == null
      ? await widget.vendor.createProduct(
          token,
          payload,
        )
      : await widget.vendor.updateProduct(
          token,
          widget.product!['id'].toString(),
          payload,
        );

  if (!mounted) return;

  setState(() {
    _saving = false;
  });

  if (resp.statusCode == 200 ||
      resp.statusCode == 201) {
    Navigator.pop(context, true);
    return;
  }

  final errorMessage = resp.data is Map
      ? (resp.data as Map)['error']?.toString()
      : null;

  _showError(
    errorMessage ??
        _t(
          'Failed to save product.',
          'فشل حفظ المنتج.',
        ),
  );
}

  Future<void> _pickImage() async {
    final token = widget.token;
    if (token == null) return;
    final images = await ImagePickHelper.pickPickedImages(maxCount: 1);
    if (images.isEmpty) return;
    final resp = await widget.vendor.uploadImage(token, images.first);
    if (resp.statusCode == 201 && resp.data is Map) {
      setState(() => _imageUrl = (resp.data as Map)['url']?.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: AppSurface.card(context, radius: 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.product == null
                    ? _t('Add product', 'إضافة منتج')
                    : _t('Edit product', 'تعديل منتج'),
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameEn,
                style: appFieldTextStyle(palette),
                decoration: InputDecoration(
                    labelText: _t('Name (EN)', 'الاسم (إنجليزي)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameAr,
                style: appFieldTextStyle(palette),
                decoration:
                    InputDecoration(labelText: _t('Name (AR)', 'الاسم (عربي)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _price,
                style: appFieldTextStyle(palette),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: _t('Price (ILS)', 'السعر (شيكل)'),
                ),
              ),

const SizedBox(height: 10),

Row(
  children: [
    Expanded(
      child: TextField(
        controller: _stockQuantity,
        style: appFieldTextStyle(palette),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
        ],
        decoration: InputDecoration(
          labelText: _t(
            'Stock quantity',
            'كمية المخزون',
          ),
          prefixIcon: Icon(
            Icons.inventory_2_outlined,
            color: palette.primary,
          ),
          helperText: _t(
            'Enter 0 when out of stock.',
            'أدخل 0 عند نفاد المخزون.',
          ),
        ),
      ),
    ),

    const SizedBox(width: 10),

    Expanded(
      child: TextField(
        controller: _maxPerOrder,
        style: appFieldTextStyle(palette),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
        ],
        decoration: InputDecoration(
          labelText: _t(
            'Maximum per order',
            'الحد الأقصى للطلب',
          ),
          prefixIcon: Icon(
            Icons.production_quantity_limits_rounded,
            color: palette.primary,
          ),
          helperText: _t(
            'At least 1.',
            '1 على الأقل.',
          ),
        ),
      ),
    ),
  ],
),


              const SizedBox(height: 10),
              TextField(
                controller: _descEn,
                style: appFieldTextStyle(palette),
                maxLines: 2,
                decoration: InputDecoration(
                    labelText: _t('Description', 'الوصف')),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _available,
                onChanged: (v) => setState(() => _available = v),
                title: Text(_t('Available', 'متوفر')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_rounded),
                label: Text(_t('Product photo', 'صورة المنتج')),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: appPrimaryButtonStyle(palette),
                child: _saving
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.onPrimary,
                        ),
                      )
                    : Text(_t('Save', 'حفظ')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
