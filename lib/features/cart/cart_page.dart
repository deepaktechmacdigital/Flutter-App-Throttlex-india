import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/shopify_service.dart';
import '../auth/auth_manager.dart';
import '../collections/collection_page.dart';
import '../products/product_detail_page.dart';
import 'cart_manager.dart';

const Color _brandOrange = Color(0xFFFF5A1F);
const Color _brandNavy = Color(0xFF0C3C78);

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  static const MethodChannel _checkoutChannel =
  MethodChannel('shopify_checkout_sheet');

  // Apni store ke hisaab se Free Shipping limit yahan change kar sakte hain
  static const double _freeShippingThreshold = 5000.0;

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
            content: Text('Order successfully place ho gaya!'),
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

      final checkoutUrl = await ShopifyService.createCheckoutUrl(
        lines: lines,
        customerAccessToken: AuthManager.instance.accessToken,
      );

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
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: cart,
          builder: (context, _) {
            return Column(
              children: [
                // ==================== TOP DRAWER HEADER ====================
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Your Cart',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF111827),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            color: _brandNavy,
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
                const Divider(height: 1, color: Color(0xFFE5E7EB)),

                // ==================== FREE SHIPPING THRESHOLD BAR ====================
                if (cart.items.isNotEmpty) _buildShippingThresholdBar(cart),

                // ==================== SCROLLABLE CONTENT ====================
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
                        // Cart Items List
                        for (int i = 0; i < cart.items.length; i++) ...[
                          _buildCartItemCard(cart, cart.items[i]),
                          if (i < cart.items.length - 1)
                            const SizedBox(height: 12),
                        ],

                        // You May Also Like Section
                        if (_upsellProducts.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          const Text(
                            'You May Also Like',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 225,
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

                        const SizedBox(height: 18),

                        // Currency / GST Info Callout Box
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFF3B389),
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.info,
                                  size: 18,
                                  color: _brandNavy,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: Color(0xFF374151),
                                    ),
                                    children: [
                                      const TextSpan(
                                        text:
                                        'Prices are shown in your local currency for reference. The final transaction will be processed in ',
                                      ),
                                      TextSpan(
                                        text: cart.currency == 'INR'
                                            ? '₹'
                                            : cart.currency,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF111827),
                                        ),
                                      ),
                                      const TextSpan(
                                        text:
                                        ' at checkout (inclusive of applicable taxes).',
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
                  ),
                ),

                // ==================== STICKY SUBTOTAL + CHECK OUT FOOTER ====================
                if (cart.items.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    decoration: const BoxDecoration(
                      color: _brandNavy,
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
                              const Text(
                                'Subtotal',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                _formatMoney(cart.currency, cart.totalAmount),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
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
                                  borderRadius: BorderRadius.circular(6),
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
    final double remaining =
    (_freeShippingThreshold - total).clamp(0.0, _freeShippingThreshold);
    final double progress = (total / _freeShippingThreshold).clamp(0.0, 1.0);
    final bool unlocked = remaining <= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: unlocked ? const Color(0xFFECFDF5) : const Color(0xFFFFF7ED),
        border: const Border(
          bottom: BorderSide(color: Color(0xFFE5E7EB)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                unlocked
                    ? Icons.check_circle_rounded
                    : Icons.local_shipping_outlined,
                size: 18,
                color: unlocked ? const Color(0xFF16A34A) : _brandOrange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: unlocked
                    ? const Text(
                  'Congrats! You\'ve unlocked FREE Shipping!',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                )
                    : RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF374151),
                    ),
                    children: [
                      const TextSpan(text: 'Add '),
                      TextSpan(
                        text: _formatMoney(cart.currency, remaining),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _brandOrange,
                        ),
                      ),
                      const TextSpan(text: ' more for '),
                      const TextSpan(
                        text: 'FREE Shipping',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111827),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor: AlwaysStoppedAnimation<Color>(
                unlocked ? const Color(0xFF16A34A) : _brandOrange,
              ),
            ),
          ),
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
                  'Aapka cart abhi khaali hai',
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
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Product Image
          Container(
            width: 84,
            height: 92,
            decoration: BoxDecoration(
              color: const Color(0xFFF8F8F8),
              borderRadius: BorderRadius.circular(6),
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

          // Title, Variant Lines & Quantity Stepper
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
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF111827),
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
                    // Stepper (- 1 +)
                    Container(
                      height: 30,
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFD1D5DB)),
                        borderRadius: BorderRadius.circular(4),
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
                                color: Color(0xFF374151),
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
                                color: Color(0xFF374151),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Delete Trash Icon
                    InkWell(
                      onTap: () => _removeCartItem(cart, item),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: Color(0xFF374151),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Right Line Price
          Text(
            _formatMoney(item.currency.toString(), lineTotal),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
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
        width: 124,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F8F8),
                  borderRadius: BorderRadius.circular(6),
                ),
                clipBehavior: Clip.antiAlias,
                child: imgUrl != null && imgUrl.isNotEmpty
                    ? Image.network(imgUrl, fit: BoxFit.cover)
                    : const Icon(Icons.inventory_2_outlined, size: 32),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 6),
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
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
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
                      color: _brandNavy,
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