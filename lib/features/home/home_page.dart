import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/in_app_update_service.dart';
import '../../services/shopify_service.dart';
import '../auth/auth_manager.dart';
import '../collections/collection_page.dart';
import '../cart/cart_manager.dart';
import '../cart/cart_page.dart';
import '../account/account_page.dart';
import '../wishlist/wishlist_manager.dart';
import '../wishlist/wishlist_page.dart';
import '../search/search_page.dart';
import 'banner_slider.dart';
import '../products/product_detail_page.dart';


const Color brandOrange = Color(0xFFFF4D00);
const Color brandBlack = Color(0xFF111111);
const Color _surfaceBg = Color(0xFFF6F7F9);
const Color _borderLight = Color(0xFFE6E8EC);
const String _kThrottleXLogoAsset =
    'assets/images/new_throttlex_logo-bg-remove.png';
const String _kXLogoAsset = 'assets/images/logo-black.png';

enum _SocialPlatform { x, instagram, youtube, facebook }

class _HomeDataCache {
  static int _generation = 0;
  static final Map<String, JsonList> _lists = {};
  static final Map<String, Future<JsonList>> _inflight = {};

  static void invalidate() {
    _generation++;
    _lists.clear();
    _inflight.clear();
  }

  static JsonList? peekCollections() => _lists['${_generation}_collections'];

  static JsonList? peekProducts(int first) =>
      _lists['${_generation}_products_$first'];

  static JsonList? peekCollectionProducts(String handle, int first) =>
      _lists['${_generation}_col_${handle}_$first'];

  static Future<JsonList> getCollections({bool forceRefresh = false}) {
    return _fetch('collections', forceRefresh, ShopifyService.getCollections);
  }

  static Future<JsonList> getProducts({
    required int first,
    bool forceRefresh = false,
  }) {
    return _fetch(
      'products_$first',
      forceRefresh,
          () => ShopifyService.getProducts(first: first),
    );
  }

  static Future<JsonList> getCollectionProducts({
    required String handle,
    required int first,
    bool forceRefresh = false,
  }) {
    return _fetch(
      'col_${handle}_$first',
      forceRefresh,
          () => ShopifyService.getCollectionProducts(handle: handle, first: first),
    );
  }

  static Future<JsonList> _fetch(
      String key,
      bool forceRefresh,
      Future<List<dynamic>> Function() loader,
      ) {
    final scopedKey = '${_generation}_$key';
    if (!forceRefresh && _lists.containsKey(scopedKey)) {
      return Future.value(_lists[scopedKey]!);
    }
    if (!forceRefresh && _inflight.containsKey(scopedKey)) {
      return _inflight[scopedKey]!;
    }

    final future = loader().then((raw) {
      _inflight.remove(scopedKey);
      final data = raw
          .whereType()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (data.isNotEmpty) {
        _lists[scopedKey] = data;
      }
      return data;
    }).catchError((Object err) {
      _inflight.remove(scopedKey);
      throw err;
    });

    _inflight[scopedKey] = future;
    return future;
  }
}

String _resolveShopifyPolicyKey(String title, String rawUrl) {
  final combined = '${title.toLowerCase()} ${rawUrl.toLowerCase()}';
  if (combined.contains('cookie')) return 'cookiesPage';
  if (combined.contains('privacy')) return 'privacyPolicy';
  if (combined.contains('refund') || combined.contains('return')) {
    return 'refundPolicy';
  }
  if (combined.contains('shipping') ||
      combined.contains('shipment') ||
      combined.contains('delivery')) {
    return 'shippingPolicy';
  }
  if (combined.contains('terms')) return 'termsOfService';
  return 'privacyPolicy';
}

String _stripPolicyHtml(String input) {
  return input
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'</h[1-6]>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

String _formatMoney(dynamic product) {
  final rawAmount =
      product?['priceRange']?['minVariantPrice']?['amount']?.toString() ??
          '0.00';
  final currency =
      product?['priceRange']?['minVariantPrice']?['currencyCode']?.toString() ??
          'INR';
  final parsed = double.tryParse(rawAmount) ?? 0;
  final symbol = currency == 'INR' ? '₹' : '$currency ';
  return '$symbol${parsed.toStringAsFixed(2)}';
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  int _refreshTick = 0;

  Future<void> _onRefreshHome() async {
    _HomeDataCache.invalidate();
    setState(() {
      _refreshTick++;
    });
    await Future.delayed(const Duration(milliseconds: 450));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      InAppUpdateService.checkForUpdate(forceImmediate: false);
    });
  }

  void _openViewAllProducts({
    required String title,
    String? collectionHandle,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _CatalogExplorerPage(
          title: title,
          initialTab: 0,
          collectionHandle: collectionHandle,
        ),
      ),
    );
  }

  void _openViewAllCollections({String title = 'All Collections'}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _CatalogExplorerPage(
          title: title,
          initialTab: 1,
        ),
      ),
    );
  }

  void _handleDrawerItemTap(JsonMap item) {
    Navigator.pop(context);
    final title = item['title']?.toString().trim().isNotEmpty == true
        ? item['title'].toString().trim()
        : 'Policy';
    final rawUrl = item['url']?.toString() ?? '';
    final lowerUrl = rawUrl.toLowerCase();
    final lowerTitle = title.toLowerCase();

    if (lowerUrl.contains('/policies/') || lowerTitle.contains('policy')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _PolicyDetailPage(
            title: title,
            policyKey: _resolveShopifyPolicyKey(title, rawUrl),
          ),
        ),
      );
      return;
    }

    if (rawUrl.isEmpty) return;
    final uri = Uri.tryParse(rawUrl);
    final segments = uri?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];

    String handle = '';
    final colIndex = segments.indexOf('collections');
    if (colIndex != -1 && colIndex + 1 < segments.length) {
      handle = segments[colIndex + 1];
    } else if (segments.isNotEmpty) {
      handle = segments.last;
    }

    if (handle.isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _PolicyDetailPage(
            title: title,
            policyKey: _resolveShopifyPolicyKey(title, rawUrl),
          ),
        ),
      );
      return;
    }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceBg,
      drawer: _ThrottleXDrawer(
        menuHandle: 'main-menu',
        policyMenuHandle: 'policy',
        onSelectItem: _handleDrawerItemTap,
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        titleSpacing: 0,
        leadingWidth: 42,
        title: GestureDetector(
          onTap: () {
            setState(() => _selectedIndex = 0);
            _onRefreshHome();
          },
          child: Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              _kThrottleXLogoAsset,
              width: 64,
              fit: BoxFit.contain,
            ),
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: WishlistManager.instance,
            builder: (context, _) {
              final count = WishlistManager.instance.totalCount;
              return IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        backgroundColor: _surfaceBg,
                        appBar: AppBar(
                          backgroundColor: Colors.white,
                          surfaceTintColor: Colors.white,
                          elevation: 0.5,
                          iconTheme: const IconThemeData(color: brandBlack),
                          title: const Text(
                            'Wishlist',
                            style: TextStyle(
                              color: brandBlack,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        body: const WishlistPage(),
                      ),
                    ),
                  );
                },
                icon: Badge(
                  isLabelVisible: count > 0,
                  backgroundColor: brandOrange,
                  textColor: Colors.white,
                  label: Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Icon(Icons.favorite_border, color: brandBlack),
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: CartManager.instance,
            builder: (context, _) {
              final count = CartManager.instance.totalCount;
              return IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CartPage()),
                  );
                },
                icon: Badge(
                  isLabelVisible: count > 0,
                  backgroundColor: brandOrange,
                  textColor: Colors.white,
                  label: Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    color: brandBlack,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          RefreshIndicator(
            color: brandOrange,
            onRefresh: _onRefreshHome,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              cacheExtent: 2600,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                const _AnnouncementBar(),
                const _SearchBar(),
                KeyedSubtree(
                  key: ValueKey('top_cat_$_refreshTick'),
                  child: const _TopCategorySection(),
                ),
                KeyedSubtree(
                  key: ValueKey('banner_$_refreshTick'),
                  child: const BannerSlider(),
                ),
                const _QuickGearStrip(),
                _SectionHeader(
                  title: 'PRODUCT OF THE DAY',
                  subtitle: 'Daily rider spotlight from ThrottleX',
                  onViewAll: () => _openViewAllProducts(
                    title: 'All Rider Gear',
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('potd_$_refreshTick'),
                  child: const _ProductOfTheDaySection(),
                ),
                _SectionHeader(
                  title: 'SHOP BY CATEGORY',
                  subtitle: 'Machine-specific kits & collections',
                  onViewAll: () => _openViewAllCollections(
                    title: 'All Categories & Collections',
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('cat_$_refreshTick'),
                  child: const _CategorySection(),
                ),
                KeyedSubtree(
                  key: ValueKey('special_banner_$_refreshTick'),
                  child: const _SpecialOfferBanner(),
                ),
                _SectionHeader(
                  title: 'SEASONAL & FEATURED EDIT',
                  subtitle: 'Curated drops & riding essentials',
                  onViewAll: () => _openViewAllProducts(
                    title: 'Featured & Seasonal Gear',
                    collectionHandle: 'winter-sale',
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('winter_$_refreshTick'),
                  child: const _WinterSaleFeaturedSection(),
                ),
                _SectionHeader(
                  title: 'TRENDING UPGRADES',
                  subtitle: 'Popular parts & maintenance gear',
                  onViewAll: () => _openViewAllProducts(
                    title: 'All Trending Upgrades',
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('prod_$_refreshTick'),
                  child: const _ProductSection(),
                ),
                _SectionHeader(
                  title: 'SHOP BY BIKE BRAND',
                  subtitle: 'Direct fit upgrades by motorcycle line',
                  onViewAll: () => _openViewAllCollections(
                    title: 'All Bike Brands',
                  ),
                ),
                const _BrandSection(),
                _SectionHeader(
                  title: 'NEW ARRIVALS',
                  subtitle: 'Latest additions to the ThrottleX catalog',
                  onViewAll: () => _openViewAllProducts(
                    title: 'All New Arrivals',
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey('new_arr_$_refreshTick'),
                  child: const _NewArrivalsComboSection(),
                ),
                const _TrustSection(),
                const _StoreFooter(),
              ],
            ),
          ),
          KeyedSubtree(
            key: ValueKey('categories_tab_$_refreshTick'),
            child: const _SafeCategoriesTab(),
          ),
          const CollectionPage(
            collectionHandle: 'chain-maintenance',
            collectionTitle: 'New Arrival',
          ),
          const AccountPage(),
        ],
      ),
      bottomNavigationBar: _BottomNavigation(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class _SafeCategoriesTab extends StatefulWidget {
  const _SafeCategoriesTab();

  @override
  State<_SafeCategoriesTab> createState() => _SafeCategoriesTabState();
}

class _SafeCategoriesTabState extends State<_SafeCategoriesTab>
    with AutomaticKeepAliveClientMixin {
  late Future<List> _collectionsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = _HomeDataCache.getCollections();
  }

  Future<void> _refresh() async {
    final future = _HomeDataCache.getCollections(forceRefresh: true);
    setState(() {
      _collectionsFuture = future;
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _HomeDataCache.peekCollections();
    return FutureBuilder<List>(
      future: _collectionsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return RefreshIndicator(
            color: brandOrange,
            onRefresh: _refresh,
            child: GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: 6,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.9,
              ),
              itemBuilder: (_, __) => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderLight),
                ),
                child: const Column(
                  children: [
                    Expanded(
                      child: _ShimmerBox(height: double.infinity, radius: 10),
                    ),
                    SizedBox(height: 10),
                    _ShimmerBox(width: 100, height: 13, radius: 4),
                    SizedBox(height: 6),
                    _ShimmerBox(width: 24, height: 2, radius: 1),
                  ],
                ),
              ),
            ),
          );
        }

        final collections = snapshot.data ?? const [];
        if (collections.isEmpty) {
          return RefreshIndicator(
            color: brandOrange,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 180),
                Center(
                  child: Text(
                    'No categories found',
                    style: TextStyle(color: Colors.black54, fontSize: 14),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          color: brandOrange,
          onRefresh: _refresh,
          child: GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            itemCount: collections.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              final collection = collections[index];
              final title = collection['title']?.toString() ?? 'Collection';
              final handle = collection['handle']?.toString() ?? '';
              final imageUrl = collection['image']?['url']?.toString();

              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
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
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderLight),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.two_wheeler,
                            color: brandOrange,
                            size: 48,
                          ),
                        )
                            : const Icon(
                          Icons.two_wheeler,
                          color: brandOrange,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: brandBlack,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(width: 24, height: 2, color: brandOrange),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _AnnouncementBar extends StatefulWidget {
  const _AnnouncementBar();

  @override
  State<_AnnouncementBar> createState() => _AnnouncementBarState();
}

class _AnnouncementBarState extends State<_AnnouncementBar> {
  final ScrollController _scrollController = ScrollController();
  Timer? _marqueeTimer;

  static const _announcements = [
    {
      'text': 'PAN-INDIA FAST DISPATCH ON ALL BIKE KITS',
      'handle': 'chain-and-sprocket-kit',
      'title': 'Chain & Sprocket Kits',
    },
    {
      'text': 'SMOOTH DRIVE LINE — CHAIN LUBE & CLEANER',
      'handle': 'chain-lube',
      'title': 'Chain Lube',
    },
    {
      'text': 'UPGRADES FOR DOMINAR, PULSAR, KTM & ENFIELD',
      'handle': 'dominar',
      'title': 'Dominar',
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startMarquee());
  }

  void _startMarquee() {
    _marqueeTimer?.cancel();
    _marqueeTimer = Timer.periodic(const Duration(milliseconds: 28), (_) {
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (maxExtent <= 0) return;
      final nextOffset = _scrollController.offset + 1.1;
      if (nextOffset >= maxExtent / 2) {
        _scrollController.jumpTo(0);
      } else {
        _scrollController.jumpTo(nextOffset);
      }
    });
  }

  @override
  void dispose() {
    _marqueeTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildMarqueeSet() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: _announcements.map((item) {
        return InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CollectionPage(
                  collectionHandle: item['handle'].toString(),
                  collectionTitle: item['title'].toString(),
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item['text'].toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 20),
                const Text(
                  '•',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      width: double.infinity,
      color: brandOrange,
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            _buildMarqueeSet(),
            _buildMarqueeSet(),
            _buildMarqueeSet(),
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatefulWidget {
  const _SearchBar();

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  static const String _prefix = 'Search for ';
  static const List<String> _rotatingItems = [
    'chain and sprocket kits...',
    'chain lube & chain cleaner...',
    'Dominar, Pulsar, KTM & Enfield parts...',
    'bike maintenance & accessories...',
  ];

  Timer? _typeTimer;
  int _phraseIndex = 0;
  int _charCount = 1;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _scheduleNextTick(const Duration(milliseconds: 65));
  }

  void _scheduleNextTick(Duration delay) {
    _typeTimer?.cancel();
    _typeTimer = Timer(delay, _onTypeTick);
  }

  void _onTypeTick() {
    if (!mounted) return;
    final currentPhrase = _rotatingItems[_phraseIndex];

    if (!_isDeleting) {
      if (_charCount < currentPhrase.length) {
        setState(() => _charCount++);
        _scheduleNextTick(const Duration(milliseconds: 55));
      } else {
        _isDeleting = true;
        _scheduleNextTick(const Duration(milliseconds: 1300));
      }
    } else {
      if (_charCount > 1) {
        setState(() => _charCount--);
        _scheduleNextTick(const Duration(milliseconds: 30));
      } else {
        _isDeleting = false;
        _phraseIndex = (_phraseIndex + 1) % _rotatingItems.length;
        _charCount = 1;
        setState(() {});
        _scheduleNextTick(const Duration(milliseconds: 70));
      }
    }
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fullPhrase = _rotatingItems[_phraseIndex];
    final safeCount = _charCount.clamp(1, fullPhrase.length);
    final dynamicPart = fullPhrase.substring(0, safeCount);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SearchPage()),
          );
        },
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderLight),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, color: brandBlack, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  text: TextSpan(
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      const TextSpan(text: _prefix),
                      TextSpan(text: dynamicPart),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickGearStrip extends StatelessWidget {
  const _QuickGearStrip();

  static final _quickItems = [
    {
      'label': 'Chain Kits',
      'icon': Icons.settings_suggest_outlined,
      'handle': 'chain-and-sprocket-kit',
    },
    {
      'label': 'Chain Lube',
      'icon': Icons.water_drop_outlined,
      'handle': 'chain-lube',
    },
    {
      'label': 'Cleaner',
      'icon': Icons.cleaning_services_outlined,
      'handle': 'chain-cleaner',
    },
    {
      'label': 'All Gear',
      'icon': Icons.grid_view_rounded,
      'handle': 'enfield-kits',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderLight),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: _quickItems.map((item) {
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CollectionPage(
                    collectionHandle: item['handle'].toString(),
                    collectionTitle: item['label'].toString(),
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      item['icon'] as IconData,
                      color: brandOrange,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item['label'].toString(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: brandBlack,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SpecialOfferBanner extends StatefulWidget {
  const _SpecialOfferBanner();

  @override
  State<_SpecialOfferBanner> createState() => _SpecialOfferBannerState();
}

class _SpecialOfferBannerState extends State<_SpecialOfferBanner>
    with AutomaticKeepAliveClientMixin {
  late Future<String?> _bannerImageFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _bannerImageFuture = _loadBannerImage();
  }

  Future<String?> _loadBannerImage() async {
    try {
      final cols = await _HomeDataCache.getCollections();
      for (final c in cols) {
        final url = c['image']?['url']?.toString() ?? '';
        if (url.isNotEmpty) return url;
      }
    } catch (_) {}

    try {
      final prods = await _HomeDataCache.getProducts(first: 6);
      for (final p in prods) {
        final url = p['featuredImage']?['url']?.toString() ?? '';
        if (url.isNotEmpty) return url;
      }
    } catch (_) {}

    return null;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<String?>(
      future: _bannerImageFuture,
      builder: (context, snapshot) {
        final imgUrl = snapshot.data;

        return Container(
          margin: const EdgeInsets.fromLTRB(14, 18, 14, 4),
          height: 152,
          width: double.infinity,
          decoration: BoxDecoration(
            color: brandBlack,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CollectionPage(
                    collectionHandle: 'chain-and-sprocket-kit',
                    collectionTitle: 'Special Offer — Rider Kits',
                  ),
                ),
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imgUrl != null && imgUrl.isNotEmpty)
                  Image.network(
                    imgUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xE6111111),
                        Color(0x99111111),
                        Color(0x33111111),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: brandOrange,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'SPECIAL OFFER',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Upgrade Your Ride & Save More',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Explore performance kits, lube & bike gear',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;

  const _SectionHeader({
    required this.title,
    this.subtitle,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: brandBlack,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onViewAll != null)
            TextButton(
              onPressed: onViewAll,
              style: TextButton.styleFrom(
                foregroundColor: brandOrange,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(Icons.arrow_forward_ios_rounded, size: 12),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const _ShimmerBox({
    this.width,
    required this.height,
    this.radius = 10,
  });

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.45, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class _ProductCardSkeletonRow extends StatelessWidget {
  final int count;
  const _ProductCardSkeletonRow({this.count = 3});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 266,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, __) => Container(
          width: 162,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderLight),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShimmerBox(height: 126, radius: 10),
              SizedBox(height: 10),
              _ShimmerBox(width: 120, height: 12, radius: 4),
              SizedBox(height: 6),
              _ShimmerBox(width: 90, height: 12, radius: 4),
              Spacer(),
              _ShimmerBox(width: 80, height: 14, radius: 4),
              SizedBox(height: 8),
              _ShimmerBox(height: 34, radius: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionCardSkeletonRow extends StatelessWidget {
  final int count;
  const _CollectionCardSkeletonRow({this.count = 3});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 104,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, __) => Container(
          width: 90,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderLight),
          ),
          child: const Column(
            children: [
              _ShimmerBox(height: 54, radius: 8),
              SizedBox(height: 6),
              _ShimmerBox(width: 60, height: 10, radius: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _PotdSkeletonCard extends StatelessWidget {
  const _PotdSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderLight),
      ),
      child: const Row(
        children: [
          _ShimmerBox(width: 108, height: 118, radius: 14),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ShimmerBox(width: 78, height: 18, radius: 6),
                SizedBox(height: 8),
                _ShimmerBox(height: 16, radius: 5),
                SizedBox(height: 6),
                _ShimmerBox(width: 140, height: 13, radius: 5),
                SizedBox(height: 12),
                _ShimmerBox(height: 34, radius: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThrottleXDrawer extends StatefulWidget {
  final String menuHandle;
  final String policyMenuHandle;
  final void Function(JsonMap item) onSelectItem;

  const _ThrottleXDrawer({
    required this.menuHandle,
    required this.policyMenuHandle,
    required this.onSelectItem,
  });

  @override
  State<_ThrottleXDrawer> createState() => _ThrottleXDrawerState();
}

class _ThrottleXDrawerState extends State<_ThrottleXDrawer> {
  Future<JsonList>? _menuFuture;
  Future<JsonList>? _policyMenuFuture;
  final List<JsonMap> _subMenuStack = [];

  @override
  void initState() {
    super.initState();
    _menuFuture = ShopifyService.getMenu(handle: widget.menuHandle);
    _policyMenuFuture = ShopifyService.getMenu(handle: widget.policyMenuHandle);
  }

  void _reloadMenu() {
    setState(() {
      _subMenuStack.clear();
      _menuFuture = ShopifyService.getMenu(handle: widget.menuHandle);
      _policyMenuFuture =
          ShopifyService.getMenu(handle: widget.policyMenuHandle);
    });
  }

  void _onSocialTap(String platform, String url) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$platform: $url'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openAccountTab() {
    Navigator.pop(context);
    final homeState = context.findAncestorStateOfType<_HomePageState>();
    if (homeState != null) {
      homeState.setState(() {
        homeState._selectedIndex = 3;
      });
    }
  }

  void _handleItemTap(JsonMap item, {bool isPolicyItem = false}) {
    final rawSubItems = (item['items'] as List?) ?? const [];
    final hasSubItems = rawSubItems.isNotEmpty;

    if (!isPolicyItem && hasSubItems) {
      setState(() {
        _subMenuStack.add(item);
      });
      return;
    }

    final rawUrl = (item['url']?.toString() ?? '').trim();
    if (!isPolicyItem && (rawUrl.isEmpty || rawUrl == '#')) {
      return;
    }

    setState(() => _subMenuStack.clear());
    widget.onSelectItem(item);
  }

  IconData _iconForMenuTitle(String title) {
    final t = title.toLowerCase();
    if (t.contains('part') ||
        t.contains('kit') ||
        t.contains('chain') ||
        t.contains('sprocket')) {
      return Icons.build_circle_outlined;
    }
    if (t.contains('accessor') ||
        t.contains('gear') ||
        t.contains('lube') ||
        t.contains('clean')) {
      return Icons.settings_suggest_outlined;
    }
    if (t.contains('brand') ||
        t.contains('bike') ||
        t.contains('pulsar') ||
        t.contains('dominar') ||
        t.contains('ktm') ||
        t.contains('enfield')) {
      return Icons.two_wheeler;
    }
    if (t.contains('new') || t.contains('arrival')) {
      return Icons.new_releases_outlined;
    }
    if (t.contains('deal') || t.contains('sale') || t.contains('offer')) {
      return Icons.local_offer_outlined;
    }
    if (t.contains('blog') || t.contains('guide')) {
      return Icons.article_outlined;
    }
    return Icons.chevron_right_rounded;
  }

  IconData _iconForPolicyTitle(String title) {
    final t = title.toLowerCase();
    if (t.contains('privacy')) return Icons.privacy_tip_outlined;
    if (t.contains('shipping') ||
        t.contains('shipment') ||
        t.contains('delivery')) {
      return Icons.local_shipping_outlined;
    }
    if (t.contains('refund') || t.contains('return')) {
      return Icons.assignment_return_outlined;
    }
    if (t.contains('cookie')) return Icons.cookie_outlined;
    if (t.contains('term')) return Icons.description_outlined;
    return Icons.policy_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final menuFuture =
    _menuFuture ??= ShopifyService.getMenu(handle: widget.menuHandle);
    final currentSubMenu =
    _subMenuStack.isNotEmpty ? _subMenuStack.last : null;
    final auth = AuthManager.instance;

    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              14,
              MediaQuery.of(context).padding.top + 10,
              8,
              12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: _borderLight, width: 1.2),
              ),
            ),
            child: ListenableBuilder(
              listenable: auth,
              builder: (context, _) {
                if (!auth.isLoggedIn) {
                  return Row(
                    children: [
                      Expanded(
                        child: Center(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _openAccountTab,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1EB),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: brandOrange),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_outline,
                                    color: brandOrange,
                                    size: 21,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Login / Register',
                                    style: TextStyle(
                                      color: brandBlack,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Close',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: brandBlack,
                          size: 22,
                        ),
                      ),
                    ],
                  );
                }

                final email = auth.email.trim();
                return Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: Color(0xFFFFF1EB),
                      child: Icon(Icons.person, color: brandOrange),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Welcome to ThrottleX',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: brandBlack,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email.isNotEmpty ? email : 'Signed in member',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                      icon: const Icon(
                        Icons.close_rounded,
                        color: brandBlack,
                        size: 22,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: currentSubMenu != null
                ? _buildInnerMenuView(currentSubMenu)
                : ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: [
                ListenableBuilder(
                  listenable: auth,
                  builder: (context, _) {
                    if (!auth.isLoggedIn) return const SizedBox.shrink();
                    return Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.fromLTRB(
                            18,
                            4,
                            18,
                            8,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: _borderLight),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.logout,
                              color: brandBlack,
                              size: 20,
                            ),
                            title: const Text(
                              'Logout',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: brandBlack,
                              ),
                            ),
                            onTap: () {
                              auth.logout();
                              Navigator.pop(context);
                            },
                          ),
                        ),
                        const Divider(height: 1, color: _borderLight),
                      ],
                    );
                  },
                ),
                FutureBuilder<JsonList>(
                  future: menuFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: brandOrange,
                          ),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            const Text(
                              'Unable to load Shopify menu',
                              style:
                              TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: brandOrange,
                              ),
                              onPressed: _reloadMenu,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }
                    final items = snapshot.data ?? const [];
                    return Column(
                      children: [
                        for (int i = 0; i < items.length; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              indent: 18,
                              endIndent: 18,
                              color: Color(0xFFF0F0F0),
                            ),
                          _buildMenuTile(items[i]),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (currentSubMenu == null) ...[
            const Divider(height: 1, color: _borderLight),
            _buildPolicyMenuSection(),
          ],
          const Divider(height: 1, color: _borderLight),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _DrawerSocialButton(
                  platform: _SocialPlatform.x,
                  label: 'X',
                  url: 'https://x.com/throttlexindia',
                  onTap: () => _onSocialTap('X', 'https://x.com/throttlexindia'),
                ),
                _DrawerSocialButton(
                  platform: _SocialPlatform.instagram,
                  label: 'Instagram',
                  url: 'https://www.instagram.com/throttlexindia/',
                  onTap: () => _onSocialTap(
                    'Instagram',
                    'https://www.instagram.com/throttlexindia/',
                  ),
                ),
                _DrawerSocialButton(
                  platform: _SocialPlatform.youtube,
                  label: 'YouTube',
                  url: 'https://www.youtube.com/@throttlexindia',
                  onTap: () => _onSocialTap(
                    'YouTube',
                    'https://www.youtube.com/@throttlexindia',
                  ),
                ),
                _DrawerSocialButton(
                  platform: _SocialPlatform.facebook,
                  label: 'Facebook',
                  url: 'https://www.facebook.com/throttlexindia/',
                  onTap: () => _onSocialTap(
                    'Facebook',
                    'https://www.facebook.com/throttlexindia/',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInnerMenuView(JsonMap parentItem) {
    final parentTitle = parentItem['title']?.toString() ?? 'Menu';
    final parentUrl = (parentItem['url']?.toString() ?? '').trim();
    final hasParentUrl = parentUrl.isNotEmpty && parentUrl != '#';
    final rawSubItems = (parentItem['items'] as List?) ?? const [];
    final subItems = rawSubItems
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return Column(
      children: [
        Container(
          color: const Color(0xFFF9FAFB),
          child: ListTile(
            dense: true,
            leading: const Icon(
              Icons.arrow_back_rounded,
              color: brandOrange,
              size: 20,
            ),
            title: Text(
              parentTitle,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: brandBlack,
              ),
            ),
            subtitle: const Text(
              'Back to previous menu',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
            onTap: () => setState(() => _subMenuStack.removeLast()),
          ),
        ),
        const Divider(height: 1, color: _borderLight),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: subItems.length + (hasParentUrl ? 1 : 0),
            separatorBuilder: (context, index) => const Divider(
              height: 1,
              indent: 18,
              endIndent: 18,
              color: Color(0xFFF0F0F0),
            ),
            itemBuilder: (context, index) {
              if (hasParentUrl && index == 0) {
                return ListTile(
                  dense: true,
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                  leading: const Icon(
                    Icons.grid_view_rounded,
                    color: brandOrange,
                    size: 19,
                  ),
                  title: Text(
                    'All $parentTitle',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: brandOrange,
                    ),
                  ),
                  onTap: () {
                    setState(() => _subMenuStack.clear());
                    widget.onSelectItem(parentItem);
                  },
                );
              }

              final subIndex = hasParentUrl ? index - 1 : index;
              final sub = subItems[subIndex];
              final subTitle = sub['title']?.toString() ?? '';
              final nested = (sub['items'] as List?) ?? const [];

              return ListTile(
                dense: true,
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                leading: Icon(
                  _iconForMenuTitle(subTitle),
                  color: brandOrange,
                  size: 19,
                ),
                title: Text(
                  subTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: brandBlack,
                  ),
                ),
                trailing: nested.isNotEmpty
                    ? const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Colors.black45,
                )
                    : null,
                onTap: () => _handleItemTap(sub),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPolicyMenuSection() {
    final policyFuture = _policyMenuFuture ??=
        ShopifyService.getMenu(handle: widget.policyMenuHandle);

    return FutureBuilder<JsonList>(
      future: policyFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: brandOrange,
                ),
              ),
            ),
          );
        }

        final policyItems = snapshot.data ?? const [];
        if (policyItems.isEmpty) {
          return const SizedBox.shrink();
        }

        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 190),
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: policyItems.length,
            separatorBuilder: (context, index) => const Divider(
              height: 1,
              indent: 18,
              endIndent: 18,
              color: Color(0xFFF3F4F6),
            ),
            itemBuilder: (context, index) {
              final policyItem = policyItems[index];
              final title = policyItem['title']?.toString() ?? '';
              return ListTile(
                dense: true,
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
                leading: Icon(
                  _iconForPolicyTitle(title),
                  color: brandOrange,
                  size: 18,
                ),
                title: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: brandBlack,
                  ),
                ),
                onTap: () => _handleItemTap(policyItem, isPolicyItem: true),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMenuTile(JsonMap item) {
    final title = item['title']?.toString() ?? '';
    final rawSubItems = (item['items'] as List?) ?? const [];
    final hasSubItems = rawSubItems.isNotEmpty;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(
        _iconForMenuTitle(title),
        color: brandOrange,
        size: 20,
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: brandBlack,
        ),
      ),
      trailing: hasSubItems
          ? const Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: Colors.black45,
      )
          : null,
      onTap: () => _handleItemTap(item),
    );
  }
}

class _DrawerSocialButton extends StatelessWidget {
  final _SocialPlatform platform;
  final String label;
  final String url;
  final VoidCallback onTap;

  const _DrawerSocialButton({
    required this.platform,
    required this.label,
    required this.url,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '$label ($url)',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderLight),
                ),
                alignment: Alignment.center,
                child: platform == _SocialPlatform.x
                    ? Padding(
                  padding: const EdgeInsets.all(7),
                  child: Image.asset(
                    _kXLogoAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => CustomPaint(
                      size: const Size(19, 19),
                      painter: _SocialLogoPainter(platform),
                    ),
                  ),
                )
                    : CustomPaint(
                  size: const Size(19, 19),
                  painter: _SocialLogoPainter(platform),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialLogoPainter extends CustomPainter {
  final _SocialPlatform platform;

  const _SocialLogoPainter(this.platform);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (platform) {
      case _SocialPlatform.x:
        final fill = Paint()
          ..color = brandBlack
          ..style = PaintingStyle.fill;

        final leftLeg = Path()
          ..moveTo(w * 0.08, h * 0.08)
          ..lineTo(w * 0.34, h * 0.08)
          ..lineTo(w * 0.92, h * 0.92)
          ..lineTo(w * 0.66, h * 0.92)
          ..close();

        final rightLeg = Path()
          ..moveTo(w * 0.86, h * 0.08)
          ..lineTo(w * 0.95, h * 0.08)
          ..lineTo(w * 0.14, h * 0.92)
          ..lineTo(w * 0.05, h * 0.92)
          ..close();

        canvas.drawPath(leftLeg, fill);
        canvas.drawPath(rightLeg, fill);
        break;

      case _SocialPlatform.instagram:
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.1, h * 0.1, w * 0.8, h * 0.8),
          Radius.circular(w * 0.24),
        );
        final gradientPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              Color(0xFFF58529),
              Color(0xFFDD2A7B),
              Color(0xFF8134AF),
              Color(0xFF515BD4),
            ],
          ).createShader(Rect.fromLTWH(0, 0, w, h))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9;
        canvas.drawRRect(rect, gradientPaint);
        canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.2, gradientPaint);
        canvas.drawCircle(
          Offset(w * 0.73, h * 0.27),
          w * 0.06,
          Paint()..color = const Color(0xFFDD2A7B),
        );
        break;

      case _SocialPlatform.youtube:
        final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.06, h * 0.2, w * 0.88, h * 0.6),
          Radius.circular(w * 0.18),
        );
        canvas.drawRRect(box, Paint()..color = const Color(0xFFFF0000));
        final play = Path()
          ..moveTo(w * 0.42, h * 0.35)
          ..lineTo(w * 0.66, h * 0.5)
          ..lineTo(w * 0.42, h * 0.65)
          ..close();
        canvas.drawPath(play, Paint()..color = Colors.white);
        break;

      case _SocialPlatform.facebook:
        final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.1, h * 0.1, w * 0.8, h * 0.8),
          Radius.circular(w * 0.18),
        );
        canvas.drawRRect(box, Paint()..color = const Color(0xFF1877F2));
        final fPaint = Paint()
          ..color = Colors.white
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(w * 0.58, h * 0.88),
          Offset(w * 0.58, h * 0.36),
          fPaint,
        );
        canvas.drawLine(
          Offset(w * 0.42, h * 0.56),
          Offset(w * 0.72, h * 0.56),
          fPaint,
        );
        canvas.drawArc(
          Rect.fromLTWH(w * 0.58, h * 0.22, w * 0.24, h * 0.28),
          3.14,
          1.6,
          false,
          fPaint,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _SocialLogoPainter oldDelegate) =>
      oldDelegate.platform != platform;
}

class _PolicyDetailPage extends StatefulWidget {
  final String title;
  final String policyKey;

  const _PolicyDetailPage({
    super.key,
    required this.title,
    required this.policyKey,
  });

  @override
  State<_PolicyDetailPage> createState() => _PolicyDetailPageState();
}

class _PolicyDetailPageState extends State<_PolicyDetailPage> {
  late Future<String> _policyFuture;

  @override
  void initState() {
    super.initState();
    _policyFuture = _fetchPolicyText();
  }

  Future<void> _refreshPolicy() async {
    final future = _fetchPolicyText();
    setState(() {
      _policyFuture = future;
    });
    try {
      await future;
    } catch (_) {}
  }

  Future<String> _fetchPolicyText() async {
    final data = await ShopifyService.getShopPolicies();
    String? rawHtml;

    if (widget.policyKey == 'cookiesPage') {
      rawHtml = data['cookiesPage']?['body']?.toString();
    } else {
      rawHtml = data['shop']?[widget.policyKey]?['body']?.toString();
    }

    if (rawHtml == null || rawHtml.trim().isEmpty) {
      throw Exception('Policy content is empty on Shopify backend.');
    }
    return _stripPolicyHtml(rawHtml);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
      ),
      body: FutureBuilder<String>(
        future: _policyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: brandOrange),
            );
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              color: brandOrange,
              onRefresh: _refreshPolicy,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 120),
                  Text(
                    snapshot.error.toString().replaceFirst('Exception: ', ''),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 13.5),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: brandOrange),
                      onPressed: _refreshPolicy,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: brandOrange,
            onRefresh: _refreshPolicy,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Text(
                snapshot.data ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Color(0xFF374151),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CatalogExplorerPage extends StatefulWidget {
  final String title;
  final int initialTab;
  final String? collectionHandle;

  const _CatalogExplorerPage({
    required this.title,
    required this.initialTab,
    this.collectionHandle,
  });

  @override
  State<_CatalogExplorerPage> createState() => _CatalogExplorerPageState();
}

class _CatalogExplorerPageState extends State<_CatalogExplorerPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late Future<List> _productsFuture;
  late Future<List> _collectionsFuture;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    _productsFuture = _loadProducts();
    _collectionsFuture = _HomeDataCache.getCollections();
  }

  Future<List> _loadProducts() async {
    final handle = widget.collectionHandle;
    if (handle != null && handle.isNotEmpty) {
      try {
        final colProds = await _HomeDataCache.getCollectionProducts(
          handle: handle,
          first: 30,
        );
        if (colProds.isNotEmpty) return colProds;
      } catch (_) {}
    }
    return _HomeDataCache.getProducts(first: 30);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: brandBlack),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: brandBlack,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: brandOrange,
          unselectedLabelColor: Colors.black54,
          indicatorColor: brandOrange,
          tabs: const [
            Tab(text: 'All Products'),
            Tab(text: 'All Collections'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          FutureBuilder<List>(
            future: _productsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: brandOrange),
                );
              }
              if (snapshot.hasError) {
                return const Center(child: Text('No products found'));
              }
              final products = snapshot.data ?? const [];
              if (products.isEmpty) {
                return const Center(child: Text('No products found'));
              }
              return GridView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: products.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.64,
                ),
                itemBuilder: (context, index) {
                  final product = products[index];
                  final title = product['title']?.toString() ?? 'Product';
                  final imgUrl = product['featuredImage']?['url']?.toString();
                  final price = _formatMoney(product);
                  final available = product['availableForSale'] == true;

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
                          SizedBox(
                            height: 128,
                            width: double.infinity,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAFAFA),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: imgUrl != null && imgUrl.isNotEmpty
                                  ? Image.network(imgUrl, fit: BoxFit.contain)
                                  : const Icon(
                                Icons.two_wheeler,
                                color: brandOrange,
                                size: 40,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 34,
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            price,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: brandBlack,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 34,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: available
                                    ? brandOrange
                                    : Colors.grey.shade400,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: available
                                  ? () {
                                CartManager.instance.addProduct(product);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const CartPage(),
                                  ),
                                );
                              }
                                  : null,
                              icon: const Icon(Icons.add_shopping_cart, size: 15),
                              label: const Text(
                                'Add to Cart',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
          FutureBuilder<List>(
            future: _collectionsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: brandOrange),
                );
              }
              if (snapshot.hasError) {
                return const Center(child: Text('No collections found'));
              }
              final cols = snapshot.data ?? const [];
              if (cols.isEmpty) {
                return const Center(child: Text('No collections found'));
              }
              return ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: cols.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final col = cols[index];
                  final colTitle = col['title']?.toString() ?? 'Collection';
                  final colHandle = col['handle']?.toString() ?? '';
                  final imgUrl = col['image']?['url']?.toString();

                  return ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: _borderLight),
                    ),
                    leading: imgUrl != null && imgUrl.isNotEmpty
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        imgUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.contain,
                      ),
                    )
                        : const Icon(
                      Icons.category_outlined,
                      color: brandOrange,
                    ),
                    title: Text(
                      colTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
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
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TopCategorySection extends StatefulWidget {
  const _TopCategorySection();

  @override
  State<_TopCategorySection> createState() => _TopCategorySectionState();
}

class _TopCategorySectionState extends State<_TopCategorySection>
    with AutomaticKeepAliveClientMixin {
  late Future<JsonList> _collectionsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = _HomeDataCache.getCollections();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _HomeDataCache.peekCollections();
    return FutureBuilder<JsonList>(
      future: _collectionsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _CollectionCardSkeletonRow(count: 4);
        }

        final allCollections = snapshot.data ?? [];
        const allowedHandles = {
          'enfield-kits',
          'bajaj-kits',
          'yamaha-kits',
          'ktm-kits',
          'dominar',
          'pulsar',
        };
        final filtered = allCollections.where((c) {
          final handle = c['handle']?.toString() ?? '';
          return allowedHandles.contains(handle);
        }).toList();

        final collections = filtered.isNotEmpty ? filtered : allCollections;
        if (collections.isEmpty) return const SizedBox.shrink();

        return Container(
          color: Colors.white,
          height: 108,
          padding: const EdgeInsets.only(bottom: 10),
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: collections.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final collection = collections[index];
              final handle = collection['handle']?.toString() ?? '';
              final title = collection['title']?.toString() ?? '';
              final imageUrl = collection['image']?['url']?.toString();

              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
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
                },
                child: Container(
                  width: 92,
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderLight),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 54,
                        width: double.infinity,
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.two_wheeler,
                            color: brandOrange,
                            size: 28,
                          ),
                        )
                            : const Icon(
                          Icons.two_wheeler,
                          color: brandOrange,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: brandBlack,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProductOfTheDaySection extends StatefulWidget {
  const _ProductOfTheDaySection();

  @override
  State<_ProductOfTheDaySection> createState() => _ProductOfTheDaySectionState();
}

class _ProductOfTheDaySectionState extends State<_ProductOfTheDaySection>
    with AutomaticKeepAliveClientMixin {
  late Future<JsonList> _potdFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _potdFuture = _loadProductOfTheDay();
  }

  JsonList? _peekPotd() {
    final col = _HomeDataCache.peekCollectionProducts('product-of-the-day', 5);
    if (col != null && col.isNotEmpty) return col;
    final all = _HomeDataCache.peekProducts(10);
    if (all != null && all.isNotEmpty) {
      return [all[DateTime.now().day % all.length]];
    }
    return null;
  }

  Future<JsonList> _loadProductOfTheDay() async {
    try {
      final colProducts = await _HomeDataCache.getCollectionProducts(
        handle: 'product-of-the-day',
        first: 5,
      );
      if (colProducts.isNotEmpty) return colProducts;
    } catch (_) {}

    final allProducts = await _HomeDataCache.getProducts(first: 10);
    if (allProducts.isEmpty) return const [];

    final dayIndex = DateTime.now().day % allProducts.length;
    return [allProducts[dayIndex]];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _peekPotd();
    return FutureBuilder<JsonList>(
      future: _potdFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _PotdSkeletonCard();
        }

        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();

        final product = items.first;
        final title = product['title']?.toString() ?? 'Featured Gear';
        final description = (product['description']?.toString() ?? '').trim();
        final imageUrl = product['featuredImage']?['url']?.toString();
        final available = product['availableForSale'] == true;
        final formattedPrice = _formatMoney(product);

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderLight),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductDetailPage(product: product),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 108,
                    height: 118,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderLight),
                    ),
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.two_wheeler,
                        color: brandOrange,
                        size: 44,
                      ),
                    )
                        : const Icon(
                      Icons.two_wheeler,
                      color: brandOrange,
                      size: 44,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1EB),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'SPOTLIGHT',
                                style: TextStyle(
                                  color: brandOrange,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              available ? 'In stock' : 'Sold out',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: available
                                    ? Colors.green.shade700
                                    : Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: brandBlack,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              formattedPrice,
                              style: const TextStyle(
                                color: brandBlack,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Spacer(),
                            SizedBox(
                              width: 40,
                              height: 36,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: available
                                      ? brandOrange
                                      : Colors.grey.shade400,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: available
                                    ? () {
                                  CartManager.instance.addProduct(product);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const CartPage(),
                                    ),
                                  );
                                }
                                    : null,
                                child: const Icon(
                                  Icons.add_shopping_cart,
                                  size: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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
}

class _CategorySection extends StatefulWidget {
  const _CategorySection();

  @override
  State<_CategorySection> createState() => _CategorySectionState();
}

class _CategorySectionState extends State<_CategorySection>
    with AutomaticKeepAliveClientMixin {
  late Future<List> _collectionsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = _HomeDataCache.getCollections();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _HomeDataCache.peekCollections();
    return FutureBuilder<List>(
      future: _collectionsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _CollectionCardSkeletonRow(count: 3);
        }

        final allCollections = snapshot.data ?? [];
        const allowedHandles = {
          'enfield-kits',
          'yamaha-kits',
          'ktm-kits',
          'dominar',
          'pulsar',
        };
        final collections = allCollections.where((collection) {
          final handle = collection['handle']?.toString() ?? '';
          return allowedHandles.contains(handle);
        }).toList();

        final displayCols =
        collections.isNotEmpty ? collections : allCollections;
        if (displayCols.isEmpty) {
          return const Center(child: Text('No collections found'));
        }

        return SizedBox(
          height: 178,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: displayCols.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final collection = displayCols[index];
              final title = collection['title']?.toString() ?? '';
              final imageUrl = collection['image']?['url']?.toString();

              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final handle = collection['handle']?.toString() ?? '';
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
                },
                child: Container(
                  width: 162,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderLight),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.two_wheeler,
                            color: brandOrange,
                            size: 48,
                          ),
                        )
                            : const Icon(
                          Icons.two_wheeler,
                          color: brandOrange,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: brandBlack,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(width: 24, height: 2, color: brandOrange),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _WinterSaleFeaturedSection extends StatefulWidget {
  const _WinterSaleFeaturedSection();

  @override
  State<_WinterSaleFeaturedSection> createState() =>
      _WinterSaleFeaturedSectionState();
}

class _WinterSaleFeaturedSectionState extends State<_WinterSaleFeaturedSection>
    with AutomaticKeepAliveClientMixin {
  late Future<List> _productsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _productsFuture = _loadFeaturedProducts();
  }

  Future<List> _loadFeaturedProducts() async {
    try {
      final colProducts = await _HomeDataCache.getCollectionProducts(
        handle: 'winter-sale',
        first: 8,
      );
      if (colProducts.isNotEmpty) return colProducts;
    } catch (_) {}
    return _HomeDataCache.getProducts(first: 8);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _HomeDataCache.peekCollectionProducts('winter-sale', 8) ??
        _HomeDataCache.peekProducts(8);
    return FutureBuilder<List>(
      future: _productsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _ProductCardSkeletonRow(count: 3);
        }

        final products = snapshot.data ?? const [];
        if (products.isEmpty) return const SizedBox.shrink();

        return SizedBox(
          height: 266,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _ProductTileCard(product: products[index]),
          ),
        );
      },
    );
  }
}

class _ProductSection extends StatefulWidget {
  const _ProductSection();

  @override
  State<_ProductSection> createState() => _ProductSectionState();
}

class _ProductSectionState extends State<_ProductSection>
    with AutomaticKeepAliveClientMixin {
  late Future<List> _productsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _productsFuture = _HomeDataCache.getProducts(first: 10);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _HomeDataCache.peekProducts(10);
    return FutureBuilder<List>(
      future: _productsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _ProductCardSkeletonRow(count: 3);
        }

        final products = snapshot.data ?? const [];
        if (products.isEmpty) {
          return const Center(child: Text('No product available'));
        }

        return SizedBox(
          height: 266,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _ProductTileCard(product: products[index]),
          ),
        );
      },
    );
  }
}

class _NewArrivalsComboSection extends StatefulWidget {
  const _NewArrivalsComboSection();

  @override
  State<_NewArrivalsComboSection> createState() =>
      _NewArrivalsComboSectionState();
}

class _NewArrivalsComboSectionState extends State<_NewArrivalsComboSection>
    with AutomaticKeepAliveClientMixin {
  late Future<List> _newProductsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _newProductsFuture = _loadNewArrivals();
  }

  List? _peekNewArrivals() {
    final col = _HomeDataCache.peekCollectionProducts('new-arrivals', 6);
    if (col != null && col.isNotEmpty) return col;
    final all = _HomeDataCache.peekProducts(10);
    if (all != null && all.isNotEmpty) return all.reversed.take(6).toList();
    return null;
  }

  Future<List> _loadNewArrivals() async {
    try {
      final colProducts = await _HomeDataCache.getCollectionProducts(
        handle: 'new-arrivals',
        first: 6,
      );
      if (colProducts.isNotEmpty) return colProducts;
    } catch (_) {}

    final all = await _HomeDataCache.getProducts(first: 10);
    return all.reversed.take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cached = _peekNewArrivals();
    return FutureBuilder<List>(
      future: _newProductsFuture,
      initialData: cached,
      builder: (context, snapshot) {
        if ((snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) ||
            (snapshot.hasError && snapshot.data == null)) {
          return const _ProductCardSkeletonRow(count: 3);
        }

        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();

        return SizedBox(
          height: 266,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _ProductTileCard(product: items[index]),
          ),
        );
      },
    );
  }
}

class _ProductTileCard extends StatelessWidget {
  final JsonMap product;

  const _ProductTileCard({required this.product});

  @override
  Widget build(BuildContext context) {
    final productId = product['id']?.toString() ?? '';
    final title = product['title']?.toString() ?? 'Product';
    final imageUrl = product['featuredImage']?['url']?.toString();
    final available = product['availableForSale'] == true;
    final priceLabel = _formatMoney(product);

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
        width: 162,
        height: 266,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 126,
              width: double.infinity,
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.all(8),
                    alignment: Alignment.center,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.two_wheeler,
                        color: brandOrange,
                        size: 44,
                      ),
                    )
                        : const Icon(
                      Icons.two_wheeler,
                      color: brandOrange,
                      size: 44,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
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
                              color: isFav ? brandOrange : Colors.black54,
                              size: 16,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 34,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: brandBlack,
                ),
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Text(
                  priceLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: brandBlack,
                  ),
                ),
                const Spacer(),
                Text(
                  available ? 'In stock' : 'Sold out',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: available ? Colors.green.shade700 : Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 34,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                  available ? brandOrange : Colors.grey.shade400,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: available
                    ? () {
                  CartManager.instance.addProduct(product);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CartPage()),
                  );
                }
                    : null,
                icon: const Icon(Icons.add_shopping_cart, size: 15),
                label: const Text(
                  'Add to Cart',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandItem {
  final String name;
  final String handle;
  final String title;

  const _BrandItem({
    required this.name,
    required this.handle,
    required this.title,
  });
}

class _BrandSection extends StatelessWidget {
  const _BrandSection();

  static const brands = [
    _BrandItem(name: 'PULSAR', handle: 'pulsar', title: 'PULSAR'),
    _BrandItem(name: 'DOMINAR', handle: 'dominar', title: 'DOMINAR'),
    _BrandItem(name: 'BAJAJ', handle: 'bajaj-kits', title: 'BAJAJ'),
    _BrandItem(name: 'KTM', handle: 'ktm-kits', title: 'KTM'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: brands.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final brand = brands[index];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CollectionPage(
                    collectionHandle: brand.handle,
                    collectionTitle: brand.title,
                  ),
                ),
              );
            },
            child: Container(
              width: 108,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderLight),
              ),
              child: Text(
                brand.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: brandBlack,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrustSection extends StatelessWidget {
  const _TrustSection();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderLight),
      ),
      child: const Row(
        children: [
          Expanded(
            child: _TrustItem(
              icon: Icons.verified_outlined,
              title: 'GENUINE',
              subtitle: 'Quality parts',
            ),
          ),
          Expanded(
            child: _TrustItem(
              icon: Icons.local_shipping_outlined,
              title: 'FAST',
              subtitle: 'Dispatch',
            ),
          ),
          Expanded(
            child: _TrustItem(
              icon: Icons.assignment_return_outlined,
              title: 'EASY',
              subtitle: 'Support',
            ),
          ),
        ],
      ),
    );
  }
}

class _TrustItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _TrustItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: brandOrange, size: 22),
        const SizedBox(height: 5),
        Text(
          title,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            color: brandBlack,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        ),
      ],
    );
  }
}

class _StoreFooter extends StatelessWidget {
  const _StoreFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        children: [
          Image.asset(
            _kThrottleXLogoAsset,
            height: 44,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 8),
          const Text(
            'Performance motorcycle parts, chain kits, lubricants & riding accessories crafted for daily and highway rides.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Made with ',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
              Icon(Icons.favorite, color: brandOrange, size: 15),
              Text(
                ' by ',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
              Text(
                'Techmac Digital Solutions',
                style: TextStyle(
                  color: brandBlack,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const _BottomNavigation({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFFFE5DA),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home, color: brandOrange),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.category_outlined),
          selectedIcon: Icon(Icons.category, color: brandOrange),
          label: 'Categories',
        ),
        NavigationDestination(
          icon: Icon(Icons.new_releases_outlined),
          selectedIcon: Icon(Icons.new_releases, color: brandOrange),
          label: 'New Arrival',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person, color: brandOrange),
          label: 'Account',
        ),
      ],
    );
  }
}