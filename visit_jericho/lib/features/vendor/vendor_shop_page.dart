import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'vendor_page_header.dart';
import '../../core/app_palette.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_snackbar.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/image_pick_helper.dart';
import '../../shared/local_image_preview.dart';
import '../../shared/vendor_constants.dart';
import '../../shared/vendor_shop_marker.dart';
import '../auth/auth_locale.dart';

class VendorShopPage extends ConsumerStatefulWidget {
  const VendorShopPage({super.key});

  @override
  ConsumerState<VendorShopPage> createState() =>
      _VendorShopPageState();
}

class _VendorShopPageState
    extends ConsumerState<VendorShopPage> {
  final _vendor = VendorService();

  final _nameController = TextEditingController();
  final _nameArController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _descriptionArController = TextEditingController();
  final _hoursController = TextEditingController();

  final _phoneController = TextEditingController();
final _websiteController = TextEditingController();

final _deliveryFeeController =
    TextEditingController(text: '0');

final _minimumOrderController =
    TextEditingController(text: '0');

  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  final _mapController = MapController();

  Map<String, dynamic>? _shop;

  String _shopType = 'other';

  LatLng? _pin;

  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  bool _editing = false;
bool _acceptsOnlineOrders = false;
bool _supportsPickup = true;
bool _supportsDelivery = false;
  String? _coverUrl;

  bool get _isArabic =>
      ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String _t(String en, String ar) =>
      _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameArController.dispose();

    _descriptionController.dispose();
    _descriptionArController.dispose();

    _hoursController.dispose();

    _phoneController.dispose();
    _websiteController.dispose();
_deliveryFeeController.dispose();
_minimumOrderController.dispose();
    _latController.dispose();
    _lngController.dispose();

    super.dispose();
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString('access_token');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });

    final token = await _token();

    if (token == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _editing = true;
        });
      }
      return;
    }

    final resp = await _vendor.getMyShop(token);

    if (!mounted) return;

    var hasShop = false;

    if (resp.statusCode == 200 &&
        resp.data is Map) {
      final shop = (resp.data as Map)['shop'];

      if (shop is Map) {
        hasShop = true;

        _applyShop(
          Map<String, dynamic>.from(shop),
        );
      }
    }

    setState(() {
      _loading = false;

      /*
       * إذا كان المحل موجودًا نعرض التفاصيل.
       * إذا لم يكن موجودًا نفتح نموذج الإنشاء.
       */
      _editing = !hasShop;
    });
  }

  void _applyShop(
    Map<String, dynamic> shop,
  ) {
    setState(() {
      _shop = shop;

      _nameController.text =
          shop['nameEn']?.toString() ?? '';

      _nameArController.text =
          shop['nameAr']?.toString() ?? '';

      _descriptionController.text =
          shop['descriptionEn']?.toString() ?? '';

      _descriptionArController.text =
          shop['descriptionAr']?.toString() ?? '';

      _hoursController.text =
          shop['openingHours']?.toString() ?? '';

      _phoneController.text =
          shop['phone']?.toString() ?? '';

      _websiteController.text =
          shop['websiteUrl']?.toString() ?? '';


          _acceptsOnlineOrders =
    shop['acceptsOnlineOrders'] == true;

_supportsPickup =
    shop['supportsPickup'] != false;

_supportsDelivery =
    shop['supportsDelivery'] == true;

_deliveryFeeController.text =
    (shop['deliveryFee'] ?? 0).toString();

_minimumOrderController.text =
    (shop['minimumOrder'] ?? 0).toString();

      _shopType =
          _resolveShopType(shop);

      _coverUrl =
          shop['coverImageUrl']?.toString();

      final lat = shop['latitude'];
      final lng = shop['longitude'];

      if (lat != null && lng != null) {
        _pin = LatLng(
          (lat as num).toDouble(),
          (lng as num).toDouble(),
        );

        _latController.text =
            _pin!.latitude.toStringAsFixed(6);

        _lngController.text =
            _pin!.longitude.toStringAsFixed(6);
      }
    });
  }

  String _resolveShopType(
    Map<String, dynamic> shop,
  ) {
    final pending =
        shop['pendingChanges'];

    if (pending is Map) {
      final pendingType =
          (
            pending['shop_type'] ??
            pending['shopType']
          )?.toString();

      if (
        pendingType != null &&
        kVendorShopTypes.contains(
          pendingType,
        )
      ) {
        return pendingType;
      }
    }

    final current =
        shop['shopType']?.toString() ??
        'other';

    return kVendorShopTypes.contains(
      current,
    )
        ? current
        : 'other';
  }

  bool get _hasPendingReview =>
      _shop?['hasPendingReview'] == true;

  void _setPin(LatLng point) {
    setState(() {
      _pin = point;

      _latController.text =
          point.latitude.toStringAsFixed(6);

      _lngController.text =
          point.longitude.toStringAsFixed(6);
    });
  }

  Future<void> _useGps() async {
    var permission =
        await Geolocator.checkPermission();

    if (
      permission ==
      LocationPermission.denied
    ) {
      permission =
          await Geolocator.requestPermission();
    }

    if (
      permission ==
          LocationPermission.denied ||
      permission ==
          LocationPermission.deniedForever
    ) {
      if (mounted) {
        _snack(
          _t(
            'Location permission is required',
            'إذن الموقع مطلوب',
          ),
          error: true,
        );
      }
      return;
    }

    final pos =
        await Geolocator.getCurrentPosition();

    final point = LatLng(
      pos.latitude,
      pos.longitude,
    );

    _setPin(point);

    _mapController.move(
      point,
      16,
    );
  }

  Future<void> _pickCover() async {
    final token = await _token();

    if (token == null) return;

    final images =
        await ImagePickHelper.pickPickedImages(
      maxCount: 1,
    );

    if (images.isEmpty) return;

    setState(() {
      _uploading = true;
    });

    final resp =
        await _vendor.uploadImage(
      token,
      images.first,
    );

    if (!mounted) return;

    setState(() {
      _uploading = false;
    });

    if (
      resp.statusCode == 201 &&
      resp.data is Map
    ) {
      setState(() {
        _coverUrl =
            (resp.data as Map)['url']
                ?.toString();
      });
    } else {
      _snack(
        _t(
          'Image upload failed',
          'فشل رفع الصورة',
        ),
        error: true,
      );
    }
  }

  Future<void> _save() async {
    final token = await _token();

    if (token == null) return;

    final wasNewShop = _shop == null;
final previousStatus =
    _shop?['status']?.toString();
    final isNewShop = _shop == null;

    if (
      _nameController.text
          .trim()
          .isEmpty
    ) {
      _snack(
        _t(
          'Shop name is required',
          'اسم المحل مطلوب',
        ),
        error: true,
      );
      return;
    }
if (_acceptsOnlineOrders &&
    !_supportsPickup &&
    !_supportsDelivery) {
  _snack(
    _t(
      'Enable pickup or delivery.',
      'فعّل الاستلام أو التوصيل.',
    ),
    error: true,
  );
  return;
}

final deliveryFee = _supportsDelivery
    ? double.tryParse(
        _deliveryFeeController.text.trim(),
      )
    : 0.0;

final minimumOrder = double.tryParse(
  _minimumOrderController.text.trim(),
);

if (deliveryFee == null ||
    deliveryFee < 0) {
  _snack(
    _t(
      'Delivery fee must be zero or more.',
      'رسوم التوصيل يجب أن تكون صفرًا أو أكثر.',
    ),
    error: true,
  );
  return;
}

if (minimumOrder == null ||
    minimumOrder < 0) {
  _snack(
    _t(
      'Minimum order must be zero or more.',
      'الحد الأدنى للطلب يجب أن يكون صفرًا أو أكثر.',
    ),
    error: true,
  );
  return;
}
    setState(() {
      _saving = true;
    });

    final resp =
        await _vendor.updateMyShop(
      token,
      {
        'name_en':
            _nameController.text.trim(),

        'name_ar':
            _nameArController.text.trim(),

        'shop_type':
            _shopType,

        'description_en':
            _descriptionController.text.trim(),

        'description_ar':
            _descriptionArController.text.trim(),

        'opening_hours':
            _hoursController.text.trim(),

        'phone':
            _phoneController.text.trim(),

        'website_url':
            _websiteController.text.trim(),

        'cover_image_url':
            _coverUrl,

        'latitude':
            _pin?.latitude,

        'longitude':
            _pin?.longitude,

'accepts_online_orders':
    _acceptsOnlineOrders,

'supports_pickup':
    _supportsPickup,

'supports_delivery':
    _supportsDelivery,

'delivery_fee':
    deliveryFee,

'minimum_order':
    minimumOrder,

      },
    );

    if (!mounted) return;

    if (
      resp.statusCode == 200 &&
      resp.data is Map
    ) {
      final rawShop =
    (resp.data as Map)['shop'];

final savedShop = rawShop is Map
    ? Map<String, dynamic>.from(rawShop)
    : null;

final savedStatus =
    savedShop?['status']?.toString();

final savedHasPendingReview =
    savedShop?['hasPendingReview'] == true;

if (savedShop != null) {
  _applyShop(savedShop);
}

setState(() {
  _saving = false;
  _editing = false;
});

String message;

if (wasNewShop) {
  message = _t(
    'Shop saved — waiting for admin approval.',
    'تم حفظ المحل — بانتظار موافقة الإدارة.',
  );
} else if (
  previousStatus == 'rejected' &&
  savedStatus == 'pending'
) {
  message = _t(
    'Shop resubmitted — waiting for admin approval.',
    'تمت إعادة إرسال المحل — بانتظار موافقة الإدارة.',
  );
} else if (savedHasPendingReview) {
  message = _t(
    'Shop saved — some changes await admin approval.',
    'تم حفظ المحل — بعض التغييرات بانتظار موافقة الإدارة.',
  );
} else if (savedStatus == 'pending') {
  message = _t(
    'Shop saved — still waiting for admin approval.',
    'تم حفظ المحل — وما زال بانتظار موافقة الإدارة.',
  );
} else {
  message = _t(
    'Shop changes saved successfully.',
    'تم حفظ تعديلات المحل بنجاح.',
  );
}

_snack(message);

return;
    }

    setState(() {
      _saving = false;
    });

    final msg =
        (
          resp.data is Map
              ? resp.data['error']
              : null
        )?.toString();

    _snack(
      msg ??
          _t(
            'Save failed',
            'فشل الحفظ',
          ),
      error: true,
    );
  }

  void _snack(
    String message, {
    bool error = false,
  }) {
    showAppSnackBar(
      context,
      message,
      error: error,
    );
  }

  void _applyManualCoords() {
    final lat = double.tryParse(
      _latController.text.trim(),
    );

    final lng = double.tryParse(
      _lngController.text.trim(),
    );

    if (lat == null || lng == null) {
      _snack(
        _t(
          'Invalid coordinates',
          'إحداثيات غير صالحة',
        ),
        error: true,
      );
      return;
    }

    final point = LatLng(
      lat,
      lng,
    );

    _setPin(point);

    _mapController.move(
      point,
      16,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette =
        context.palette;

    final fieldStyle =
        appFieldTextStyle(palette);

    final center =
        _pin ??
        LatLng(
          31.868,
          35.45,
        );

    return Scaffold(
      backgroundColor:
          palette.background,
      body: SafeArea(
        child: _loading
            ? Center(
                child:
                    CircularProgressIndicator(
                  color:
                      palette.primary,
                ),
              )
            : _editing
                ? Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding:
                          const EdgeInsets.fromLTRB(
                        20,
                        14,
                        20,
                        12,
                      ),
                      children: [
                       VendorPageHeader(
  title: _t(
    'My Shop',
    'محلي',
  ),
  isArabic: _isArabic,
),

                        const SizedBox(
                          height: 16,
                        ),

                        _buildMapSection(
                          context,
                          palette,
                          center,
                        ),

                        const SizedBox(
                          height: 8,
                        ),

                        _buildTypePreview(
                          context,
                          palette,
                        ),

                        const SizedBox(
                          height: 10,
                        ),

                        OutlinedButton.icon(
                          onPressed:
                              _useGps,
                          icon: Icon(
                            Icons
                                .my_location_rounded,
                            size: 18,
                            color:
                                palette.primary,
                          ),
                          label: Text(
                            _t(
                              'Use my location',
                              'موقعي الحالي',
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        _buildCoordinateFields(
                          context,
                          palette,
                          fieldStyle,
                        ),

                        const SizedBox(
                          height: 16,
                        ),

                        TextField(
                          controller:
                              _nameController,
                          style:
                              fieldStyle,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Shop name (EN)',
                              'اسم المحل (إنجليزي)',
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _nameArController,
                          style:
                              fieldStyle,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Shop name (AR)',
                              'اسم المحل (عربي)',
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        DropdownButtonFormField<
                            String>(
                          value:
                              _shopType,
                          dropdownColor:
                              palette.surface,
                          style:
                              fieldStyle,
                          iconEnabledColor:
                              palette
                                  .textSecondary,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Shop type',
                              'نوع النشاط',
                            ),
                          ),
                          items:
                              kVendorShopTypes
                                  .map(
                            (type) =>
                                DropdownMenuItem<
                                    String>(
                              value:
                                  type,
                              child:
                                  Row(
                                children: [
                                  Icon(
                                    vendorShopTypeIcon(
                                      type,
                                    ),
                                    size:
                                        18,
                                    color:
                                        vendorShopTypeColor(
                                      type,
                                    ),
                                  ),
                                  const SizedBox(
                                    width:
                                        10,
                                  ),
                                  Text(
                                    vendorShopTypeLabel(
                                      type,
                                      _isArabic,
                                    ),
                                    style:
                                        fieldStyle,
                                  ),
                                ],
                              ),
                            ),
                          )
                                  .toList(),
                          onChanged:
                              (value) {
                            if (value !=
                                null) {
                              setState(
                                () {
                                  _shopType =
                                      value;
                                },
                              );
                            }
                          },
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _descriptionController,
                          style:
                              fieldStyle,
                          maxLines: 3,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Description (EN)',
                              'الوصف (إنجليزي)',
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _descriptionArController,
                          style:
                              fieldStyle,
                          maxLines: 3,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Description (AR)',
                              'الوصف (عربي)',
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _hoursController,
                          style:
                              fieldStyle,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Opening hours (optional)',
                              'ساعات العمل (اختياري)',
                            ),
                            hintText:
                                '9:00 AM - 6:00 PM',
                            prefixIcon:
                                Icon(
                              Icons
                                  .schedule_rounded,
                              color:
                                  palette.primary,
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _phoneController,
                          style:
                              fieldStyle,
                          keyboardType:
                              TextInputType
                                  .phone,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Shop phone (optional)',
                              'هاتف المحل (اختياري)',
                            ),
                            hintText:
                                '+970 2 232 1590',
                            prefixIcon:
                                Icon(
                              Icons
                                  .phone_rounded,
                              color:
                                  palette.primary,
                            ),
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        TextField(
                          controller:
                              _websiteController,
                          style:
                              fieldStyle,
                          keyboardType:
                              TextInputType
                                  .url,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Website (optional)',
                              'الموقع الإلكتروني (اختياري)',
                            ),
                            hintText:
                                'https://jericho-cablecar.com',
                            prefixIcon:
                                Icon(
                              Icons
                                  .language_rounded,
                              color:
                                  palette.primary,
                            ),
                          ),
                        ),



                        const SizedBox(
  height: 16,
),

_buildOnlineOrderingSection(
  context,
  palette,
  fieldStyle,
),

const SizedBox(
  height: 16,
),


                        if (
                          _coverUrl !=
                              null &&
                          _coverUrl!
                              .isNotEmpty
                        )
                          ClipRRect(
                            borderRadius:
                                BorderRadius
                                    .circular(
                              16,
                            ),
                            child:
                                LocalImagePreview(
                              networkUrl:
                                  _coverUrl,
                              height:
                                  160,
                              width:
                                  double
                                      .infinity,
                            ),
                          ),

                        const SizedBox(
                          height: 10,
                        ),

                        OutlinedButton.icon(
                          onPressed:
                              _uploading
                              ? null
                              : _pickCover,
                          icon:
                              _uploading
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth:
                                        2,
                                    color:
                                        palette
                                            .primary,
                                  ),
                                )
                              : Icon(
                                  Icons
                                      .image_rounded,
                                  color:
                                      palette
                                          .primary,
                                ),
                          label: Text(
                            _t(
                              'Upload cover photo',
                              'رفع صورة الغلاف',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildSaveBar(
                    context,
                    palette,
                  ),
                ],
              )
                : _buildShopDetailsView(
                    context,
                    palette,
                  ),
      ),
    );
  }


  Widget _buildShopDetailsView(
    BuildContext context,
    AppPalette palette,
  ) {
    final nameEn =
        _nameController.text.trim();

    final nameAr =
        _nameArController.text.trim();

    final name =
        _isArabic && nameAr.isNotEmpty
            ? nameAr
            : nameEn;

    final descriptionEn =
        _descriptionController.text.trim();

    final descriptionAr =
        _descriptionArController.text.trim();

    final description =
        _isArabic &&
                descriptionAr.isNotEmpty
            ? descriptionAr
            : descriptionEn;

    final openingHours =
        _hoursController.text.trim();

    final phone =
        _phoneController.text.trim();

    final website =
        _websiteController.text.trim();

    final deliveryFee =
        _deliveryFeeController.text.trim();

    final minimumOrder =
        _minimumOrderController.text.trim();

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),
              padding:
                  const EdgeInsets.fromLTRB(
                20,
                14,
                20,
                24,
              ),
              children: [
                VendorPageHeader(
  title: _t(
    'My Shop',
    'محلي',
  ),
  isArabic: _isArabic,
),

                const SizedBox(
                  height: 16,
                ),

                if (_hasPendingReview)
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.all(
                      14,
                    ),
                    margin:
                        const EdgeInsets.only(
                      bottom: 14,
                    ),
                    decoration:
                        AppSurface.accentCard(
                      context,
                      Colors.amber,
                      radius: 16,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          color: Colors.amber,
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Expanded(
                          child: Text(
                            _t(
                              'Some changes are awaiting admin approval.',
                              'بعض التغييرات بانتظار موافقة الإدارة.',
                            ),
                            style: TextStyle(
                              color: palette
                                  .textSecondary,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_coverUrl != null &&
                    _coverUrl!.isNotEmpty)
                  ClipRRect(
                    borderRadius:
                        BorderRadius.circular(
                      20,
                    ),
                    child: LocalImagePreview(
                      networkUrl:
                          _coverUrl,
                      height: 220,
                      width: double.infinity,
                    ),
                  ),

                if (_coverUrl != null &&
                    _coverUrl!.isNotEmpty)
                  const SizedBox(
                    height: 16,
                  ),

                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.all(
                    18,
                  ),
                  decoration:
                      AppSurface.card(
                    context,
                    radius: 20,
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          VendorShopMapMarker(
                            shopType:
                                _shopType,
                            size: 42,
                          ),
                          const SizedBox(
                            width: 12,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Text(
                                  name.isEmpty
                                      ? _t(
                                          'Unnamed shop',
                                          'محل بدون اسم',
                                        )
                                      : name,
                                  style: TextStyle(
                                    color: palette
                                        .textPrimary,
                                    fontSize: 22,
                                    fontWeight:
                                        FontWeight
                                            .w800,
                                  ),
                                ),
                                const SizedBox(
                                  height: 3,
                                ),
                                Text(
                                  vendorShopTypeLabel(
                                    _shopType,
                                    _isArabic,
                                  ),
                                  style: TextStyle(
                                    color: palette
                                        .textSecondary,
                                    fontWeight:
                                        FontWeight
                                            .w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      if (description
                          .isNotEmpty) ...[
                        const SizedBox(
                          height: 16,
                        ),
                        Text(
                          description,
                          style: TextStyle(
                            color: palette
                                .textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                Container(
                  padding:
                      const EdgeInsets.all(
                    16,
                  ),
                  decoration:
                      AppSurface.card(
                    context,
                    radius: 20,
                  ),
                  child: Column(
                    children: [
                      _shopDetailRow(
                        palette,
                        icon: Icons
                            .schedule_rounded,
                        label: _t(
                          'Opening hours',
                          'ساعات العمل',
                        ),
                        value:
                            openingHours.isEmpty
                                ? _t(
                                    'Not provided',
                                    'غير مضافة',
                                  )
                                : openingHours,
                      ),

                      const Divider(
                        height: 24,
                      ),

                      _shopDetailRow(
                        palette,
                        icon:
                            Icons.phone_rounded,
                        label: _t(
                          'Phone',
                          'الهاتف',
                        ),
                        value:
                            phone.isEmpty
                                ? _t(
                                    'Not provided',
                                    'غير مضاف',
                                  )
                                : phone,
                      ),

                      const Divider(
                        height: 24,
                      ),

                      _shopDetailRow(
                        palette,
                        icon:
                            Icons.language_rounded,
                        label: _t(
                          'Website',
                          'الموقع الإلكتروني',
                        ),
                        value:
                            website.isEmpty
                                ? _t(
                                    'Not provided',
                                    'غير مضاف',
                                  )
                                : website,
                      ),

                      const Divider(
                        height: 24,
                      ),

                      _shopDetailRow(
                        palette,
                        icon: Icons
                            .location_on_rounded,
                        label: _t(
                          'Location',
                          'الموقع',
                        ),
                        value:
                            _pin == null
                                ? _t(
                                    'Not selected',
                                    'غير محدد',
                                  )
                                : '${_pin!.latitude.toStringAsFixed(6)}, '
                                    '${_pin!.longitude.toStringAsFixed(6)}',
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                Container(
                  padding:
                      const EdgeInsets.all(
                    16,
                  ),
                  decoration:
                      AppSurface.card(
                    context,
                    radius: 20,
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons
                                .shopping_bag_rounded,
                            color:
                                palette.primary,
                          ),
                          const SizedBox(
                            width: 10,
                          ),
                          Expanded(
                            child: Text(
                              _t(
                                'Online ordering',
                                'الطلب أونلاين',
                              ),
                              style: TextStyle(
                                color: palette
                                    .textPrimary,
                                fontSize: 17,
                                fontWeight:
                                    FontWeight
                                        .w800,
                              ),
                            ),
                          ),
                          Container(
                            padding:
                                const EdgeInsets
                                    .symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration:
                                BoxDecoration(
                              color:
                                  (_acceptsOnlineOrders
                                          ? Colors.green
                                          : Colors.grey)
                                      .withValues(
                                alpha: 0.14,
                              ),
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                20,
                              ),
                            ),
                            child: Text(
                              _acceptsOnlineOrders
                                  ? _t(
                                      'Enabled',
                                      'مفعّل',
                                    )
                                  : _t(
                                      'Disabled',
                                      'متوقف',
                                    ),
                              style: TextStyle(
                                color:
                                    _acceptsOnlineOrders
                                        ? Colors.green
                                        : Colors.grey,
                                fontSize: 12,
                                fontWeight:
                                    FontWeight
                                        .w800,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (_acceptsOnlineOrders) ...[
                        const SizedBox(
                          height: 14,
                        ),

                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_supportsPickup)
                              _shopFeatureChip(
                                palette,
                                icon: Icons
                                    .storefront_rounded,
                                label: _t(
                                  'Pickup',
                                  'استلام',
                                ),
                              ),

                            if (_supportsDelivery)
                              _shopFeatureChip(
                                palette,
                                icon: Icons
                                    .delivery_dining_rounded,
                                label: _t(
                                  'Delivery',
                                  'توصيل',
                                ),
                              ),
                          ],
                        ),

                        if (_supportsDelivery) ...[
                          const SizedBox(
                            height: 14,
                          ),
                          _shopDetailRow(
                            palette,
                            icon: Icons
                                .delivery_dining_rounded,
                            label: _t(
                              'Delivery fee',
                              'رسوم التوصيل',
                            ),
                            value:
                                '${deliveryFee.isEmpty ? '0' : deliveryFee} ILS',
                          ),
                        ],

                        const Divider(
                          height: 24,
                        ),

                        _shopDetailRow(
                          palette,
                          icon:
                              Icons.payments_rounded,
                          label: _t(
                            'Minimum order',
                            'الحد الأدنى للطلب',
                          ),
                          value:
                              '${minimumOrder.isEmpty ? '0' : minimumOrder} ILS',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12,
          ),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(
              top: BorderSide(
                color: palette.border,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadowColor,
                blurRadius: 12,
                offset:
                    const Offset(
                  0,
                  -4,
                ),
              ),
            ],
          ),
          child: FilledButton.icon(
            onPressed: () {
              setState(() {
                _editing = true;
              });
            },
            style:
                appPrimaryButtonStyle(
              palette,
            ),
            icon: const Icon(
              Icons.edit_rounded,
            ),
            label: Text(
              _t(
                'Edit shop',
                'تعديل المحل',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _shopDetailRow(
    AppPalette palette, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: palette.primary,
          size: 21,
        ),
        const SizedBox(
          width: 11,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color:
                      palette.textMuted,
                  fontSize: 12,
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                value,
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _shopFeatureChip(
    AppPalette palette, {
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: palette.primary.withValues(
          alpha: 0.12,
        ),
        borderRadius:
            BorderRadius.circular(
          20,
        ),
      ),
      child: Row(
        mainAxisSize:
            MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: palette.primary,
            size: 17,
          ),
          const SizedBox(
            width: 6,
          ),
          Text(
            label,
            style: TextStyle(
              color: palette.primary,
              fontWeight:
                  FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapSection(
    BuildContext context,
    AppPalette palette,
    LatLng center,
  ) {
    return Container(
      height: 220,
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      clipBehavior:
          Clip.antiAlias,
      child: FlutterMap(
        mapController:
            _mapController,
        options: MapOptions(
          center: center,
          zoom: 15,
          onTap: (
            _,
            point,
          ) =>
              _setPin(point),
        ),
        children: [
          TileLayer(
            urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName:
                'com.visitjericho.app',
          ),
          if (_pin != null)
            MarkerLayer(
              markers: [
                Marker(
                  point:
                      _pin!,
                  width: 44,
                  height: 44,
                  builder:
                      (context) =>
                          VendorShopMapMarker(
                    shopType:
                        _shopType,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTypePreview(
    BuildContext context,
    AppPalette palette,
  ) {
    return Row(
      children: [
        VendorShopMapMarker(
          shopType:
              _shopType,
          size: 32,
        ),
        const SizedBox(
          width: 10,
        ),
        Expanded(
          child: Text(
            vendorShopTypeLabel(
              _shopType,
              _isArabic,
            ),
            style: TextStyle(
              color:
                  palette
                      .textSecondary,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ),
        if (_hasPendingReview)
          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            decoration:
                BoxDecoration(
              color:
                  Colors.amber
                      .withValues(
                alpha: 0.18,
              ),
              borderRadius:
                  BorderRadius
                      .circular(
                999,
              ),
              border:
                  Border.all(
                color:
                    Colors.amber
                        .withValues(
                  alpha: 0.35,
                ),
              ),
            ),
            child: Text(
              _t(
                'Awaiting approval',
                'بانتظار الموافقة',
              ),
              style:
                  const TextStyle(
                color:
                    Colors.amber,
                fontSize: 11,
                fontWeight:
                    FontWeight
                        .w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCoordinateFields(
    BuildContext context,
    AppPalette palette,
    TextStyle fieldStyle,
  ) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller:
                _latController,
            style:
                fieldStyle,
            keyboardType:
                const TextInputType
                    .numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration:
                InputDecoration(
              labelText: _t(
                'Latitude',
                'خط العرض',
              ),
            ),
          ),
        ),
        const SizedBox(
          width: 10,
        ),
        Expanded(
          child: TextField(
            controller:
                _lngController,
            style:
                fieldStyle,
            keyboardType:
                const TextInputType
                    .numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration:
                InputDecoration(
              labelText: _t(
                'Longitude',
                'خط الطول',
              ),
            ),
          ),
        ),
        const SizedBox(
          width: 8,
        ),
        IconButton(
          onPressed:
              _applyManualCoords,
          icon: Icon(
            Icons
                .check_rounded,
            color:
                palette.primary,
          ),
          tooltip: _t(
            'Apply coordinates',
            'تطبيق الإحداثيات',
          ),
        ),
      ],
    );
  }
Widget _buildOnlineOrderingSection(
  BuildContext context,
  AppPalette palette,
  TextStyle fieldStyle,
) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: AppSurface.card(
      context,
      radius: 20,
    ),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: palette.primary.withValues(
                  alpha: 0.12,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_bag_rounded,
                color: palette.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    _t(
                      'Online ordering',
                      'الطلب أونلاين',
                    ),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _t(
                      'Allow visitors to order products from your shop.',
                      'اسمح للزوار بطلب المنتجات من محلك.',
                    ),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _acceptsOnlineOrders,
          onChanged: (value) {
            setState(() {
              _acceptsOnlineOrders = value;
            });
          },
          title: Text(
            _t(
              'Accept online orders',
              'استقبال الطلبات أونلاين',
            ),
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            _acceptsOnlineOrders
                ? _t(
                    'Customers can add available products to their cart.',
                    'يمكن للزبائن إضافة المنتجات المتوفرة إلى السلة.',
                  )
                : _t(
                    'Ordering is currently disabled.',
                    'الطلب متوقف حاليًا.',
                  ),
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 12,
            ),
          ),
        ),

        if (_acceptsOnlineOrders) ...[
          Divider(
            color: palette.borderLight,
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _supportsPickup,
            onChanged: (value) {
              setState(() {
                _supportsPickup = value;
              });
            },
            secondary: Icon(
              Icons.storefront_rounded,
              color: palette.primary,
            ),
            title: Text(
              _t(
                'Pickup from shop',
                'استلام من المحل',
              ),
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _supportsDelivery,
            onChanged: (value) {
              setState(() {
                _supportsDelivery = value;
              });
            },
            secondary: Icon(
              Icons.delivery_dining_rounded,
              color: palette.primary,
            ),
            title: Text(
              _t(
                'Delivery',
                'توصيل',
              ),
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          if (_supportsDelivery) ...[
            const SizedBox(height: 8),

            TextField(
              controller:
                  _deliveryFeeController,
              style: fieldStyle,
              keyboardType:
                  const TextInputType
                      .numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _t(
                  'Delivery fee (ILS)',
                  'رسوم التوصيل (شيكل)',
                ),
                prefixIcon: Icon(
                  Icons.delivery_dining_rounded,
                  color: palette.primary,
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          TextField(
            controller:
                _minimumOrderController,
            style: fieldStyle,
            keyboardType:
                const TextInputType
                    .numberWithOptions(
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: _t(
                'Minimum order (ILS)',
                'الحد الأدنى للطلب (شيكل)',
              ),
              helperText: _t(
                'Enter 0 if there is no minimum.',
                'أدخل 0 إذا لم يوجد حد أدنى.',
              ),
              prefixIcon: Icon(
                Icons.payments_outlined,
                color: palette.primary,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
  Widget _buildSaveBar(
    BuildContext context,
    AppPalette palette,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        12,
      ),
      decoration:
          BoxDecoration(
        color:
            palette.surface,
        border:
            Border(
          top:
              BorderSide(
            color:
                palette.border,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
                palette
                    .shadowColor,
            blurRadius: 12,
            offset:
                const Offset(
              0,
              -4,
            ),
          ),
        ],
      ),
      child: FilledButton(
        onPressed:
            _saving
            ? null
            : _save,
        style:
            appPrimaryButtonStyle(
          palette,
        ),
        child:
            _saving
            ? SizedBox(
                width: 22,
                height: 22,
                child:
                    CircularProgressIndicator(
                  strokeWidth:
                      2.5,
                  color:
                      palette
                          .onPrimary,
                ),
              )
            : Text(
                _shop == null
                    ? _t(
                        'Save shop',
                        'حفظ المحل',
                      )
                    : _t(
                        'Save changes',
                        'حفظ التعديلات',
                      ),
              ),
      ),
    );
  }
}