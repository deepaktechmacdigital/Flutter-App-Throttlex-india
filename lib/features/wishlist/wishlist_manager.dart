import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/shopify_service.dart';

class WishlistManager extends ChangeNotifier {
  WishlistManager._();
  static final WishlistManager instance = WishlistManager._();

  static const String _storageKey = 'throttlex_wishlist';
  final JsonList _items = [];

  JsonList get items => List.unmodifiable(_items);

  int get totalCount => _items.length;

  Future<void> loadWishlist() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getString(_storageKey);
    if (savedData == null || savedData.isEmpty) return;

    final List decoded = jsonDecode(savedData) as List;
    _items
      ..clear()
      ..addAll(decoded.map((e) => JsonMap.from(e as Map)));
    notifyListeners();
  }

  Future<void> _saveWishlist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_items));
  }

  bool isWishlisted(String productId) {
    return _items.any((item) => item['id']?.toString() == productId);
  }

  void toggleWishlist(JsonMap product) {
    final productId = product['id']?.toString() ?? '';
    if (productId.isEmpty) return;

    final index =
    _items.indexWhere((item) => item['id']?.toString() == productId);

    if (index != -1) {
      _items.removeAt(index);
    } else {
      _items.add(product);
    }
    _saveWishlist();
    notifyListeners();
  }

  void removeItem(String productId) {
    _items.removeWhere((item) => item['id']?.toString() == productId);
    _saveWishlist();
    notifyListeners();
  }
}