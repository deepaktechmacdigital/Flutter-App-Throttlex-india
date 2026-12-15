import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/shopify_service.dart';
import '../cart/cart_manager.dart';
import '../cart/cart_page.dart';
import '../collections/collection_page.dart';
import '../wishlist/wishlist_manager.dart';

const Color _brandOrange = Color(0xFFFF4D00);
const Color _brandBlack = Color(0xFF111111);

class ProductDetailPage extends StatefulWidget {
  final JsonMap product;

  const ProductDetailPage({
    super.key,
    required this.product,
  });

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late JsonMap _product;
  bool _isLoadingFullDetails = false;
  bool _isAddingToCart = false;

  List<String> _galleryImages = [];
  int _selectedImageIndex = 0;

  List<JsonMap> _options = [];
  List<JsonMap> _variants = [];
  final Map<String, String> _selectedOptions = {};

  int _quantity = 1;
  int _selectedDetailTab = 0; // 0: Description, 1: How to Use, 2: Delivery, 3: FAQs

  JsonList _relatedProducts = [];
  JsonList _topCollections = [];

  @override
  void initState() {
    super.initState();
    _product = Map<String, dynamic>.from(widget.product);
    _extractProductData(_product);
    _fetchFullProductDetails();
    _loadExtras();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _fetchFullProductDetails(isRefresh: true),
      _loadExtras(),
    ]);
  }

  void _extractProductData(JsonMap data) {
    // 1. Gallery Images
    final imgs = <String>[];
    final featured = data['featuredImage']?['url']?.toString();
    if (featured != null && featured.isNotEmpty) {
      imgs.add(featured);
    }

    final edges = data['images']?['edges'];
    if (edges is List) {
      for (final edge in edges) {
        final url = edge['node']?['url']?.toString();
        if (url != null && url.isNotEmpty && !imgs.contains(url)) {
          imgs.add(url);
        }
      }
    }
    _galleryImages = imgs;
    if (_selectedImageIndex >= _galleryImages.length) {
      _selectedImageIndex = 0;
    }

    // 2. Options
    final rawOptions = data['options'];
    if (rawOptions is List) {
      _options = rawOptions
          .whereType()
          .map((e) => Map<String, dynamic>.from(e))
          .where((opt) {
        final name = opt['name']?.toString() ?? '';
        final vals = opt['values'];
        return !(name == 'Title' &&
            vals is List &&
            vals.length == 1 &&
            vals.first == 'Default Title');
      }).toList();
    }

    // 3. Variants
    final rawVariants = data['variants']?['edges'];
    if (rawVariants is List) {
      _variants = rawVariants
          .whereType()
          .map((e) => Map<String, dynamic>.from(e['node'] as Map? ?? {}))
          .where((v) => v.isNotEmpty)
          .toList();
    }

    // Default selected options (first available variant ya pehla variant)
    if (_variants.isNotEmpty && _selectedOptions.isEmpty) {
      final initialVariant = _variants.firstWhere(
            (v) => v['availableForSale'] == true,
        orElse: () => _variants.first,
      );
      final selOpts = initialVariant['selectedOptions'];
      if (selOpts is List) {
        for (final opt in selOpts) {
          final name = opt['name']?.toString() ?? '';
          final value = opt['value']?.toString() ?? '';
          if (name.isNotEmpty && value.isNotEmpty) {
            _selectedOptions[name] = value;
          }
        }
      }
    } else if (_selectedOptions.isEmpty) {
      for (final opt in _options) {
        final name = opt['name']?.toString() ?? '';
        final vals = opt['values'];
        if (name.isNotEmpty && vals is List && vals.isNotEmpty) {
          _selectedOptions[name] = vals.first.toString();
        }
      }
    }
  }

  Future<void> _fetchFullProductDetails({bool isRefresh = false}) async {
    final handle = _product['handle']?.toString() ?? '';
    if (handle.isEmpty) return;

    if (!isRefresh) {
      setState(() => _isLoadingFullDetails = true);
    }
    try {
      final fullData = await ShopifyService.getProductByHandle(handle);
      if (!mounted || fullData == null) {
        if (mounted && !isRefresh) {
          setState(() => _isLoadingFullDetails = false);
        }
        return;
      }
      setState(() {
        _product = {..._product, ...fullData};
        _extractProductData(_product);
        _isLoadingFullDetails = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingFullDetails = false);
    }
  }

  Future<void> _loadExtras() async {
    try {
      final products = await ShopifyService.getProducts(first: 8);
      final collections = await ShopifyService.getCollections();
      if (!mounted) return;

      final currentId = _product['id']?.toString() ?? '';
      setState(() {
        _relatedProducts = products
            .where((p) => (p['id']?.toString() ?? '') != currentId)
            .take(6)
            .toList();
        _topCollections = collections
            .where((c) => (c['image']?['url']?.toString() ?? '').isNotEmpty)
            .take(4)
            .toList();
      });
    } catch (_) {}
  }

  JsonMap? get _activeVariant {
    if (_variants.isEmpty) return null;
    for (final variant in _variants) {
      final selOpts = variant['selectedOptions'];
      if (selOpts is! List) continue;
      bool matchesAll = true;
      for (final opt in selOpts) {
        final name = opt['name']?.toString() ?? '';
        final value = opt['value']?.toString() ?? '';
        if (_selectedOptions[name] != null &&
            _selectedOptions[name] != value) {
          matchesAll = false;
          break;
        }
      }
      if (matchesAll) return variant;
    }
    return _variants.first;
  }

  bool get _isAvailable {
    final v = _activeVariant;
    if (v != null) return v['availableForSale'] == true;
    return _product['availableForSale'] == true;
  }

  String get _currentPriceText {
    final v = _activeVariant;
    final priceMap =
        v?['price'] ?? _product['priceRange']?['minVariantPrice'];
    final raw = priceMap?['amount']?.toString() ?? '0';
    final currency = priceMap?['currencyCode']?.toString() ?? 'INR';
    final val = double.tryParse(raw) ?? 0;
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    return '$symbol${val.toStringAsFixed(2)}';
  }

  String? get _compareAtPriceText {
    final v = _activeVariant;
    final compareMap = v?['compareAtPrice'];
    if (compareMap == null) return null;
    final raw = compareMap['amount']?.toString() ?? '0';
    final val = double.tryParse(raw) ?? 0;
    if (val <= 0) return null;
    final currency = compareMap['currencyCode']?.toString() ?? 'INR';
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    return '$symbol${val.toStringAsFixed(2)}';
  }

  void _selectOption(String optionName, String value) {
    setState(() {
      _selectedOptions[optionName] = value;
      final variantImg = _activeVariant?['image']?['url']?.toString();
      if (variantImg != null && variantImg.isNotEmpty) {
        final idx = _galleryImages.indexOf(variantImg);
        if (idx >= 0) {
          _selectedImageIndex = idx;
        } else {
          _galleryImages.insert(0, variantImg);
          _selectedImageIndex = 0;
        }
      }
    });
  }

  String? _imageForOptionValue(String optionName, String value) {
    for (final v in _variants) {
      final selOpts = v['selectedOptions'];
      if (selOpts is List) {
        final hasVal = selOpts.any(
              (o) => o['name'] == optionName && o['value'] == value,
        );
        if (hasVal) {
          final url = v['image']?['url']?.toString();
          if (url != null && url.isNotEmpty) return url;
        }
      }
    }
    return null;
  }

  Future<void> _handleAddToCart() async {
    if (!_isAvailable || _isAddingToCart) return;

    setState(() => _isAddingToCart = true);

    final variant = _activeVariant;
    final payload = Map<String, dynamic>.from(_product);
    if (variant != null) {
      payload['selectedVariant'] = variant;
      payload['variantId'] = variant['id'];
      payload['variantTitle'] = variant['title'];
      if (variant['price'] != null) {
        payload['priceRange'] = {'minVariantPrice': variant['price']};
      }
      if (variant['image']?['url'] != null) {
        payload['featuredImage'] = variant['image'];
      }
    }

    for (int i = 0; i < _quantity; i++) {
      CartManager.instance.addProduct(payload);
    }

    await Future.delayed(const Duration(milliseconds: 350));

    if (!mounted) return;
    setState(() => _isAddingToCart = false);

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CartPage()),
    );
  }

  void _openImageZoom(String imageUrl) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: Image.network(imageUrl, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInquirySheet({required String heading}) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final noteCtrl = TextEditingController(
      text: 'Product: ${_product['title'] ?? ''} (Qty: $_quantity)',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Aapka Naam',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile Number / Email',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Requirement / Message',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _brandOrange),
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Aapki request submit ho gayi hai!'),
                    ),
                  );
                },
                child: const Text(
                  'Submit Request',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final productId = _product['id']?.toString() ?? '';
    final title = _product['title']?.toString() ?? 'Product';
    final vendor =
    (_product['vendor']?.toString() ?? 'ThrottleX India').toUpperCase();
    final rawDesc = _product['descriptionHtml']?.toString().isNotEmpty == true
        ? _product['descriptionHtml'].toString()
        : (_product['description']?.toString() ?? '');
    final cleanDescription = _stripHtml(rawDesc);

    final activeImg =
    _galleryImages.isNotEmpty ? _galleryImages[_selectedImageIndex] : null;

    return Scaffold(
      backgroundColor: Colors.white,

      // ==================== PDP BODY (NO TOP HEADER) ====================
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _brandOrange,
          onRefresh: _refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Main Image + Right-Side Vertical Thumbnails
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: SizedBox(
                    height: 310,
                    child: Row(
                      children: [
                        // Large Main Image
                        Expanded(
                          child: Stack(
                            children: [
                              GestureDetector(
                                onTap: activeImg != null
                                    ? () => _openImageZoom(activeImg)
                                    : null,
                                child: Container(
                                  width: double.infinity,
                                  height: double.infinity,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8F8F8),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFEEEEEE),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: activeImg != null
                                      ? Image.network(
                                    activeImg,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                    const Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 50,
                                      color: Colors.grey,
                                    ),
                                  )
                                      : const Icon(
                                    Icons.image_not_supported_outlined,
                                    size: 50,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: GestureDetector(
                                  onTap: () => Navigator.pop(context),
                                  child: Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0x26000000),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.arrow_back,
                                      size: 18,
                                      color: _brandBlack,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: ListenableBuilder(
                                  listenable: WishlistManager.instance,
                                  builder: (context, _) {
                                    final fav = WishlistManager.instance
                                        .isWishlisted(productId);
                                    return GestureDetector(
                                      onTap: () => WishlistManager.instance
                                          .toggleWishlist(_product),
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Color(0x26000000),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          fav
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          size: 18,
                                          color:
                                          fav ? Colors.red : _brandBlack,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              if (activeImg != null)
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: GestureDetector(
                                    onTap: () => _openImageZoom(activeImg),
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Color(0x26000000),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.zoom_in,
                                        size: 18,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Right Vertical Thumbnail Strip
                        if (_galleryImages.length > 1) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 56,
                            child: ListView.separated(
                              itemCount: _galleryImages.length,
                              separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final isSelected = index == _selectedImageIndex;
                                return GestureDetector(
                                  onTap: () => setState(
                                          () => _selectedImageIndex = index),
                                  child: Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8F8F8),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? _brandOrange
                                            : const Color(0xFFE0E0E0),
                                        width: isSelected ? 1.8 : 1,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Image.network(
                                      _galleryImages[index],
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // 2. Vendor, Title, Rating, Price & Short Summary
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendor,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                          color: _brandBlack,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ...List.generate(
                            5,
                                (_) => const Icon(
                              Icons.star,
                              size: 16,
                              color: Color(0xFFFFB800),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            '(12 reviews)',
                            style:
                            TextStyle(fontSize: 12.5, color: Colors.black54),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _currentPriceText,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: _brandBlack,
                            ),
                          ),
                          if (_compareAtPriceText != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              _compareAtPriceText!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (_isLoadingFullDetails)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(
                            color: _brandOrange,
                            minHeight: 2,
                          ),
                        ),
                      if (cleanDescription.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          cleanDescription,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // 3. Dynamic Shopify Variants
                      for (final option in _options)
                        _buildOptionSelector(option),

                      // 4. Stock Availability Indicator
                      Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: _isAvailable
                                  ? const Color(0xFF16A34A)
                                  : Colors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isAvailable
                                ? 'In stock, ready to ship'
                                : 'Currently out of stock',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _isAvailable
                                  ? const Color(0xFF16A34A)
                                  : Colors.red,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // 5. Quantity Stepper
                      const Text(
                        'QUANTITY',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: Color(0xFF374151),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 40,
                        width: 124,
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFD1D5DB)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.remove, size: 18),
                              onPressed: _quantity > 1
                                  ? () => setState(() => _quantity--)
                                  : null,
                            ),
                            Text(
                              '$_quantity',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.add, size: 18),
                              onPressed: () => setState(() => _quantity++),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 6. Full-Width Add to Cart & Quote for Bulk Orders
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _isAvailable
                                ? _brandOrange
                                : Colors.grey.shade400,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: (_isAvailable && !_isAddingToCart)
                              ? _handleAddToCart
                              : null,
                          child: _isAddingToCart
                              ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                              : Text(
                            _isAvailable ? 'Add to cart' : 'Sold out',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFFFFF3ED),
                            foregroundColor: _brandOrange,
                            side: const BorderSide(color: Color(0xFFFFD5C2)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => _openInquirySheet(
                            heading: 'Quote for Bulk Orders',
                          ),
                          child: const Text(
                            'Quote for Bulk Orders',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 7. Tax & Free Shipping Notice Box
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Color(0xFF2563EB),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Prices are inclusive of applicable GST. Free standard shipping on prepaid orders across India.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: Color(0xFF4B5563),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 8. 3 Delivery / Trust Cards
                      _buildTrustCard(
                        icon: Icons.local_shipping_outlined,
                        title: 'Fast Delivery',
                        subtitle: 'Delivery in 3-5 days',
                      ),
                      const SizedBox(height: 8),
                      _buildTrustCard(
                        icon: Icons.public_outlined,
                        title: 'Shipping',
                        subtitle: 'Pan-India Shipping',
                      ),
                      const SizedBox(height: 8),
                      _buildTrustCard(
                        icon: Icons.assignment_return_outlined,
                        title: 'Free Returns',
                        subtitle: 'Return within 15 days',
                      ),

                      const SizedBox(height: 14),

                      // 9. Enquire | Share | Ask a Question Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildActionLink(
                            icon: Icons.mail_outline,
                            label: 'Enquire',
                            onTap: () =>
                                _openInquirySheet(heading: 'Product Enquiry'),
                          ),
                          _buildActionLink(
                            icon: Icons.share_outlined,
                            label: 'Share',
                            onTap: () {
                              final handle =
                                  _product['handle']?.toString() ?? '';
                              Clipboard.setData(
                                ClipboardData(
                                  text:
                                  'https://throttlexindia.com/products/$handle',
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Product link copy ho gaya!'),
                                ),
                              );
                            },
                          ),
                          _buildActionLink(
                            icon: Icons.help_outline,
                            label: 'Ask a Question',
                            onTap: () =>
                                _openInquirySheet(heading: 'Ask a Question'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // 10. 4-Tab Product Details Card
                      _buildTabbedDetailsCard(cleanDescription),
                    ],
                  ),
                ),

                // 11. You May Also Like Carousel
                if (_relatedProducts.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Center(
                    child: Text(
                      'You may also like',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _brandBlack,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 235,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: _relatedProducts.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = _relatedProducts[index];
                        return _buildRelatedProductCard(item);
                      },
                    ),
                  ),
                ],

                // 12. Top Collections 2x2 Grid
                if (_topCollections.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Center(
                    child: Text(
                      'Top Collections',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _brandBlack,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _topCollections.length,
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.35,
                      ),
                      itemBuilder: (context, index) {
                        final col = _topCollections[index];
                        final colTitle = col['title']?.toString() ?? '';
                        final colHandle = col['handle']?.toString() ?? '';
                        final colImg = col['image']?['url']?.toString() ?? '';

                        return GestureDetector(
                          onTap: () {
                            if (colHandle.isEmpty) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CollectionPage(
                                  collectionHandle: colHandle,
                                  collectionTitle: colTitle,
                                ),
                              ),
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(colImg, fit: BoxFit.cover),
                                Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Color(0xB3000000),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 10,
                                  right: 10,
                                  bottom: 10,
                                  child: Text(
                                    colTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),

      // ==================== STICKY ADD TO CART + SAME APP FOOTER ====================
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sticky Add to Cart Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE5E7EB)),
                bottom: BorderSide(color: Color(0xFFEEEEEE)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 8,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                if (activeImg != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      activeImg,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _brandBlack,
                        ),
                      ),
                      Text(
                        _currentPriceText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _brandOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Compact Qty Stepper
                Container(
                  height: 34,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _quantity > 1
                            ? () => setState(() => _quantity--)
                            : null,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(Icons.remove, size: 15),
                        ),
                      ),
                      Text(
                        '$_quantity',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _quantity++),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(Icons.add, size: 15),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 36,
                  width: 108,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor:
                      _isAvailable ? _brandOrange : Colors.grey.shade400,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    onPressed: (_isAvailable && !_isAddingToCart)
                        ? _handleAddToCart
                        : null,
                    child: _isAddingToCart
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Text(
                      'Add to cart',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Same App Footer (NavigationBar)
          NavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (_) {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
            backgroundColor: Colors.white,
            indicatorColor: const Color(0xFFFFE5DA),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: _brandOrange),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.category_outlined),
                selectedIcon: Icon(Icons.category, color: _brandOrange),
                label: 'Categories',
              ),
              NavigationDestination(
                icon: Icon(Icons.favorite_border),
                selectedIcon: Icon(Icons.favorite, color: _brandOrange),
                label: 'Wishlist',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: _brandOrange),
                label: 'Account',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== HELPER WIDGETS ====================

  Widget _buildOptionSelector(JsonMap option) {
    final name = option['name']?.toString() ?? '';
    final values = (option['values'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final selectedVal = _selectedOptions[name] ?? '';
    final isColorOption = name.toLowerCase().contains('color') ||
        name.toLowerCase().contains('colour');

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12,
                color: _brandBlack,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
              children: [
                TextSpan(text: '${name.toUpperCase()}: '),
                TextSpan(
                  text: selectedVal,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: values.map((val) {
              final isSelected = val == selectedVal;
              final swatchUrl =
              isColorOption ? _imageForOptionValue(name, val) : null;

              if (swatchUrl != null) {
                return GestureDetector(
                  onTap: () => _selectOption(name, val),
                  child: Container(
                    width: 42,
                    height: 42,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isSelected
                            ? _brandOrange
                            : const Color(0xFFD1D5DB),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.network(swatchUrl, fit: BoxFit.cover),
                    ),
                  ),
                );
              }

              return GestureDetector(
                onTap: () => _selectOption(name, val),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color:
                    isSelected ? const Color(0xFFFFF5F0) : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color:
                      isSelected ? _brandOrange : const Color(0xFFD1D5DB),
                      width: isSelected ? 1.6 : 1,
                    ),
                  ),
                  child: Text(
                    val,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? _brandOrange : _brandBlack,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22, color: _brandBlack),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: _brandBlack,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11.5, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildActionLink({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: const Color(0xFF374151)),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF374151),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabbedDetailsCard(String descriptionText) {
    const tabs = ['DESCRIPTION', 'HOW TO USE IT', 'DELIVERY INFO', 'FAQS'];

    String tabBody;
    switch (_selectedDetailTab) {
      case 1:
        tabBody =
        '• Inspect the gear thoroughly before and after every session.\n'
            '• Always pair with compatible EN/UIAA certified hardware.\n'
            '• Avoid contact with sharp edges, chemicals, and extreme heat.\n'
            '• Store in a cool, dry, ventilated bag away from direct sunlight.';
        break;
      case 2:
        tabBody =
        '• Orders are dispatched within 24–48 business hours.\n'
            '• Standard Pan-India delivery takes 3–5 working days.\n'
            '• Easy 15-day return & replacement policy on unused items in original packaging.';
        break;
      case 3:
        tabBody =
        'Q: Is this product certified for professional use?\n'
            'A: Yes, all safety equipment meets strict industrial & climbing standards.\n\n'
            'Q: Do you provide GST invoice and bulk discounts?\n'
            'A: Yes, GST billing is available on all orders. Use "Quote for Bulk Orders" above for institutional pricing.';
        break;
      default:
        tabBody = descriptionText.isNotEmpty
            ? descriptionText
            : 'Engineered for durability, reliable handling, and long service life across demanding outdoor and industrial environments.';
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tabs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 4.2,
            ),
            itemBuilder: (context, index) {
              final active = index == _selectedDetailTab;
              return InkWell(
                onTap: () => setState(() => _selectedDetailTab = index),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? Colors.white : const Color(0xFFF9FAFB),
                    border: Border(
                      bottom: BorderSide(
                        color: active
                            ? _brandOrange
                            : const Color(0xFFE5E7EB),
                        width: active ? 2 : 1,
                      ),
                      right: index.isEven
                          ? const BorderSide(color: Color(0xFFE5E7EB))
                          : BorderSide.none,
                    ),
                  ),
                  child: Text(
                    tabs[index],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? _brandBlack : Colors.black54,
                    ),
                  ),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              tabBody,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Color(0xFF374151),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedProductCard(JsonMap item) {
    final itemTitle = item['title']?.toString() ?? '';
    final imgUrl = item['featuredImage']?['url']?.toString();
    final rawPrice =
        item['priceRange']?['minVariantPrice']?['amount']?.toString() ?? '0';
    final currency =
        item['priceRange']?['minVariantPrice']?['currencyCode']?.toString() ??
            'INR';
    final val = double.tryParse(rawPrice) ?? 0;
    final symbol = currency == 'INR' ? '₹' : '$currency ';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailPage(product: item),
          ),
        );
      },
      child: Container(
        width: 155,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFEEEEEE)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: imgUrl != null && imgUrl.isNotEmpty
                    ? Image.network(imgUrl, fit: BoxFit.cover)
                    : const Icon(Icons.inventory_2_outlined, size: 40),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              itemTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$symbol${val.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: _brandBlack,
              ),
            ),
          ],
        ),
      ),
    );
  }
}