import 'package:flutter_riverpod/flutter_riverpod.dart';

enum CartAddResult {
  added,
  updated,
  differentShop,
  unavailable,
  outOfStock,
  maxReached,
  invalidProduct,
}

class CartItem {
  final String productId;
  final String shopId;

  final String nameEn;
  final String nameAr;
  final String imageUrl;

  final double unitPrice;
  final String currency;

  final int quantity;
  final int stockQuantity;
  final int maxPerOrder;

  const CartItem({
    required this.productId,
    required this.shopId,
    required this.nameEn,
    required this.nameAr,
    required this.imageUrl,
    required this.unitPrice,
    required this.currency,
    required this.quantity,
    required this.stockQuantity,
    required this.maxPerOrder,
  });

  double get lineTotal => unitPrice * quantity;

  int get maximumAllowedQuantity {
    final stockLimit = stockQuantity < 0 ? 0 : stockQuantity;
    final orderLimit = maxPerOrder <= 0 ? 1 : maxPerOrder;

    return stockLimit < orderLimit
        ? stockLimit
        : orderLimit;
  }

  CartItem copyWith({
    int? quantity,
    int? stockQuantity,
    int? maxPerOrder,
  }) {
    return CartItem(
      productId: productId,
      shopId: shopId,
      nameEn: nameEn,
      nameAr: nameAr,
      imageUrl: imageUrl,
      unitPrice: unitPrice,
      currency: currency,
      quantity: quantity ?? this.quantity,
      stockQuantity:
          stockQuantity ?? this.stockQuantity,
      maxPerOrder:
          maxPerOrder ?? this.maxPerOrder,
    );
  }

  Map<String, dynamic> toOrderJson() {
    return {
      'productId': productId,
      'quantity': quantity,
    };
  }

  static CartItem? fromMaps({
    required Map<String, dynamic> product,
    required Map<String, dynamic> shop,
    int quantity = 1,
  }) {
    final productId = _readString(
      product,
      ['id', 'product_id', 'productId'],
    );

    final shopId = _readString(
      shop,
      ['id', 'shop_id', 'shopId'],
    );

    if (productId.isEmpty || shopId.isEmpty) {
      return null;
    }

    final price = _readDouble(
      product,
      ['price', 'unit_price', 'unitPrice'],
    );

    final stockQuantity = _readInt(
      product,
      [
        'stockQuantity',
        'stock_quantity',
      ],
      fallback: 0,
    );

    final maxPerOrder = _readInt(
      product,
      [
        'maxPerOrder',
        'max_per_order',
      ],
      fallback: 10,
    );

    return CartItem(
      productId: productId,
      shopId: shopId,
      nameEn: _readString(
        product,
        ['nameEn', 'name_en', 'title'],
      ),
      nameAr: _readString(
        product,
        ['nameAr', 'name_ar', 'titleAr'],
      ),
      imageUrl: _readString(
        product,
        ['imageUrl', 'image_url'],
      ),
      unitPrice: price,
      currency: _readString(
        product,
        ['currency'],
        fallback: 'ILS',
      ),
      quantity: quantity,
      stockQuantity: stockQuantity,
      maxPerOrder: maxPerOrder,
    );
  }
}

class CartState {
  final String? shopId;

  final String shopNameEn;
  final String shopNameAr;
  final String shopCoverImageUrl;

  final List<CartItem> items;

  const CartState({
    this.shopId,
    this.shopNameEn = '',
    this.shopNameAr = '',
    this.shopCoverImageUrl = '',
    this.items = const [],
  });

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;

  int get totalQuantity {
    return items.fold(
      0,
      (sum, item) => sum + item.quantity,
    );
  }

  double get subtotal {
    return items.fold(
      0,
      (sum, item) => sum + item.lineTotal,
    );
  }

  String get currency {
    if (items.isEmpty) {
      return 'ILS';
    }

    return items.first.currency;
  }

  CartItem? itemByProductId(
    String productId,
  ) {
    for (final item in items) {
      if (item.productId == productId) {
        return item;
      }
    }

    return null;
  }

  int quantityForProduct(
    String productId,
  ) {
    return itemByProductId(productId)?.quantity ?? 0;
  }

  List<Map<String, dynamic>> toOrderItemsJson() {
    return items
        .map(
          (item) => item.toOrderJson(),
        )
        .toList();
  }
}

final cartProvider =
    StateNotifierProvider<CartNotifier, CartState>(
  (ref) => CartNotifier(),
);

class CartNotifier extends StateNotifier<CartState> {
  CartNotifier() : super(const CartState());

  CartAddResult addProduct({
    required Map<String, dynamic> product,
    required Map<String, dynamic> shop,
    int quantity = 1,
  }) {
    final safeQuantity = quantity <= 0 ? 1 : quantity;

    final item = CartItem.fromMaps(
      product: product,
      shop: shop,
      quantity: safeQuantity,
    );

    if (item == null) {
      return CartAddResult.invalidProduct;
    }

    final isAvailable = _readBool(
      product,
      ['isAvailable', 'is_available'],
      fallback: true,
    );

    if (!isAvailable) {
      return CartAddResult.unavailable;
    }

    if (item.stockQuantity <= 0) {
      return CartAddResult.outOfStock;
    }

    if (state.shopId != null &&
        state.shopId != item.shopId) {
      return CartAddResult.differentShop;
    }

    final maximumAllowed =
        item.maximumAllowedQuantity;

    if (maximumAllowed <= 0) {
      return CartAddResult.outOfStock;
    }

    final existing =
        state.itemByProductId(item.productId);

    if (existing != null) {
      final newQuantity =
          existing.quantity + safeQuantity;

      if (newQuantity > maximumAllowed) {
        return CartAddResult.maxReached;
      }

      final updatedItems = state.items
          .map(
            (cartItem) =>
                cartItem.productId == item.productId
                    ? cartItem.copyWith(
                        quantity: newQuantity,
                        stockQuantity:
                            item.stockQuantity,
                        maxPerOrder:
                            item.maxPerOrder,
                      )
                    : cartItem,
          )
          .toList();

      state = CartState(
        shopId: state.shopId,
        shopNameEn: state.shopNameEn,
        shopNameAr: state.shopNameAr,
        shopCoverImageUrl:
            state.shopCoverImageUrl,
        items: updatedItems,
      );

      return CartAddResult.updated;
    }

    if (safeQuantity > maximumAllowed) {
      return CartAddResult.maxReached;
    }

    state = CartState(
      shopId: item.shopId,
      shopNameEn: _readString(
        shop,
        ['nameEn', 'name_en', 'title'],
      ),
      shopNameAr: _readString(
        shop,
        ['nameAr', 'name_ar', 'titleAr'],
      ),
      shopCoverImageUrl: _readString(
        shop,
        [
          'coverImageUrl',
          'cover_image_url',
        ],
      ),
      items: [
        ...state.items,
        item,
      ],
    );

    return CartAddResult.added;
  }

  CartAddResult clearAndAddProduct({
    required Map<String, dynamic> product,
    required Map<String, dynamic> shop,
    int quantity = 1,
  }) {
    clear();

    return addProduct(
      product: product,
      shop: shop,
      quantity: quantity,
    );
  }

  bool incrementProduct(
    String productId,
  ) {
    final item =
        state.itemByProductId(productId);

    if (item == null) {
      return false;
    }

    final newQuantity = item.quantity + 1;

    if (newQuantity >
        item.maximumAllowedQuantity) {
      return false;
    }

    _setProductQuantity(
      productId,
      newQuantity,
    );

    return true;
  }

  void decrementProduct(
    String productId,
  ) {
    final item =
        state.itemByProductId(productId);

    if (item == null) {
      return;
    }

    if (item.quantity <= 1) {
      removeProduct(productId);
      return;
    }

    _setProductQuantity(
      productId,
      item.quantity - 1,
    );
  }

  bool setProductQuantity(
    String productId,
    int quantity,
  ) {
    final item =
        state.itemByProductId(productId);

    if (item == null) {
      return false;
    }

    if (quantity <= 0) {
      removeProduct(productId);
      return true;
    }

    if (quantity >
        item.maximumAllowedQuantity) {
      return false;
    }

    _setProductQuantity(
      productId,
      quantity,
    );

    return true;
  }

  void _setProductQuantity(
    String productId,
    int quantity,
  ) {
    final updatedItems = state.items
        .map(
          (item) =>
              item.productId == productId
                  ? item.copyWith(
                      quantity: quantity,
                    )
                  : item,
        )
        .toList();

    state = CartState(
      shopId: state.shopId,
      shopNameEn: state.shopNameEn,
      shopNameAr: state.shopNameAr,
      shopCoverImageUrl:
          state.shopCoverImageUrl,
      items: updatedItems,
    );
  }

  void removeProduct(
    String productId,
  ) {
    final updatedItems = state.items
        .where(
          (item) =>
              item.productId != productId,
        )
        .toList();

    if (updatedItems.isEmpty) {
      clear();
      return;
    }

    state = CartState(
      shopId: state.shopId,
      shopNameEn: state.shopNameEn,
      shopNameAr: state.shopNameAr,
      shopCoverImageUrl:
          state.shopCoverImageUrl,
      items: updatedItems,
    );
  }

  void clear() {
    state = const CartState();
  }
}

String _readString(
  Map<String, dynamic> map,
  List<String> keys, {
  String fallback = '',
}) {
  for (final key in keys) {
    final value = map[key];

    if (value == null) {
      continue;
    }

    final result = value.toString().trim();

    if (result.isNotEmpty) {
      return result;
    }
  }

  return fallback;
}

int _readInt(
  Map<String, dynamic> map,
  List<String> keys, {
  int fallback = 0,
}) {
  for (final key in keys) {
    final value = map[key];

    if (value == null) {
      continue;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    final parsed = int.tryParse(
      value.toString(),
    );

    if (parsed != null) {
      return parsed;
    }
  }

  return fallback;
}

double _readDouble(
  Map<String, dynamic> map,
  List<String> keys, {
  double fallback = 0,
}) {
  for (final key in keys) {
    final value = map[key];

    if (value == null) {
      continue;
    }

    if (value is num) {
      return value.toDouble();
    }

    final parsed = double.tryParse(
      value.toString(),
    );

    if (parsed != null) {
      return parsed;
    }
  }

  return fallback;
}

bool _readBool(
  Map<String, dynamic> map,
  List<String> keys, {
  bool fallback = false,
}) {
  for (final key in keys) {
    final value = map[key];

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
        value.toString().trim().toLowerCase();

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