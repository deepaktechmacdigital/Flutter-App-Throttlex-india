import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/shopify_service.dart';
import '../auth/auth_manager.dart';
import '../collections/collection_page.dart';
import '../products/product_detail_page.dart';
import 'cart_manager.dart';

const Color _brandOrange = Color(0xFFFF4D00);
const Color _brandBlack = Color(0xFF111111);
const Color _surfaceBg = Color(0xFFF6F7F9);
const Color _borderLight = Color(0xFFE6E8EC);

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  static const MethodChannel _checkoutChannel =
  MethodChannel('shopify_checkout_sheet');

  static const double _freeShippingThreshold = 1000.0;
  static const double _tier10OffThreshold = 5000.0;
  static const double _tier20OffThreshold = 10000.0;

  bool _isCheckingOut = false;
  JsonList _upsellProducts = [];

  @override
  void initState() {
    super.initState();
    _loadUpsellProducts();
  }

  Future<void> _loadUpsellProducts() async {
    try {
      final products = await ShopifyService.getProducts(first: 8);
      if (!mounted) return;
      setState(() {
        _upsellProducts = products.take(6).toList();
      });
    } catch (_) {}
  }

  Future<void> _refreshCart() async {
    await Future.wait([
      CartManager.instance.loadCart(),
      _loadUpsellProducts(),
    ]);
  }

  double _discountRateForTotal(double total) {
    if (total >= _tier20OffThreshold) return 0.20;
    if (total >= _tier10OffThreshold) return 0.10;
    return 0.0;
  }

  Future<void> _startCheckout() async {
    final cart = CartManager.instance;
    if (cart.items.isEmpty) return;

    setState(() => _isCheckingOut = true);

    _checkoutChannel.setMethodCallHandler((call) async {
      if (call.method == 'onComplete') {
        cart.clear();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order placed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else if (call.method == 'onFail') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Checkout error: ${call.arguments ?? "Failed"}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });

    try {
      final JsonList lines = cart.items.map((item) {
        return <String, dynamic>{
          'merchandiseId': item.variantId,
          'quantity': item.quantity,
        };
      }).toList();

      final rawToken = AuthManager.instance.accessToken?.trim();
      final String? token =
      (rawToken != null && rawToken.isNotEmpty) ? rawToken : null;

      String checkoutUrl;
      try {
        checkoutUrl = await ShopifyService.createCheckoutUrl(
          lines: lines,
          customerAccessToken: token,
        );
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (token != null && msg.contains('customer is invalid')) {
          checkoutUrl = await ShopifyService.createCheckoutUrl(
            lines: lines,
            customerAccessToken: null,
          );
        } else {
          rethrow;
        }
      }

      await _checkoutChannel.invokeMethod('presentCheckout', {
        'checkoutUrl': checkoutUrl,
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCheckingOut = false);
      }
    }
  }

  void _removeCartItem(CartManager cart, dynamic item) {
    try {
      (cart as dynamic).removeItem(item.variantId);
      return;
    } catch (_) {}

    while (cart.items.any((e) => e.variantId == item.variantId)) {
      final beforeCount = cart.items.length;
      cart.decrementQuantity(item.variantId);
      if (cart.items.length == beforeCount) break;
    }
  }

  List<String> _variantLines(dynamic item) {
    final lines = <String>[];
    try {
      final title = item.variantTitle?.toString().trim() ?? '';
      if (title.isNotEmpty && title.toLowerCase() != 'default title') {
        final parts = title.split(' / ');
        for (final p in parts) {
          final clean = p.trim();
          if (clean.isNotEmpty) lines.add(clean);
        }
      }
    } catch (_) {}

    if (lines.isEmpty) {
      try {
        final raw = item.rawProduct;
        if (raw is Map) {
          final sel = raw['selectedVariant'];
          if (sel is Map && sel['selectedOptions'] is List) {
            for (final opt in sel['selectedOptions']) {
              if (opt is Map) {
                final n = opt['name']?.toString() ?? '';
                final v = opt['value']?.toString() ?? '';
                if (n.isNotEmpty && v.isNotEmpty && v != 'Default Title') {
                  lines.add('$n: $v');
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    return lines;
  }

  String _formatMoney(String currency, double amount) {
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    return '$symbol${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartManager.instance;

    return Scaffold(
      backgroundColor: _surfaceBg,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: cart,
          builder: (context, _) {
            final subtotal = cart.totalAmount;
            final discountRate = _discountRateForTotal(subtotal);
            final discountAmount = subtotal * discountRate;
            final finalSubtotal =
            (subtotal - discountAmount).clamp(0.0, subtotal);

            return Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Your Cart',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _brandBlack,
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            color: _brandBlack,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: _borderLight),
                if (cart.items.isNotEmpty) _buildShippingThresholdBar(cart),
                Expanded(
                  child: RefreshIndicator(
                    color: _brandOrange,
                    onRefresh: _refreshCart,
                    child: cart.items.isEmpty
                        ? _buildEmptyCart()
                        : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      children: [
                        for (int i = 0; i < cart.items.length; i++) ...[
                          _buildCartItemCard(cart, cart.items[i]),
                          if (i < cart.items.length - 1)
                            const SizedBox(height: 12),
                        ],
                        if (_upsellProducts.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          const Text(
                            'You May Also Like',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _brandBlack,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 216,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _upsellProducts.length,
                              separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                return _buildUpsellCard(
                                  cart,
                                  _upsellProducts[index],
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (cart.items.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    decoration: const BoxDecoration(
                      color: _brandBlack,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 10,
                          offset: Offset(0, -3),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Subtotal',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (discountRate > 0) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _brandOrange,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '${(discountRate * 100).toInt()}% OFF',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Row(
                                children: [
                                  if (discountRate > 0) ...[
                                    Text(
                                      _formatMoney(cart.currency, subtotal),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white60,
                                        decoration: TextDecoration.lineThrough,
                                        decorationColor: Colors.white60,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    _formatMoney(cart.currency, finalSubtotal),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _brandOrange,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: _isCheckingOut ? null : _startCheckout,
                              child: _isCheckingOut
                                  ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.2,
                                ),
                              )
                                  : const Text(
                                'Check out',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildShippingThresholdBar(CartManager cart) {
    final double total = cart.totalAmount;
    final bool freeShippingUnlocked = total >= _freeShippingThreshold;
    final bool off10Unlocked = total >= _tier10OffThreshold;
    final bool off20Unlocked = total >= _tier20OffThreshold;

    Widget messageWidget;
    if (off20Unlocked) {
      messageWidget = const Text.rich(
        TextSpan(
          style: TextStyle(fontSize: 12.5, color: _brandBlack, height: 1.35),
          children: [
            TextSpan(text: '🎉 '),
            TextSpan(
              text: 'Congrats! ',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            TextSpan(text: 'You unlocked '),
            TextSpan(
              text: 'Free Shipping + 20% OFF!',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      );
    } else if (off10Unlocked) {
      final rem =
      (_tier20OffThreshold - total).clamp(0.0, _tier20OffThreshold);
      messageWidget = Text.rich(
        TextSpan(
          style: const TextStyle(
            fontSize: 12.5,
            color: _brandBlack,
            height: 1.35,
          ),
          children: [
            const TextSpan(text: '🎉 '),
            const TextSpan(
              text: 'Free Shipping + 10% OFF ',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const TextSpan(text: 'unlocked! Add '),
            TextSpan(
              text: _formatMoney(cart.currency, rem),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: _brandOrange,
              ),
            ),
            const TextSpan(text: ' more for '),
            const TextSpan(
              text: '20% OFF',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      );
    } else if (freeShippingUnlocked) {
      final rem =
      (_tier10OffThreshold - total).clamp(0.0, _tier10OffThreshold);
      messageWidget = Text.rich(
        TextSpan(
          style: const TextStyle(
            fontSize: 12.5,
            color: _brandBlack,
            height: 1.35,
          ),
          children: [
            const TextSpan(text: '🎉 '),
            const TextSpan(
              text: 'Free Shipping ',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const TextSpan(text: 'unlocked! Add '),
            TextSpan(
              text: _formatMoney(cart.currency, rem),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: _brandOrange,
              ),
            ),
            const TextSpan(text: ' more for '),
            const TextSpan(
              text: '10% OFF',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      );
    } else {
      final rem = (_freeShippingThreshold - total)
          .clamp(0.0, _freeShippingThreshold);
      messageWidget = Text.rich(
        TextSpan(
          style: const TextStyle(
            fontSize: 12.5,
            color: _brandBlack,
            height: 1.35,
          ),
          children: [
            const TextSpan(text: 'Add '),
            TextSpan(
              text: _formatMoney(cart.currency, rem),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: _brandOrange,
              ),
            ),
            const TextSpan(text: ' more to unlock '),
            const TextSpan(
              text: 'Free Shipping',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderLight),
        boxShadow: const [
          BoxShadow(
            color: Color(0x07000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const double nodeSize = 26;
              const double radius = nodeSize / 2;
              final double fullWidth = constraints.maxWidth;

              final double x1 = fullWidth * 0.22;
              final double x3 = fullWidth - radius;
              final double x2 = (x1 + x3) / 2;

              double fillX = 0;
              if (total <= 0) {
                fillX = 0;
              } else if (total < _freeShippingThreshold) {
                fillX = (total / _freeShippingThreshold) * x1;
              } else if (total < _tier10OffThreshold) {
                fillX = x1 +
                    ((total - _freeShippingThreshold) /
                        (_tier10OffThreshold - _freeShippingThreshold)) *
                        (x2 - x1);
              } else if (total < _tier20OffThreshold) {
                fillX = x2 +
                    ((total - _tier10OffThreshold) /
                        (_tier20OffThreshold - _tier10OffThreshold)) *
                        (x3 - x2);
              } else {
                fillX = x3;
              }

              Widget labelAt(double centerX, String text, {required bool bold}) {
                const double boxW = 92;
                final double left =
                (centerX - boxW / 2).clamp(0.0, fullWidth - boxW);
                return Positioned(
                  left: left,
                  width: boxW,
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: bold ? 12 : 11,
                      height: 1.2,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                      color: _brandBlack,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  SizedBox(
                    height: 18,
                    child: Stack(
                      children: [
                        labelAt(x1, '₹1,000+', bold: true),
                        labelAt(x2, '₹5,000+', bold: true),
                        labelAt(x3, '₹10,000+', bold: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: nodeSize,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Positioned(
                          left: 0,
                          width: x3,
                          child: Container(
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: _borderLight,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: fillX.clamp(0.0, x3),
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: _brandOrange,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Positioned(
                          left: x1 - radius,
                          child: _ThresholdCheckNode(
                            unlocked: freeShippingUnlocked,
                            size: nodeSize,
                          ),
                        ),
                        Positioned(
                          left: x2 - radius,
                          child: _ThresholdCheckNode(
                            unlocked: off10Unlocked,
                            size: nodeSize,
                          ),
                        ),
                        Positioned(
                          left: x3 - radius,
                          child: _ThresholdCheckNode(
                            unlocked: off20Unlocked,
                            size: nodeSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 18,
                    child: Stack(
                      children: [
                        labelAt(x1, 'Free Shipping', bold: false),
                        labelAt(x2, '10% Off', bold: false),
                        labelAt(x3, '20% Off', bold: false),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: _borderLight),
          const SizedBox(height: 10),
          messageWidget,
        ],
      ),
    );
  }

  Widget _buildEmptyCart() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 150),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  size: 72,
                  color: Colors.grey,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your cart is currently empty',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _brandOrange,
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CollectionPage(
                            collectionHandle: 'rope-access',
                            collectionTitle: 'All Products',
                          ),
                        ),
                      );
                    },
                    child: const Text(
                      'Continue Shopping',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCartItemCard(CartManager cart, dynamic item) {
    final variantLines = _variantLines(item);
    final lineTotal = (item.price as double) * (item.quantity as int);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 84,
            height: 92,
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                ? Image.network(
              item.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.inventory_2_outlined,
                color: Colors.grey,
              ),
            )
                : const Icon(
              Icons.inventory_2_outlined,
              color: Colors.grey,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title.toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: _brandBlack,
                  ),
                ),
                for (final line in variantLines) ...[
                  const SizedBox(height: 2),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      height: 30,
                      decoration: BoxDecoration(
                        border: Border.all(color: _borderLight),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => cart.decrementQuantity(item.variantId),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(
                                Icons.remove,
                                size: 15,
                                color: _brandBlack,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => cart.incrementQuantity(item.variantId),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(
                                Icons.add,
                                size: 15,
                                color: _brandBlack,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => _removeCartItem(cart, item),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: _brandBlack,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatMoney(item.currency.toString(), lineTotal),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _brandBlack,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpsellCard(CartManager cart, JsonMap product) {
    final title = product['title']?.toString() ?? '';
    final imgUrl = product['featuredImage']?['url']?.toString();
    final rawPrice =
        product['priceRange']?['minVariantPrice']?['amount']?.toString() ?? '0';
    final currency =
        product['priceRange']?['minVariantPrice']?['currencyCode']?.toString() ??
            'INR';
    final priceVal = double.tryParse(rawPrice) ?? 0;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailPage(product: product),
          ),
        );
      },
      child: Container(
        width: 132,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 114,
              width: double.infinity,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFA),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: imgUrl != null && imgUrl.isNotEmpty
                  ? Image.network(imgUrl, fit: BoxFit.contain)
                  : const Icon(Icons.inventory_2_outlined, size: 32),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: _brandBlack,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _formatMoney(currency, priceVal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _brandBlack,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => cart.addProduct(product),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: _brandOrange,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_shopping_cart,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThresholdCheckNode extends StatelessWidget {
  final bool unlocked;
  final double size;

  const _ThresholdCheckNode({
    required this.unlocked,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: unlocked ? _brandOrange : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: unlocked ? _brandOrange : const Color(0xFFCBD5E1),
          width: 2,
        ),
      ),
      child: Icon(
        Icons.check,
        size: 15,
        color: unlocked ? Colors.white : const Color(0xFF94A3B8),
      ),
    );
  }
}