import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/shopify_service.dart';

class CartItem {
  final String productId;
  final String variantId;
  final String title;
  final String? imageUrl;
  final double price;
  final String currency;
  int quantity;

  CartItem({
    required this.productId,
    required this.variantId,
    required this.title,
    this.imageUrl,
    required this.price,
    required this.currency,
    this.quantity = 1,
  });

  JsonMap toJson() => {
    'productId': productId,
    'variantId': variantId,
    'title': title,
    'imageUrl': imageUrl,
    'price': price,
    'currency': currency,
    'quantity': quantity,
  };

  factory CartItem.fromJson(JsonMap json) => CartItem(
    productId: json['productId']?.toString() ?? '',
    variantId: json['variantId']?.toString() ?? '',
    title: json['title']?.toString() ?? 'Product',
    imageUrl: json['imageUrl']?.toString(),
    price: (json['price'] as num?)?.toDouble() ?? 0.0,
    currency: json['currency']?.toString() ?? 'INR',
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
  );
}

class CartManager extends ChangeNotifier {
  CartManager._();
  static final CartManager instance = CartManager._();

  static const String _storageKey = 'throttlex_cart';
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);

  int get totalCount =>
      _items.fold(0, (sum, item) => sum + item.quantity);

  double get totalAmount =>
      _items.fold(0.0, (sum, item) => sum + (item.price * item.quantity));

  String get currency =>
      _items.isNotEmpty ? _items.first.currency : 'INR';

  Future<void> loadCart() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getString(_storageKey);
    if (savedData == null || savedData.isEmpty) return;

    final List decoded = jsonDecode(savedData) as List;
    _items
      ..clear()
      ..addAll(decoded.map((e) => CartItem.fromJson(e as JsonMap)));
    notifyListeners();
  }

  Future<void> _saveCart() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_items.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  void addProduct(JsonMap product) {
    final productId = product['id']?.toString() ?? '';
    final variants = product['variants']?['nodes'] as List?;
    final variantId = (variants != null && variants.isNotEmpty)
        ? variants.first['id']?.toString() ?? productId
        : productId;

    final existingIndex =
    _items.indexWhere((item) => item.variantId == variantId);

    if (existingIndex != -1) {
      _items[existingIndex].quantity += 1;
    } else {
      final priceStr = product['priceRange']?['minVariantPrice']?['amount']
          ?.toString() ??
          '0';
      _items.add(
        CartItem(
          productId: productId,
          variantId: variantId,
          title: product['title']?.toString() ?? 'Product',
          imageUrl: product['featuredImage']?['url']?.toString(),
          price: double.tryParse(priceStr) ?? 0.0,
          currency: product['priceRange']?['minVariantPrice']
          ?['currencyCode']
              ?.toString() ??
              'INR',
        ),
      );
    }
    _saveCart();
    notifyListeners();
  }

  void incrementQuantity(String variantId) {
    final index = _items.indexWhere((i) => i.variantId == variantId);
    if (index != -1) {
      _items[index].quantity += 1;
      _saveCart();
      notifyListeners();
    }
  }

  void decrementQuantity(String variantId) {
    final index = _items.indexWhere((i) => i.variantId == variantId);
    if (index != -1) {
      if (_items[index].quantity > 1) {
        _items[index].quantity -= 1;
      } else {
        _items.removeAt(index);
      }
      _saveCart();
      notifyListeners();
    }
  }

  void removeItem(String variantId) {
    _items.removeWhere((i) => i.variantId == variantId);
    _saveCart();
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _saveCart();
    notifyListeners();
  }
}