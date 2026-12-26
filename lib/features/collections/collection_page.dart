import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';
import '../cart/cart_manager.dart';
import '../cart/cart_page.dart';
import '../products/product_detail_page.dart';
import '../wishlist/wishlist_manager.dart';

const Color _brandOrange = Color(0xFFFF4D00);
const Color _brandBlack = Color(0xFF111111);
const Color _surfaceBg = Color(0xFFF6F7F9);
const Color _borderLight = Color(0xFFE6E8EC);
const Color _sliderBlue = Color(0xFF003B73);

enum _SortOption {
  mostRelevant,
  bestSelling,
  alphaAZ,
  alphaZA,
  priceLowToHigh,
  priceHighToLow,
  dateOldToNew,
  dateNewToOld,
}

class CollectionPage extends StatefulWidget {
  final String collectionHandle;
  final String collectionTitle;

  const CollectionPage({
    super.key,
    required this.collectionHandle,
    required this.collectionTitle,
  });

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  JsonList _allProducts = [];
  bool _isLoading = true;
  String? _error;

  // Filter & Sort states
  bool _filterInStock = false;
  bool _filterOutOfStock = false;
  double _maxCollectionPrice = 10000;
  RangeValues _priceRange = const RangeValues(0, 10000);
  _SortOption _sortOption = _SortOption.mostRelevant;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts({bool isRefresh = false}) async {
    if (!isRefresh) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final products = await ShopifyService.getCollectionProducts(
        handle: widget.collectionHandle,
        first: 50,
      );

      double highest = 0;
      for (final p in products) {
        final price = _extractPrice(p);
        if (price > highest) highest = price;
      }
      if (highest <= 0) highest = 10000;

      if (!mounted) return;
      setState(() {
        final wasFullRange =
            _priceRange.start == 0 && _priceRange.end >= _maxCollectionPrice;
        _allProducts = products;
        _maxCollectionPrice = highest;
        _priceRange = wasFullRange
            ? RangeValues(0, highest)
            : RangeValues(
          _priceRange.start.clamp(0.0, highest),
          _priceRange.end.clamp(0.0, highest),
        );
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  double _extractPrice(JsonMap product) {
    final raw =
        product['priceRange']?['minVariantPrice']?['amount']?.toString() ?? '0';
    return double.tryParse(raw) ?? 0;
  }

  double _extractBestSellingScore(JsonMap product) {
    final direct = product['totalSold'] ??
        product['salesCount'] ??
        product['bestSellingRank'];
    if (direct != null) {
      final parsed = double.tryParse(direct.toString());
      if (parsed != null) return parsed;
    }

    final tags = (product['tags'] as List?)
        ?.map((e) => e.toString().toLowerCase())
        .toList() ??
        const [];
    double score = 0;
    if (tags.any((t) => t.contains('best') || t.contains('bestseller'))) {
      score += 100;
    }
    if (product['availableForSale'] == true) score += 10;
    final compareAt = double.tryParse(
      product['compareAtPriceRange']?['minVariantPrice']?['amount']
          ?.toString() ??
          '0',
    ) ??
        0;
    if (compareAt > _extractPrice(product)) score += 5;
    return score;
  }

  DateTime _extractDate(JsonMap product) {
    final raw = product['publishedAt'] ??
        product['createdAt'] ??
        product['updatedAt'] ??
        '';
    return DateTime.tryParse(raw.toString()) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  bool _isProductInStock(JsonMap product) {
    return product['availableForSale'] == true;
  }

  int get _inStockCount =>
      _allProducts.where((p) => _isProductInStock(p)).length;

  int get _outOfStockCount =>
      _allProducts.where((p) => !_isProductInStock(p)).length;

  int get _activeFilterCount {
    int count = 0;
    if (_filterInStock) count++;
    if (_filterOutOfStock) count++;
    if (_priceRange.start > 0 || _priceRange.end < _maxCollectionPrice) {
      count++;
    }
    return count;
  }

  _SortOption get _safeSortOption {
    if (_SortOption.values.contains(_sortOption)) {
      return _sortOption;
    }
    return _SortOption.mostRelevant;
  }

  JsonList get _filteredAndSortedProducts {
    final list = _allProducts.where((p) {
      final inStock = _isProductInStock(p);

      if (_filterInStock && !_filterOutOfStock && !inStock) return false;
      if (_filterOutOfStock && !_filterInStock && inStock) return false;

      final price = _extractPrice(p);
      if (price < _priceRange.start || price > _priceRange.end) return false;

      return true;
    }).toList();

    switch (_safeSortOption) {
      case _SortOption.mostRelevant:
        break;
      case _SortOption.bestSelling:
        list.sort(
              (a, b) =>
              _extractBestSellingScore(b).compareTo(_extractBestSellingScore(a)),
        );
        break;
      case _SortOption.priceLowToHigh:
        list.sort((a, b) => _extractPrice(a).compareTo(_extractPrice(b)));
        break;
      case _SortOption.priceHighToLow:
        list.sort((a, b) => _extractPrice(b).compareTo(_extractPrice(a)));
        break;
      case _SortOption.alphaAZ:
        list.sort(
              (a, b) => (a['title']?.toString() ?? '').toLowerCase().compareTo(
            (b['title']?.toString() ?? '').toLowerCase(),
          ),
        );
        break;
      case _SortOption.alphaZA:
        list.sort(
              (a, b) => (b['title']?.toString() ?? '').toLowerCase().compareTo(
            (a['title']?.toString() ?? '').toLowerCase(),
          ),
        );
        break;
      case _SortOption.dateOldToNew:
        list.sort((a, b) => _extractDate(a).compareTo(_extractDate(b)));
        break;
      case _SortOption.dateNewToOld:
        list.sort((a, b) => _extractDate(b).compareTo(_extractDate(a)));
        break;
    }

    return list;
  }

  String _sortLabel(_SortOption option) {
    switch (option) {
      case _SortOption.mostRelevant:
        return 'Most relevant';
      case _SortOption.bestSelling:
        return 'Best selling';
      case _SortOption.alphaAZ:
        return 'Alphabetically, A-Z';
      case _SortOption.alphaZA:
        return 'Alphabetically, Z-A';
      case _SortOption.priceLowToHigh:
        return 'Price, low to high';
      case _SortOption.priceHighToLow:
        return 'Price, high to low';
      case _SortOption.dateOldToNew:
        return 'Date, old to new';
      case _SortOption.dateNewToOld:
        return 'Date, new to old';
    }
  }

  void _resetFilters() {
    setState(() {
      _filterInStock = false;
      _filterOutOfStock = false;
      _priceRange = RangeValues(0, _maxCollectionPrice);
      _sortOption = _SortOption.mostRelevant;
    });
  }

  void _openFilterSheet() {
    bool tempInStock = _filterInStock;
    bool tempOutOfStock = _filterOutOfStock;
    RangeValues tempPrice = _priceRange;
    bool availabilityExpanded = true;
    bool priceExpanded = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _brandBlack,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetCtx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 12),

                    // ==================== AVAILABILITY ====================
                    InkWell(
                      onTap: () => setSheetState(
                            () => availabilityExpanded = !availabilityExpanded,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Availability',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Icon(
                              availabilityExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (availabilityExpanded) ...[
                      CheckboxListTile(
                        value: tempInStock,
                        onChanged: (val) =>
                            setSheetState(() => tempInStock = val ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: _brandOrange,
                        title: Text(
                          'In stock ($_inStockCount)',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      CheckboxListTile(
                        value: tempOutOfStock,
                        onChanged: (val) =>
                            setSheetState(() => tempOutOfStock = val ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: _brandOrange,
                        title: Text(
                          'Out of stock ($_outOfStockCount)',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],

                    const Divider(height: 24),

                    // ==================== PRICE ====================
                    InkWell(
                      onTap: () => setSheetState(
                            () => priceExpanded = !priceExpanded,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Price',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Icon(
                              priceExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (priceExpanded) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '₹${tempPrice.start.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '₹${tempPrice.end.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(sheetCtx).copyWith(
                          activeTrackColor: _sliderBlue,
                          inactiveTrackColor: const Color(0xFFD1D5DB),
                          thumbColor: _sliderBlue,
                          overlayColor: _sliderBlue.withValues(alpha: 0.15),
                        ),
                        child: RangeSlider(
                          values: tempPrice,
                          min: 0,
                          max: _maxCollectionPrice,
                          onChanged: (values) {
                            setSheetState(() => tempPrice = values);
                          },
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // ==================== ACTION BUTTONS ====================
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.black87,
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              setSheetState(() {
                                tempInStock = false;
                                tempOutOfStock = false;
                                tempPrice = RangeValues(0, _maxCollectionPrice);
                              });
                            },
                            child: const Text(
                              'Clear All',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _brandOrange,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              setState(() {
                                _filterInStock = tempInStock;
                                _filterOutOfStock = tempOutOfStock;
                                _priceRange = tempPrice;
                              });
                              Navigator.pop(sheetCtx);
                            },
                            child: const Text(
                              'Apply',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = _filteredAndSortedProducts;
    final currentSort = _safeSortOption;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: Text(
          widget.collectionTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartPage()),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: _brandOrange),
      )
          : _error != null
          ? RefreshIndicator(
        color: _brandOrange,
        onRefresh: () => _loadProducts(isRefresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 160),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _brandOrange,
                    ),
                    onPressed: _loadProducts,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],
        ),
      )
          : Column(
        children: [
          // ==================== FILTER & SORT BAR ====================
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: _borderLight),
                bottom: BorderSide(color: _borderLight),
              ),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: _openFilterSheet,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _activeFilterCount > 0
                            ? _brandOrange
                            : const Color(0xFFD1D5DB),
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune,
                          size: 18,
                          color: _activeFilterCount > 0
                              ? _brandOrange
                              : Colors.black87,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _activeFilterCount > 0
                              ? 'Filter ($_activeFilterCount)'
                              : 'Filter',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _activeFilterCount > 0
                                ? _brandOrange
                                : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Sort by: ',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.black54,
                  ),
                ),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<_SortOption>(
                      value: currentSort,
                      isExpanded: true,
                      isDense: true,
                      menuMaxHeight: 320,
                      icon: const Icon(
                        Icons.keyboard_arrow_down,
                        size: 20,
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _brandBlack,
                      ),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _sortOption = val);
                        }
                      },
                      items: _SortOption.values.map((opt) {
                        return DropdownMenuItem<_SortOption>(
                          value: opt,
                          child: Text(
                            _sortLabel(opt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ==================== PRODUCT GRID ====================
          Expanded(
            child: RefreshIndicator(
              color: _brandOrange,
              onRefresh: () => _loadProducts(isRefresh: true),
              child: products.isEmpty
                  ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 160),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'No products match your selected filters.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _resetFilters,
                          child: const Text('Reset Filters'),
                        ),
                      ],
                    ),
                  ),
                ],
              )
                  : GridView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                itemCount: products.length,
                gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.56,
                ),
                itemBuilder: (context, index) {
                  return _buildProductCard(products[index]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(JsonMap product) {
    final id = product['id']?.toString() ?? '';
    final title = product['title']?.toString() ?? 'Product';
    final imgUrl = product['featuredImage']?['url']?.toString();
    final priceMap = product['priceRange']?['minVariantPrice'];
    final amount = priceMap?['amount']?.toString() ?? '0';
    final currency = priceMap?['currencyCode']?.toString() ?? 'INR';
    final inStock = _isProductInStock(product);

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
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: imgUrl != null && imgUrl.isNotEmpty
                        ? Image.network(imgUrl, fit: BoxFit.contain)
                        : const Center(
                      child: Icon(Icons.inventory_2_outlined, size: 42),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: ListenableBuilder(
                      listenable: WishlistManager.instance,
                      builder: (context, _) {
                        final isFav =
                        WishlistManager.instance.isWishlisted(id);
                        return GestureDetector(
                          onTap: () =>
                              WishlistManager.instance.toggleWishlist(product),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x1F000000),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              isFav ? Icons.favorite : Icons.favorite_border,
                              size: 18,
                              color: isFav ? Colors.red : Colors.black54,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${currency == 'INR' ? '₹' : '$currency '}${(double.tryParse(amount.toString()) ?? 0).toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              inStock ? 'In stock' : 'Out of stock',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: inStock ? const Color(0xFF16A34A) : Colors.red,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                  inStock ? _brandOrange : Colors.grey.shade400,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: inStock
                    ? () {
                  CartManager.instance.addProduct(product);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CartPage()),
                  );
                }
                    : null,
                icon: const Icon(Icons.add_shopping_cart, size: 16),
                label: Text(
                  inStock ? 'Add to Cart' : 'Sold Out',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}