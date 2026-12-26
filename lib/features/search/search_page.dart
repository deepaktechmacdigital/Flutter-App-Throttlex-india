import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';
import '../cart/cart_manager.dart';
import '../cart/cart_page.dart';
import '../collections/collection_page.dart';
import '../wishlist/wishlist_manager.dart';
import '../products/product_detail_page.dart';

const Color _brandOrange = Color(0xFFFF5A1F);
const Color _brandBlack = Color(0xFF111111);
const Color _surfaceSoft = Color(0xFFF6F7F9);
const Color _borderLight = Color(0xFFE6E8EC);

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _suggestionDebounce;

  JsonList _results = [];
  JsonList _showcaseProducts = [];
  JsonList _collections = [];
  List<String> _suggestions = [];

  bool _isLoadingResults = false;
  bool _isLoadingSuggestions = false;
  bool _isLoadingShowcase = true;
  bool _isLoadingCollections = true;
  bool _hasSubmittedSearch = false;
  String? _error;

  // Section 1: 2-Row Horizontal Top Picks Chips
  final List<String> _topPicksRow1 = [
    'Chain and Sprocket Kit',
    'Chain Maintenance',
    'Jawa Kits',
  ];

  final List<String> _topPicksRow2 = [
    'Chain Cleaner',
    'Chain Lube',
    'Hero Kits',
  ];

  // Section 2: Popular searches (Shopify collections with matching collection images)
  final JsonList _popularSearches = [
    {
      'title': 'Enfield Kits',
      'handle': 'enfield-kits',
      'query': 'Enfield Kits',
      'tint': Color(0xFFF4F5F7),
      'accent': Color(0xFF111111),
    },
    {
      'title': 'Bajaj Kits',
      'handle': 'bajaj-kits',
      'query': 'Bajaj Kits',
      'tint': Color(0xFFFFF3EC),
      'accent': Color(0xFFFF5A1F),
    },
    {
      'title': 'Yamaha Kits',
      'handle': 'yamaha-kits',
      'query': 'Yamaha Kits',
      'tint': Color(0xFFF1F4F9),
      'accent': Color(0xFF1D4ED8),
    },
    {
      'title': 'KTM Kits',
      'handle': 'ktm-kits',
      'query': 'KTM Kits',
      'tint': Color(0xFFFFF4EB),
      'accent': Color(0xFFEA580C),
    },
    {
      'title': 'Dominar',
      'handle': 'dominar',
      'query': 'Dominar',
      'tint': Color(0xFFF2F6F4),
      'accent': Color(0xFF0F766E),
    },
    {
      'title': 'Pulsar',
      'handle': 'pulsar',
      'query': 'Pulsar',
      'tint': Color(0xFFF6F4FA),
      'accent': Color(0xFF4338CA),
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadCollections();
    _loadShowcaseProducts();
  }

  @override
  void dispose() {
    _suggestionDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCollections() async {
    try {
      final cols = await ShopifyService.getCollections();
      if (!mounted) return;
      setState(() {
        _collections = cols;
        _isLoadingCollections = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCollections = false);
    }
  }

  Future<void> _loadShowcaseProducts() async {
    try {
      JsonList products = await ShopifyService.searchProducts(searchText: 'a');
      if (products.isEmpty) {
        products = await ShopifyService.searchProducts(searchText: 'rope');
      }
      if (!mounted) return;
      setState(() {
        _showcaseProducts = products;
        _isLoadingShowcase = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingShowcase = false);
    }
  }

  Future<void> _refresh() async {
    await _loadCollections();
    if (_hasSubmittedSearch && _controller.text.trim().isNotEmpty) {
      await _performSearch(_controller.text, isRefresh: true);
    } else {
      await _loadShowcaseProducts();
    }
  }

  String? _imageAt(int index) {
    if (_showcaseProducts.isEmpty) return null;
    final product = _showcaseProducts[index % _showcaseProducts.length];
    final url = product['featuredImage']?['url']?.toString();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  JsonMap? _findMatchingCollection(String title, String handle) {
    final normalizedHandle = handle.trim().toLowerCase();
    final normalizedTitle = title.trim().toLowerCase();

    for (final col in _collections) {
      final colHandle = (col['handle']?.toString() ?? '').trim().toLowerCase();
      if (normalizedHandle.isNotEmpty && colHandle == normalizedHandle) {
        return col;
      }
    }

    for (final col in _collections) {
      final colTitle = (col['title']?.toString() ?? '').trim().toLowerCase();
      if (normalizedTitle.isNotEmpty &&
          (colTitle == normalizedTitle || colTitle.contains(normalizedTitle))) {
        return col;
      }
    }

    return null;
  }

  String? _collectionImageFor(String title, String handle) {
    final matched = _findMatchingCollection(title, handle);
    final url = matched?['image']?['url']?.toString();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  void _openCollection(String handle, String title) {
    if (handle.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionPage(
          collectionHandle: handle,
          collectionTitle: title,
        ),
      ),
    );
  }

  void _onPopularCollectionTap(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? '';
    final handle = item['handle']?.toString() ?? '';
    final query = item['query']?.toString() ?? title;
    final matched = _findMatchingCollection(title, handle);
    final resolvedHandle = matched?['handle']?.toString() ?? handle;
    final resolvedTitle = matched?['title']?.toString() ?? title;

    if (resolvedHandle.isNotEmpty) {
      _openCollection(resolvedHandle, resolvedTitle);
    } else if (query.isNotEmpty) {
      _applyQuickSearch(query);
    }
  }

  List<String> _buildLocalSuggestions(String query) {
    final q = query.toLowerCase();
    final Set<String> pool = {
      ..._topPicksRow1,
      ..._topPicksRow2,
      for (final item in _popularSearches) item['title'].toString(),
      for (final p in _showcaseProducts)
        if ((p['title']?.toString() ?? '').isNotEmpty) p['title'].toString(),
    };

    final startsWithMatches = <String>[];
    final containsMatches = <String>[];

    for (final text in pool) {
      final lower = text.toLowerCase();
      if (lower.startsWith(q)) {
        startsWithMatches.add(text);
      } else if (lower.contains(q)) {
        containsMatches.add(text);
      }
    }

    return [...startsWithMatches, ...containsMatches].take(6).toList();
  }

  void _onSearchChanged(String value) {
    _suggestionDebounce?.cancel();
    final query = value.trim();

    if (query.isEmpty) {
      setState(() {
        _suggestions = [];
        _results = [];
        _error = null;
        _isLoadingResults = false;
        _isLoadingSuggestions = false;
        _hasSubmittedSearch = false;
      });
      return;
    }

    final instantLocal = _buildLocalSuggestions(query);
    setState(() {
      _hasSubmittedSearch = false;
      _error = null;
      _suggestions = instantLocal;
      _isLoadingSuggestions = true;
    });

    _suggestionDebounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final products = await ShopifyService.searchProducts(searchText: query);
        if (!mounted || _controller.text.trim() != query) return;

        final merged = <String>{
          ...instantLocal,
          for (final p in products)
            if ((p['title']?.toString() ?? '').isNotEmpty)
              p['title'].toString(),
        };

        setState(() {
          _suggestions = merged.take(6).toList();
          _isLoadingSuggestions = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _isLoadingSuggestions = false);
      }
    });
  }

  void _fillSuggestionOnly(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: text.length),
    );
    _focusNode.requestFocus();
    _onSearchChanged(text);
  }

  void _applyQuickSearch(String keyword) {
    _controller.text = keyword;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: keyword.length),
    );
    _performSearch(keyword);
  }

  Future<void> _performSearch(String text, {bool isRefresh = false}) async {
    final query = text.trim();
    if (query.isEmpty) return;

    _suggestionDebounce?.cancel();
    _focusNode.unfocus();

    if (!isRefresh) {
      setState(() {
        _isLoadingResults = true;
        _isLoadingSuggestions = false;
        _error = null;
        _hasSubmittedSearch = true;
      });
    }

    try {
      final products = await ShopifyService.searchProducts(searchText: query);
      if (!mounted) return;
      setState(() {
        _results = products;
        _error = null;
        _isLoadingResults = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoadingResults = false;
      });
    }
  }

  void _addToCartWithSnack(JsonMap product) {
    CartManager.instance.addProduct(product);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Product added to cart'),
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: 'VIEW CART',
          textColor: Colors.amberAccent,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CartPage()),
            );
          },
        ),
      ),
    );
  }

  String _formatPrice(JsonMap product) {
    final raw =
        product['priceRange']?['minVariantPrice']?['amount']?.toString() ?? '0';
    final currency = product['priceRange']?['minVariantPrice']?['currencyCode']
        ?.toString() ??
        'INR';
    final value = double.tryParse(raw) ?? 0;
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    return '$symbol${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          onSubmitted: _performSearch,
          style: const TextStyle(fontSize: 15, color: Colors.black87),
          decoration: InputDecoration(
            hintText: 'Search for Ropes, Arborist, Climbing, Gear...',
            hintStyle: const TextStyle(color: Color(0xFF7B8794), fontSize: 15),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            suffixIcon: _controller.text.isNotEmpty
                ? IconButton(
              icon: const Icon(
                Icons.cancel_outlined,
                size: 22,
                color: Colors.black87,
              ),
              onPressed: () {
                _controller.clear();
                _onSearchChanged('');
                _focusNode.requestFocus();
              },
            )
                : null,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFEEEEEE)),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoadingResults) {
      return const Center(
        child: CircularProgressIndicator(color: _brandOrange),
      );
    }

    if (_error != null) {
      return RefreshIndicator(
        color: _brandOrange,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 160),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Search error:\n$_error',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!_hasSubmittedSearch) {
      return _buildDiscoveryFeed();
    }

    if (_results.isEmpty) {
      return RefreshIndicator(
        color: _brandOrange,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 180),
            Center(
              child: Text(
                '"${_controller.text.trim()}" No product found for this.',
                style: const TextStyle(color: Colors.black54, fontSize: 15),
              ),
            ),
          ],
        ),
      );
    }

    return _buildSearchResultsGrid();
  }

  Widget _buildSuggestionsSection() {
    final query = _controller.text.trim();
    if (query.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isLoadingSuggestions && _suggestions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _brandOrange,
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _suggestions.length,
            separatorBuilder: (_, __) => const Divider(
              height: 1,
              indent: 16,
              endIndent: 16,
              color: Color(0xFFF1F1F1),
            ),
            itemBuilder: (context, index) {
              final suggestion = _suggestions[index];
              return InkWell(
                onTap: () => _applyQuickSearch(suggestion),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search,
                        size: 20,
                        color: Color(0xFF9CA3AF),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _buildHighlightedSuggestion(suggestion, query),
                      ),
                      InkWell(
                        onTap: () => _fillSuggestionOnly(suggestion),
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.north_west,
                            size: 19,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        if (_suggestions.isNotEmpty)
          const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
      ],
    );
  }

  Widget _buildHighlightedSuggestion(String text, String query) {
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final matchIndex = lowerText.indexOf(lowerQuery);

    if (matchIndex < 0) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Color(0xFF1F2937),
        ),
      );
    }

    final before = text.substring(0, matchIndex);
    final matched = text.substring(matchIndex, matchIndex + query.length);
    final after = text.substring(matchIndex + query.length);

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1F2937),
        ),
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(
            text: matched,
            style: const TextStyle(
              fontWeight: FontWeight.w400,
              color: Color(0xFF9CA3AF),
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }

  Widget _buildDiscoveryFeed() {
    final bool isTyping = _controller.text.trim().isNotEmpty;

    return RefreshIndicator(
      color: _brandOrange,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (isTyping) _buildSuggestionsSection(),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Top Picks for your Gear',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Color(0xFF222222),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: _topPicksRow1
                      .map((label) => _buildPickChip(label))
                      .toList(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: _topPicksRow2
                      .map((label) => _buildPickChip(label))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: _brandOrange,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Popular searches',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _brandBlack,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildCollectionPopularGrid(items: _popularSearches),
          ),
          const SizedBox(height: 24),
          if (_isLoadingShowcase)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: _brandOrange),
              ),
            )
          else if (_showcaseProducts.isNotEmpty) ...[
            SizedBox(
              height: 315,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount:
                _showcaseProducts.length > 8 ? 8 : _showcaseProducts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  return SizedBox(
                    width: 164,
                    child: _buildReferenceProductCard(_showcaseProducts[index]),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildExploreMorePill(),
            ),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildPickChip(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        onTap: () => _applyQuickSearch(label),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE6E6E6)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0D000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF333333),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionPopularGrid({required JsonList items}) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        final title = item['title']?.toString() ?? '';
        final handle = item['handle']?.toString() ?? '';
        final imgUrl = _collectionImageFor(title, handle);

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => _onPopularCollectionTap(item),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderLight),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFA),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: _isLoadingCollections
                          ? const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _brandOrange,
                          ),
                        ),
                      )
                          : imgUrl != null
                          ? Image.network(
                        imgUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.two_wheeler,
                          color: _brandOrange,
                          size: 24,
                        ),
                      )
                          : const Icon(
                        Icons.two_wheeler,
                        color: _brandOrange,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _brandBlack,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReferenceProductCard(JsonMap product) {
    final productId = product['id']?.toString() ?? '';
    final title = product['title']?.toString() ?? '';
    final imageUrl = product['featuredImage']?['url']?.toString();
    final available = product['availableForSale'] == true;
    final priceText = _formatPrice(product);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailPage(product: product),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 168,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  height: 154,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEAEAEA)),
                  ),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.image_not_supported_outlined,
                      size: 40,
                      color: Colors.grey,
                    ),
                  )
                      : const Icon(
                    Icons.image_not_supported_outlined,
                    size: 40,
                    color: Colors.grey,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: ListenableBuilder(
                    listenable: WishlistManager.instance,
                    builder: (context, _) {
                      final isFav =
                      WishlistManager.instance.isWishlisted(productId);
                      return InkWell(
                        onTap: () =>
                            WishlistManager.instance.toggleWishlist(product),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isFav ? Icons.favorite : Icons.favorite_border,
                            color: isFav ? Colors.red : Colors.black54,
                            size: 18,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: 8,
                  bottom: 20,
                  child: Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFEEEEEE)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, size: 13, color: Color(0xFFFFB800)),
                        SizedBox(width: 3),
                        Text(
                          '4.8',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 4,
                  child: InkWell(
                    onTap:
                    available ? () => _addToCartWithSnack(product) : null,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 82,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                          available ? _brandOrange : Colors.grey.shade400,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: available
                                  ? _brandOrange
                                  : Colors.grey.shade400,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(9),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'ADD',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              available ? 'In stock' : 'Sold out',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: available ? _brandOrange : Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w500,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              available ? 'Ready to ship' : 'Out of stock',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF4B5563),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                priceText,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.black,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Best Price',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Icon(Icons.timer_outlined, size: 14, color: Colors.black87),
              SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Fast Dispatch',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExploreMorePill() {
    final thumbCount =
    _showcaseProducts.length >= 3 ? 3 : _showcaseProducts.length;
    return InkWell(
      onTap: () => _applyQuickSearch('a'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < thumbCount; i++)
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: _imageAt(i) != null
                    ? Image.network(_imageAt(i)!, fit: BoxFit.contain)
                    : const Icon(Icons.inventory_2, size: 14),
              ),
            const SizedBox(width: 6),
            const Text(
              'Explore more',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F2937),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: Color(0xFF1F2937),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultsGrid() {
    return RefreshIndicator(
      color: _brandOrange,
      onRefresh: _refresh,
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        itemCount: _results.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          childAspectRatio: 0.52,
        ),
        itemBuilder: (context, index) {
          return _buildReferenceProductCard(_results[index]);
        },
      ),
    );
  }
}