import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../../data/order_service.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/cart_provider.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/role_config.dart';
import '../auth/auth_locale.dart';
import 'package:url_launcher/url_launcher.dart';

class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage({
    super.key,
  });

  @override
  ConsumerState<CheckoutPage> createState() =>
      _CheckoutPageState();
}

class _CheckoutPageState
    extends ConsumerState<CheckoutPage> {
  final _authService = AuthService();
  final _orderService = OrderService();
  final _vendorService = VendorService();

  final _nameController =
      TextEditingController();

  final _phoneController =
      TextEditingController();

  final _addressController =
      TextEditingController();

  final _notesController =
      TextEditingController();

  bool _loading = true;
  bool _placingOrder = false;
bool _locatingAddress = false;

String _paymentChoice = 'cash';

String? _pendingOnlineOrderId;
String? _pendingOnlineOrderNumber;
  bool _supportsPickup = false;
  bool _supportsDelivery = false;

  double _deliveryFee = 0;
  double _minimumOrder = 0;

  String? _fulfillmentType;
  String _role = 'visitor';
  String? _loadError;

  bool get _isArabic =>
      ref.read(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(
    String english,
    String arabic,
  ) {
    return _isArabic
        ? arabic
        : english;
  }

  bool get _isDelivery =>
      _fulfillmentType == 'delivery';

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      _loadCheckout();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'access_token',
    );
  }

  Future<void> _loadCheckout() async {
    final cart = ref.read(
      cartProvider,
    );

    if (cart.isEmpty ||
        cart.shopId == null ||
        cart.shopId!.isEmpty) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError = _t(
          'Your cart is empty.',
          'سلة المشتريات فارغة.',
        );
      });

      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError = _t(
          'Please sign in before placing an order.',
          'يرجى تسجيل الدخول قبل تثبيت الطلب.',
        );
      });

      return;
    }

    try {
      final profileResponse =
          await _authService.getProfile(
        token,
      );

      if (profileResponse.statusCode == 200 &&
          profileResponse.data is Map) {
        final responseData =
            Map<String, dynamic>.from(
          profileResponse.data as Map,
        );

        final profileData =
            responseData['profile'];

        if (profileData is Map) {
          final profile =
              Map<String, dynamic>.from(
            profileData,
          );

          _nameController.text =
              (
                profile['full_name'] ??
                profile['fullName'] ??
                ''
              ).toString();

          _phoneController.text =
              (
                profile['phone'] ??
                ''
              ).toString();

          _role =
              (
                profile['role'] ??
                'visitor'
              ).toString();
        }
      }

      final shopResponse =
          await _vendorService.getPublicShop(
        cart.shopId!,
      );

      if (shopResponse.statusCode != 200 ||
          shopResponse.data is! Map) {
        throw Exception(
          _t(
            'Could not load shop ordering settings.',
            'تعذر تحميل إعدادات الطلب الخاصة بالمحل.',
          ),
        );
      }

      final responseData =
          Map<String, dynamic>.from(
        shopResponse.data as Map,
      );

      final shopData =
          responseData['shop'];

      if (shopData is! Map) {
        throw Exception(
          _t(
            'Shop information is unavailable.',
            'بيانات المحل غير متوفرة.',
          ),
        );
      }

      final shop =
          Map<String, dynamic>.from(
        shopData,
      );

      final acceptsOnlineOrders =
          _readBool(
        shop,
        [
          'acceptsOnlineOrders',
          'accepts_online_orders',
        ],
      );

      final supportsPickup =
          _readBool(
        shop,
        [
          'supportsPickup',
          'supports_pickup',
        ],
        fallback: true,
      );

      final supportsDelivery =
          _readBool(
        shop,
        [
          'supportsDelivery',
          'supports_delivery',
        ],
      );

      final deliveryFee =
          _readDouble(
        shop,
        [
          'deliveryFee',
          'delivery_fee',
        ],
      );

      final minimumOrder =
          _readDouble(
        shop,
        [
          'minimumOrder',
          'minimum_order',
        ],
      );

      if (!acceptsOnlineOrders) {
        throw Exception(
          _t(
            'Online ordering is currently disabled for this shop.',
            'الطلب أونلاين متوقف حاليًا لهذا المحل.',
          ),
        );
      }

      if (!supportsPickup &&
          !supportsDelivery) {
        throw Exception(
          _t(
            'Pickup and delivery are currently unavailable.',
            'الاستلام والتوصيل غير متوفرين حاليًا.',
          ),
        );
      }

      if (!mounted) return;

      setState(() {
        _supportsPickup =
            supportsPickup;

        _supportsDelivery =
            supportsDelivery;

        _deliveryFee =
            deliveryFee;

        _minimumOrder =
            minimumOrder;

        _fulfillmentType =
            supportsPickup
                ? 'pickup'
                : 'delivery';

        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError = error
            .toString()
            .replaceFirst(
              'Exception: ',
              '',
            );
      });
    }
  }


Future<void> _useCurrentLocation() async {
  if (_locatingAddress) {
    return;
  }

  setState(() {
    _locatingAddress = true;
  });

  try {
    final serviceEnabled =
        await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      _showMessage(
        _t(
          'Location services are disabled. Enable location services and try again.',
          'خدمة الموقع مغلقة. فعّل الموقع ثم حاول مرة أخرى.',
        ),
        error: true,
      );
      return;
    }

    var permission =
        await Geolocator.checkPermission();

    if (permission ==
        LocationPermission.denied) {
      permission =
          await Geolocator.requestPermission();
    }

    if (permission ==
        LocationPermission.denied) {
      _showMessage(
        _t(
          'Location permission was denied.',
          'تم رفض إذن الوصول إلى الموقع.',
        ),
        error: true,
      );
      return;
    }

    if (permission ==
        LocationPermission.deniedForever) {
      _showMessage(
        _t(
          'Location permission is permanently denied. Enable it from device settings.',
          'إذن الموقع مرفوض بشكل دائم. فعّله من إعدادات الجهاز.',
        ),
        error: true,
      );
      return;
    }

   final position =
    await Geolocator.getCurrentPosition(
  desiredAccuracy:
      LocationAccuracy.high,
);

    final latitude =
        position.latitude.toStringAsFixed(6);

    final longitude =
        position.longitude.toStringAsFixed(6);

    final mapUrl =
        'https://maps.google.com/?q=$latitude,$longitude';

    if (!mounted) {
      return;
    }

    setState(() {
      _addressController.text = _t(
        'Current location: $latitude, $longitude\n$mapUrl',
        'الموقع الحالي: $latitude، $longitude\n$mapUrl',
      );
    });

    _showMessage(
      _t(
        'Current location added.',
        'تمت إضافة موقعك الحالي.',
      ),
    );
  } catch (error) {
    if (!mounted) {
      return;
    }

    _showMessage(
      _t(
        'Could not get your current location.',
        'تعذر تحديد موقعك الحالي.',
      ),
      error: true,
    );
  } finally {
    if (mounted) {
      setState(() {
        _locatingAddress = false;
      });
    }
  }
}



Future<void> _startOnlinePayment({
  required String token,
  required CartState cart,
  required String customerName,
  required String customerPhone,
  required String deliveryAddress,
  required String customerNotes,
}) async {
  setState(() {
    _placingOrder = true;
  });

  try {
    final response =
        await _orderService.createPayTabsPayment(
      token,
      shopId: cart.shopId!,
      items: cart.toOrderItemsJson(),
      fulfillmentType: _fulfillmentType!,
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryAddress: _isDelivery
          ? deliveryAddress
          : null,
      customerNotes: customerNotes.isEmpty
          ? null
          : customerNotes,
    );

    if (!mounted) return;

    setState(() {
      _placingOrder = false;
    });

    if (response.statusCode != 201 ||
        response.data is! Map) {
      final errorMessage =
          response.data is Map
              ? (response.data as Map)['error']
                  ?.toString()
              : null;

      _showMessage(
        errorMessage ??
            _t(
              'Could not start online payment.',
              'تعذر بدء عملية الدفع الإلكتروني.',
            ),
        error: true,
      );

      return;
    }

    final responseData =
        Map<String, dynamic>.from(
      response.data as Map,
    );

    final rawOrder =
        responseData['order'];

    final order = rawOrder is Map
        ? Map<String, dynamic>.from(
            rawOrder,
          )
        : <String, dynamic>{};

    final orderId =
        order['id']?.toString() ?? '';

    final orderNumber =
        order['orderNumber']?.toString();

    final redirectUrl =
        responseData['redirectUrl']
            ?.toString() ??
        '';

    final paymentStatus =
        responseData['paymentStatus']
            ?.toString()
            .toLowerCase() ??
        'pending';

    if (paymentStatus == 'paid') {
      await _completePaidOnlineOrder(
        orderNumber,
      );
      return;
    }

    if (orderId.isEmpty ||
        redirectUrl.isEmpty) {
      _showMessage(
        _t(
          'The payment page URL was not returned.',
          'لم يتم إرجاع رابط صفحة الدفع.',
        ),
        error: true,
      );
      return;
    }

    final paymentUri =
        Uri.tryParse(
      redirectUrl,
    );

    if (paymentUri == null) {
      _showMessage(
        _t(
          'The payment page URL is invalid.',
          'رابط صفحة الدفع غير صالح.',
        ),
        error: true,
      );
      return;
    }

    setState(() {
      _pendingOnlineOrderId =
          orderId;

      _pendingOnlineOrderNumber =
          orderNumber;
    });

    final opened =
        await launchUrl(
      paymentUri,
      mode:
          LaunchMode.externalApplication,
    );

    if (!opened) {
      /*
       * لم تفتح صفحة PayTabs، لذلك نلغي
       * الطلب غير المدفوع ونرجع المخزون.
       */
      await _orderService.cancelMyOrder(
        token,
        orderId,
        reason:
            'Payment page could not be opened',
      );

      if (!mounted) return;

      setState(() {
        _pendingOnlineOrderId =
            null;

        _pendingOnlineOrderNumber =
            null;
      });

      _showMessage(
        _t(
          'Could not open the payment page.',
          'تعذر فتح صفحة الدفع.',
        ),
        error: true,
      );

      return;
    }

    if (!mounted) return;

    _showMessage(
      _t(
        'Complete the payment in the browser, then return and press Verify payment.',
        'أكمل الدفع في المتصفح، ثم ارجع واضغط على التحقق من الدفع.',
      ),
    );
  } catch (error) {
    if (!mounted) return;

    setState(() {
      _placingOrder = false;
    });

    _showMessage(
      _t(
        'A network error occurred while starting payment.',
        'حدث خطأ في الشبكة أثناء بدء عملية الدفع.',
      ),
      error: true,
    );
  }
}


Future<void> _verifyPendingPayment() async {
  final orderId =
      _pendingOnlineOrderId;

  if (orderId == null ||
      orderId.isEmpty) {
    return;
  }

  final token =
      await _token();

  if (token == null ||
      token.isEmpty) {
    _showMessage(
      _t(
        'Please sign in again.',
        'يرجى تسجيل الدخول مرة أخرى.',
      ),
      error: true,
    );
    return;
  }

  setState(() {
    _placingOrder = true;
  });

  try {
    final response =
        await _orderService
            .getPayTabsPaymentStatus(
      token,
      orderId,
    );

    if (!mounted) return;

    setState(() {
      _placingOrder = false;
    });

    if (response.statusCode != 200 ||
        response.data is! Map) {
      final errorMessage =
          response.data is Map
              ? (response.data as Map)['error']
                  ?.toString()
              : null;

      _showMessage(
        errorMessage ??
            _t(
              'Could not verify the payment.',
              'تعذر التحقق من عملية الدفع.',
            ),
        error: true,
      );

      return;
    }

    final responseData =
        Map<String, dynamic>.from(
      response.data as Map,
    );

    final rawOrder =
        responseData['order'];

    final order = rawOrder is Map
        ? Map<String, dynamic>.from(
            rawOrder,
          )
        : <String, dynamic>{};

    final paymentStatus =
        (
          responseData['paymentStatus'] ??
          order['paymentStatus'] ??
          'pending'
        )
            .toString()
            .toLowerCase();

    if (paymentStatus == 'paid') {
      final orderNumber =
          order['orderNumber']
              ?.toString() ??
          _pendingOnlineOrderNumber;

      await _completePaidOnlineOrder(
        orderNumber,
      );

      return;
    }

    if (paymentStatus == 'failed') {
      setState(() {
        _pendingOnlineOrderId =
            null;

        _pendingOnlineOrderNumber =
            null;
      });

      _showMessage(
        _t(
          'Payment failed. The order was cancelled.',
          'فشلت عملية الدفع وتم إلغاء الطلب.',
        ),
        error: true,
      );

      return;
    }

    _showMessage(
      _t(
        'Payment is still pending. Complete the payment page and try again.',
        'عملية الدفع ما زالت معلقة. أكمل صفحة الدفع ثم حاول مرة أخرى.',
      ),
    );
  } catch (error) {
    if (!mounted) return;

    setState(() {
      _placingOrder = false;
    });

    _showMessage(
      _t(
        'A network error occurred while verifying payment.',
        'حدث خطأ في الشبكة أثناء التحقق من الدفع.',
      ),
      error: true,
    );
  }
}



Future<void> _completePaidOnlineOrder(
  String? orderNumber,
) async {
  if (!mounted) return;

  setState(() {
    _pendingOnlineOrderId =
        null;

    _pendingOnlineOrderNumber =
        null;
  });

  await _showSuccessDialog(
    orderNumber,
  );

  if (!mounted) return;

  ref
      .read(
        cartProvider.notifier,
      )
      .clear();

  context.go(
    homeRouteForRole(
      _role,
    ),
  );
}

  Future<void> _placeOrder() async {
    final cart = ref.read(
      cartProvider,
    );

    if (cart.isEmpty ||
        cart.shopId == null) {
      _showMessage(
        _t(
          'Your cart is empty.',
          'سلة المشتريات فارغة.',
        ),
        error: true,
      );
      return;
    }

    final customerName =
        _nameController.text.trim();

    final customerPhone =
        _phoneController.text.trim();

    final deliveryAddress =
        _addressController.text.trim();

    final customerNotes =
        _notesController.text.trim();

    if (customerName.isEmpty) {
      _showMessage(
        _t(
          'Enter your name.',
          'أدخل اسمك.',
        ),
        error: true,
      );
      return;
    }

    if (customerPhone.isEmpty) {
      _showMessage(
        _t(
          'Enter your phone number.',
          'أدخل رقم هاتفك.',
        ),
        error: true,
      );
      return;
    }

    if (_fulfillmentType == null) {
      _showMessage(
        _t(
          'Choose pickup or delivery.',
          'اختر الاستلام أو التوصيل.',
        ),
        error: true,
      );
      return;
    }

    if (_isDelivery &&
        deliveryAddress.isEmpty) {
      _showMessage(
        _t(
          'Enter the delivery address.',
          'أدخل عنوان التوصيل.',
        ),
        error: true,
      );
      return;
    }

    if (_minimumOrder > 0 &&
        cart.subtotal <
            _minimumOrder) {
      _showMessage(
        _t(
          'The minimum order is ${_formatPrice(_minimumOrder)} ${cart.currency}.',
          'الحد الأدنى للطلب هو ${_formatPrice(_minimumOrder)} ${cart.currency}.',
        ),
        error: true,
      );
      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      _showMessage(
        _t(
          'Please sign in again.',
          'يرجى تسجيل الدخول مرة أخرى.',
        ),
        error: true,
      );
      return;
    }


if (_paymentChoice == 'online') {
  await _startOnlinePayment(
    token: token,
    cart: cart,
    customerName:
        customerName,
    customerPhone:
        customerPhone,
    deliveryAddress:
        deliveryAddress,
    customerNotes:
        customerNotes,
  );

  return;
}


    final paymentMethod =
        _isDelivery
            ? 'cash_on_delivery'
            : 'cash_on_pickup';

    setState(() {
      _placingOrder = true;
    });

    try {
      final response =
          await _orderService.createOrder(
        token,
        shopId: cart.shopId!,
        items:
            cart.toOrderItemsJson(),
        fulfillmentType:
            _fulfillmentType!,
        paymentMethod:
            paymentMethod,
        customerName:
            customerName,
        customerPhone:
            customerPhone,
        deliveryAddress:
            _isDelivery
                ? deliveryAddress
                : null,
        customerNotes:
            customerNotes.isEmpty
                ? null
                : customerNotes,
      );

      if (!mounted) return;

      setState(() {
        _placingOrder = false;
      });

      if (response.statusCode == 201 &&
          response.data is Map) {
        final responseData =
            Map<String, dynamic>.from(
          response.data as Map,
        );

        final rawOrder =
            responseData['order'];

        final order = rawOrder is Map
            ? Map<String, dynamic>.from(
                rawOrder,
              )
            : <String, dynamic>{};

        final orderNumber =
            order['orderNumber']
                ?.toString();

        await _showSuccessDialog(
          orderNumber,
        );

        if (!mounted) return;

        ref
            .read(
              cartProvider.notifier,
            )
            .clear();

        context.go(
          homeRouteForRole(
            _role,
          ),
        );

        return;
      }

      final errorMessage =
          response.data is Map
              ? (
                  response.data as Map
                )['error']
                    ?.toString()
              : null;

      _showMessage(
        errorMessage ??
            _t(
              'The order could not be created.',
              'تعذر إنشاء الطلب.',
            ),
        error: true,
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _placingOrder = false;
      });

      _showMessage(
        _t(
          'A network error occurred while placing the order.',
          'حدث خطأ في الشبكة أثناء تثبيت الطلب.',
        ),
        error: true,
      );
    }
  }

  Future<void> _showSuccessDialog(
    String? orderNumber,
  ) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (
        dialogContext,
      ) {
        final palette =
            dialogContext.palette;

        return AlertDialog(
          icon: Icon(
            Icons.check_circle_rounded,
            color: Colors.green,
            size: 52,
          ),
          title: Text(
            _t(
              'Order placed successfully',
              'تم إرسال الطلب بنجاح',
            ),
            textAlign:
                TextAlign.center,
          ),
          content: Text(
            orderNumber != null &&
                    orderNumber.isNotEmpty
                ? _t(
                    'Your order number is #$orderNumber. The shop will review your order.',
                    'رقم طلبك هو #$orderNumber. سيقوم المحل بمراجعة الطلب.',
                  )
                : _t(
                    'The shop will review your order shortly.',
                    'سيقوم المحل بمراجعة طلبك قريبًا.',
                  ),
            textAlign:
                TextAlign.center,
            style: TextStyle(
              color:
                  palette.textSecondary,
              height: 1.5,
            ),
          ),
          actions: [
            SizedBox(
              width:
                  double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(
                    dialogContext,
                  ).pop();
                },
                child: Text(
                  _t(
                    'Continue',
                    'متابعة',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(
    String message, {
    bool error = false,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
          ),
          backgroundColor:
              error
                  ? Colors.red
                  : null,
        ),
      );
  }

  String _formatPrice(
    double value,
  ) {
    if (value ==
        value.roundToDouble()) {
      return value
          .toInt()
          .toString();
    }

    return value
        .toStringAsFixed(2);
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    ref.watch(
      authLanguageProvider,
    );

    final palette =
        context.palette;

    final cart =
        ref.watch(
      cartProvider,
    );

    final appliedDeliveryFee =
        _isDelivery
            ? _deliveryFee
            : 0.0;

    final total =
        cart.subtotal +
        appliedDeliveryFee;

    final minimumReached =
        _minimumOrder <= 0 ||
        cart.subtotal >=
            _minimumOrder;

    return Scaffold(
      backgroundColor:
          palette.background,
      appBar: AppBar(
        backgroundColor:
            palette.background,
        foregroundColor:
            palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor:
            Colors.transparent,
        leading: IconButton(
          onPressed: () {
            safeBack(
              context,
              fallbackRoute:
                  '/cart',
            );
          },
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
          tooltip: _t(
            'Back',
            'رجوع',
          ),
        ),
        title: Text(
          _t(
            'Checkout',
            'إتمام الطلب',
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child:
                  CircularProgressIndicator(),
            )
          : _loadError != null
              ? _errorView(
                  context,
                  _loadError!,
                )
              : cart.isEmpty
                  ? _errorView(
                      context,
                      _t(
                        'Your cart is empty.',
                        'سلة المشتريات فارغة.',
                      ),
                    )
                  : SafeArea(
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView(
                              padding:
                                  const EdgeInsets
                                      .fromLTRB(
                                18,
                                8,
                                18,
                                22,
                              ),
                              children: [
                                _sectionCard(
                                  context,
                                  title: _t(
                                    'Contact information',
                                    'معلومات التواصل',
                                  ),
                                  icon:
                                      Icons.person_outline_rounded,
                                  children: [
                                    TextField(
                                      controller:
                                          _nameController,
                                      textInputAction:
                                          TextInputAction.next,
                                      decoration:
                                          InputDecoration(
                                        labelText:
                                            _t(
                                          'Full name',
                                          'الاسم الكامل',
                                        ),
                                        prefixIcon:
                                            const Icon(
                                          Icons.person_outline_rounded,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 12,
                                    ),
                                    TextField(
                                      controller:
                                          _phoneController,
                                      keyboardType:
                                          TextInputType.phone,
                                      textInputAction:
                                          TextInputAction.next,
                                      decoration:
                                          InputDecoration(
                                        labelText:
                                            _t(
                                          'Phone number',
                                          'رقم الهاتف',
                                        ),
                                        prefixIcon:
                                            const Icon(
                                          Icons.phone_outlined,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(
                                  height: 14,
                                ),

                                _sectionCard(
                                  context,
                                  title: _t(
                                    'Receiving method',
                                    'طريقة استلام الطلب',
                                  ),
                                  icon:
                                      Icons.local_shipping_outlined,
                                  children: [
                                    if (_supportsPickup)
                                      RadioListTile<
                                          String>(
                                        contentPadding:
                                            EdgeInsets.zero,
                                        value:
                                            'pickup',
                                        groupValue:
                                            _fulfillmentType,
                                        onChanged:
                                            (value) {
                                          setState(
                                            () {
                                              _fulfillmentType =
                                                  value;
                                            },
                                          );
                                        },
                                        title: Text(
                                          _t(
                                            'Pickup from shop',
                                            'استلام من المحل',
                                          ),
                                        ),
                                        subtitle: Text(
                                          _t(
                                         'Collect your order directly from the shop.',
    'استلم طلبك مباشرة من المحل.',
                                          ),
                                        ),
                                        secondary:
                                            const Icon(
                                          Icons.storefront_rounded,
                                        ),
                                      ),

                                    if (_supportsDelivery)
                                      RadioListTile<
                                          String>(
                                        contentPadding:
                                            EdgeInsets.zero,
                                        value:
                                            'delivery',
                                        groupValue:
                                            _fulfillmentType,
                                        onChanged:
                                            (value) {
                                          setState(
                                            () {
                                              _fulfillmentType =
                                                  value;
                                            },
                                          );
                                        },
                                        title: Text(
                                          _t(
                                            'Delivery',
                                            'توصيل',
                                          ),
                                        ),
                                        subtitle: Text(
                                          _deliveryFee >
                                                  0
                                              ? _t(
                                                  'Delivery fee: ${_formatPrice(_deliveryFee)} ILS',
                                                  'رسوم التوصيل: ${_formatPrice(_deliveryFee)} شيكل',
                                                )
                                              : _t(
                                                  'Free delivery',
                                                  'توصيل مجاني',
                                                ),
                                        ),
                                        secondary:
                                            const Icon(
                                          Icons.delivery_dining_rounded,
                                        ),
                                      ),

                                    if (_isDelivery) ...[
                                      const SizedBox(
                                        height: 8,
                                      ),
                                      TextField(
  controller:
      _addressController,
  maxLines: 3,
  keyboardType:
      TextInputType.streetAddress,
  textInputAction:
      TextInputAction.next,
  decoration:
      InputDecoration(
    labelText:
        _t(
      'Delivery address',
      'عنوان التوصيل',
    ),
    hintText:
        _t(
      'Area, street and nearest landmark',
      'المنطقة والشارع وأقرب معلم',
    ),
    helperText:
        _t(
      'Write the address or use your current location.',
      'اكتب العنوان أو استخدم موقعك الحالي.',
    ),
    prefixIcon:
        const Icon(
      Icons.location_on_outlined,
    ),
  ),
),

const SizedBox(
  height: 10,
),

Align(
  alignment:
      AlignmentDirectional.centerStart,
  child: OutlinedButton.icon(
    onPressed:
        _locatingAddress
            ? null
            : _useCurrentLocation,
    icon:
        _locatingAddress
            ? const SizedBox(
                width: 18,
                height: 18,
                child:
                    CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
            : const Icon(
                Icons.my_location_rounded,
              ),
    label: Text(
      _locatingAddress
          ? _t(
              'Getting location...',
              'جارٍ تحديد الموقع...',
            )
          : _t(
              'Use current location',
              'استخدام موقعي الحالي',
            ),
    ),
  ),
),
                                    ],
                                  ],
                                ),

                                const SizedBox(
                                  height: 14,
                                ),

                                _sectionCard(
                                  context,
                                  title: _t(
                                    'Payment',
                                    'الدفع',
                                  ),
                                  icon:
                                      Icons.payments_outlined,
                                 children: [
  RadioListTile<String>(
    contentPadding:
        EdgeInsets.zero,
    value: 'cash',
    groupValue:
        _paymentChoice,
    onChanged:
        _pendingOnlineOrderId != null
            ? null
            : (value) {
                if (value == null) {
                  return;
                }

                setState(() {
                  _paymentChoice =
                      value;
                });
              },
    title: Text(
      _isDelivery
          ? _t(
              'Cash on delivery',
              'الدفع نقدًا عند التوصيل',
            )
          : _t(
              'Cash on pickup',
              'الدفع نقدًا عند الاستلام',
            ),
    ),
    subtitle: Text(
      _t(
        'Pay in cash when receiving the order.',
        'ادفع نقدًا عند استلام الطلب.',
      ),
    ),
    secondary:
        const Icon(
      Icons.money_rounded,
    ),
  ),

  RadioListTile<String>(
    contentPadding:
        EdgeInsets.zero,
    value: 'online',
    groupValue:
        _paymentChoice,
    onChanged:
        _pendingOnlineOrderId != null
            ? null
            : (value) {
                if (value == null) {
                  return;
                }

                setState(() {
                  _paymentChoice =
                      value;
                });
              },
    title: Text(
      _t(
        'Pay online by card',
        'الدفع الإلكتروني بالبطاقة',
      ),
    ),
    subtitle: Text(
      _t(
        'Secure payment through PayTabs.',
        'دفع آمن من خلال PayTabs.',
      ),
    ),
    secondary:
        const Icon(
      Icons.credit_card_rounded,
    ),
  ),

  if (_pendingOnlineOrderId != null)
    Container(
      margin:
          const EdgeInsets.only(
        top: 8,
      ),
      padding:
          const EdgeInsets.all(
        12,
      ),
      decoration:
          BoxDecoration(
        color:
            Colors.orange.withValues(
          alpha: 0.10,
        ),
        borderRadius:
            BorderRadius.circular(
          14,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons
                .hourglass_top_rounded,
            color:
                Colors.orange,
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Text(
              _t(
                'An online payment is pending. Complete it in the browser, then verify the payment.',
                'هناك عملية دفع معلقة. أكملها في المتصفح ثم تحقق من الدفع.',
              ),
            ),
          ),
        ],
      ),
    ),
],
                                ),

                                const SizedBox(
                                  height: 14,
                                ),

                                _sectionCard(
                                  context,
                                  title: _t(
                                    'Order notes',
                                    'ملاحظات الطلب',
                                  ),
                                  icon:
                                      Icons.notes_rounded,
                                  children: [
                                    TextField(
                                      controller:
                                          _notesController,
                                      maxLines: 3,
                                      decoration:
                                          InputDecoration(
                                        labelText:
                                            _t(
                                          'Notes (optional)',
                                          'ملاحظات (اختياري)',
                                        ),
                                        hintText:
                                            _t(
                                          'Add any details for the shop.',
                                          'أضف أي تفاصيل تريد إرسالها للمحل.',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(
                                  height: 14,
                                ),

                                _orderSummary(
                                  context,
                                  cart,
                                  appliedDeliveryFee,
                                  total,
                                ),

                                if (!minimumReached) ...[
                                  const SizedBox(
                                    height: 12,
                                  ),
                                  Container(
                                    padding:
                                        const EdgeInsets
                                            .all(
                                      14,
                                    ),
                                    decoration:
                                        BoxDecoration(
                                      color:
                                          Colors.orange
                                              .withValues(
                                        alpha:
                                            0.10,
                                      ),
                                      borderRadius:
                                          BorderRadius
                                              .circular(
                                        16,
                                      ),
                                      border:
                                          Border.all(
                                        color:
                                            Colors.orange
                                                .withValues(
                                          alpha:
                                              0.35,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons
                                              .info_outline_rounded,
                                          color:
                                              Colors.orange,
                                        ),
                                        const SizedBox(
                                          width:
                                              10,
                                        ),
                                        Expanded(
                                          child:
                                              Text(
                                            _t(
                                              'Add more products. The minimum order is ${_formatPrice(_minimumOrder)} ${cart.currency}.',
                                              'أضف منتجات أخرى. الحد الأدنى للطلب هو ${_formatPrice(_minimumOrder)} ${cart.currency}.',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          _bottomBar(
                            context,
                            cart,
                            total,
                            minimumReached,
                          ),
                        ],
                      ),
                    ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    final palette =
        context.palette;

    return Container(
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
                icon,
                color:
                    palette.primary,
              ),
              const SizedBox(
                width: 9,
              ),
              Text(
                title,
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontSize:
                      17,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 14,
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _orderSummary(
    BuildContext context,
    CartState cart,
    double appliedDeliveryFee,
    double total,
  ) {
    final palette =
        context.palette;

    return _sectionCard(
      context,
      title: _t(
        'Order summary',
        'ملخص الطلب',
      ),
      icon:
          Icons.receipt_long_outlined,
      children: [
        ...cart.items.map(
          (item) {
            final name =
                _isArabic &&
                        item.nameAr.isNotEmpty
                    ? item.nameAr
                    : item.nameEn;

            return Padding(
              padding:
                  const EdgeInsets.only(
                bottom: 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$name × ${item.quantity}',
                      style: TextStyle(
                        color:
                            palette.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${_formatPrice(item.lineTotal)} ${item.currency}',
                    style: TextStyle(
                      color:
                          palette.textPrimary,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        ),

        Divider(
          color:
              palette.borderLight,
        ),

        _priceRow(
          context,
          _t(
            'Subtotal',
            'المجموع الفرعي',
          ),
          '${_formatPrice(cart.subtotal)} ${cart.currency}',
        ),

        const SizedBox(
          height: 8,
        ),

        _priceRow(
          context,
          _t(
            'Delivery fee',
            'رسوم التوصيل',
          ),
          appliedDeliveryFee == 0
              ? _t(
                  'Free',
                  'مجاني',
                )
              : '${_formatPrice(appliedDeliveryFee)} ${cart.currency}',
        ),

        const SizedBox(
          height: 12,
        ),

        Divider(
          color:
              palette.borderLight,
        ),

        _priceRow(
          context,
          _t(
            'Total',
            'المجموع النهائي',
          ),
          '${_formatPrice(total)} ${cart.currency}',
          bold: true,
        ),
      ],
    );
  }

  Widget _priceRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    final palette =
        context.palette;

    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color:
                bold
                    ? palette.textPrimary
                    : palette.textSecondary,
            fontSize:
                bold ? 16 : 14,
            fontWeight:
                bold
                    ? FontWeight.w800
                    : FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color:
                bold
                    ? palette.primary
                    : palette.textPrimary,
            fontSize:
                bold ? 19 : 14,
            fontWeight:
                bold
                    ? FontWeight.w900
                    : FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _bottomBar(
    BuildContext context,
    CartState cart,
    double total,
    bool minimumReached,
  ) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.fromLTRB(
        18,
        13,
        18,
        17,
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
                palette.borderLight,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
                palette.shadowColor,
            blurRadius:
                18,
            offset:
                const Offset(
              0,
              -5,
            ),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width:
              double.infinity,
          child:
              FilledButton.icon(
          onPressed:
    _placingOrder ||
            !minimumReached
        ? null
        : _pendingOnlineOrderId != null
            ? _verifyPendingPayment
            : _placeOrder,
            style:
                FilledButton.styleFrom(
              backgroundColor:
                  palette.primary,
              foregroundColor:
                  palette.onPrimary,
              padding:
                  const EdgeInsets
                      .symmetric(
                vertical:
                    16,
              ),
              shape:
                  RoundedRectangleBorder(
                borderRadius:
                    BorderRadius
                        .circular(
                  16,
                ),
              ),
            ),
          icon: _placingOrder
    ? SizedBox(
        width: 20,
        height: 20,
        child:
            CircularProgressIndicator(
          strokeWidth: 2,
          color:
              palette.onPrimary,
        ),
      )
    : Icon(
        _pendingOnlineOrderId != null
            ? Icons
                .verified_user_outlined
            : _paymentChoice == 'online'
                ? Icons
                    .credit_card_rounded
                : Icons
                    .check_circle_outline_rounded,
      ),
            label: Text(
  _placingOrder
      ? _t(
          'Please wait...',
          'يرجى الانتظار...',
        )
      : _pendingOnlineOrderId != null
          ? _t(
              'Verify payment',
              'التحقق من الدفع',
            )
          : _paymentChoice == 'online'
              ? _t(
                  'Pay now · ${_formatPrice(total)} ${cart.currency}',
                  'ادفع الآن · ${_formatPrice(total)} ${cart.currency}',
                )
              : _t(
                  'Place order · ${_formatPrice(total)} ${cart.currency}',
                  'تثبيت الطلب · ${_formatPrice(total)} ${cart.currency}',
                ),
  style:
      const TextStyle(
    fontWeight:
        FontWeight.w800,
  ),
),
          ),
        ),
      ),
    );
  }

  Widget _errorView(
    BuildContext context,
    String message,
  ) {
    final palette =
        context.palette;

    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(
          28,
        ),
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              Icons
                  .error_outline_rounded,
              color:
                  Colors.orange,
              size:
                  52,
            ),
            const SizedBox(
              height: 14,
            ),
            Text(
              message,
              textAlign:
                  TextAlign.center,
              style:
                  TextStyle(
                color:
                    palette.textSecondary,
                fontSize:
                    15,
                height:
                    1.5,
              ),
            ),
            const SizedBox(
              height: 18,
            ),
            FilledButton(
              onPressed: () {
                safeBack(
                  context,
                  fallbackRoute:
                      '/cart',
                );
              },
              child: Text(
                _t(
                  'Back to cart',
                  'العودة إلى السلة',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static bool _readBool(
    Map<String, dynamic> data,
    List<String> keys, {
    bool fallback = false,
  }) {
    for (final key in keys) {
      final value =
          data[key];

      if (value == null) {
        continue;
      }

      if (value is bool) {
        return value;
      }

      if (value is num) {
        return value != 0;
      }

      final normalized =
          value
              .toString()
              .trim()
              .toLowerCase();

      if (normalized == 'true' ||
          normalized == '1') {
        return true;
      }

      if (normalized == 'false' ||
          normalized == '0') {
        return false;
      }
    }

    return fallback;
  }

  static double _readDouble(
    Map<String, dynamic> data,
    List<String> keys, {
    double fallback = 0,
  }) {
    for (final key in keys) {
      final value =
          data[key];

      if (value == null) {
        continue;
      }

      if (value is num) {
        return value.toDouble();
      }

      final parsed =
          double.tryParse(
        value.toString(),
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return fallback;
  }
}