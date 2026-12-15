import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';
import '../collections/collection_page.dart';
import '../cart/cart_manager.dart';
import '../cart/cart_page.dart';
import '../collections/categories_page.dart';
import '../wishlist/wishlist_page.dart';
import '../account/account_page.dart';
import '../wishlist/wishlist_manager.dart';
import '../search/search_page.dart';
import 'top_category_strip.dart';
import 'banner_slider.dart';
import '../products/product_detail_page.dart';

const Color brandOrange = Color(0xFFFF4D00);
const Color brandBlack = Color(0xFF111111);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  int _refreshTick = 0;

  Future<void> _onRefreshHome() async {
    setState(() {
      _refreshTick++;
    });
    await Future.delayed(const Duration(milliseconds: 700));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        backgroundColor: Colors.white70,
        title: GestureDetector(
          onTap: () {
            setState(() {
              _selectedIndex = 0;
            });
          },
          child: Image.asset(
            'assets/images/new_throttlex_logo-bg-remove.png',
            width: 60,
            fit: BoxFit.contain,
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: WishlistManager.instance,
            builder: (context, _) {
              final count = WishlistManager.instance.totalCount;
              return IconButton(
                onPressed: () {
                  setState(() => _selectedIndex = 2);
                },
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  backgroundColor: Colors.red,
                  child: const Icon(Icons.favorite_border),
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
                  label: Text('$count'),
                  backgroundColor: brandOrange,
                  child: const Icon(Icons.shopping_cart_outlined),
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
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                const _SearchBar(),
                KeyedSubtree(
                  key: ValueKey('top_cat_$_refreshTick'),
                  child: const _TopCategorySection(),
                ),
                // _HeroBanner(),
                const BannerSlider(),
                const _SectionTitle(title: 'SHOP BY CATEGORY'),
                KeyedSubtree(
                  key: ValueKey('cat_$_refreshTick'),
                  child: const _CategorySection(),
                ),
                const _SectionTitle(title: 'TRENDING UPGRADES'),
                KeyedSubtree(
                  key: ValueKey('prod_$_refreshTick'),
                  child: const _ProductSection(),
                ),
                const _SectionTitle(title: 'SHOP BY BIKE BRAND'),
                const _BrandSection(),
                const _TrustSection(),
              ],
            ),
          ),
          const CategoriesPage(),
          const WishlistPage(),
          const AccountPage(),
        ],
      ),
      bottomNavigationBar: _BottomNavigation(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: TextField(
        readOnly: true,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SearchPage()),
          );
        },
        decoration: InputDecoration(
          hintText: 'Search for bike parts',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: const Color(0xFFF5F5F5),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class _TopCategorySection extends StatefulWidget {
  const _TopCategorySection();

  @override
  State<_TopCategorySection> createState() => _TopCategorySectionState();
}

class _TopCategorySectionState extends State<_TopCategorySection> {
  late Future<JsonList> _collectionsFuture;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = ShopifyService.getCollections();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<JsonList>(
      future: _collectionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            color: Colors.white,
            height: 102,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: brandOrange,
              ),
            ),
          );
        }

        final allCollections = snapshot.data ?? [];

        const allowedHandles = {
          'rope-access',
          'climbing-gym',
          'ice-climbing',
          'canyoning',
          'caving',
          'arborist-tree-care',
        };

        final filtered = allCollections.where((c) {
          final handle = c['handle']?.toString() ?? '';
          return allowedHandles.contains(handle);
        }).toList();

        final collections = filtered.isNotEmpty ? filtered : allCollections;
        if (collections.isEmpty) return const SizedBox.shrink();

        return Container(
          color: Colors.white,
          padding: const EdgeInsets.only(bottom: 10),
          child: TopCategoryStrip(
            collections: collections,
            onCollectionTap: (collection) {
              final handle = collection['handle']?.toString() ?? '';
              final title = collection['title']?.toString() ?? '';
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
          ),
        );
      },
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: brandBlack,
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF202020), Color(0xFF484848)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PREMIUM PARTS & ACCESSORIES',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'UPGRADE\nYOUR RIDE.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 34,
              height: 1.05,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Find the right parts for your next ride.',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: brandOrange,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {},
                child: const Text('SHOP PARTS'),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.two_wheeler,
                color: brandOrange,
                size: 48,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Text(
        title,
        style: const TextStyle(
          color: brandBlack,
          fontSize: 17,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

class _CategorySection extends StatefulWidget {
  const _CategorySection();

  @override
  State<_CategorySection> createState() => _CategorySectionState();
}

class _CategorySectionState extends State<_CategorySection> {
  late Future<List<Map<String, dynamic>>> _collectionsFuture;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = ShopifyService.getCollections();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 185,
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _collectionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: brandOrange),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Collections load nahi hui:\n${snapshot.error}',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }

          final allCollections = snapshot.data ?? [];

          const allowedHandles = {
            'enfield-kits',
            'yamaha-kits',
            'ktm-kits',
            'dominar',
            'pulsar'
          };

          final collections = allCollections.where((collection) {
            final handle = collection['handle']?.toString() ?? '';
            return allowedHandles.contains(handle);
          }).toList();

          if (collections.isEmpty) {
            return const Center(
              child: Text('Shopify mein koi collection nahi mili.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: collections.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final collection = collections[index];
              final title = collection['title']?.toString() ?? '';
              final imageUrl = collection['image']?['url']?.toString();

              return InkWell(
                borderRadius: BorderRadius.circular(12),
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
                  width: 168,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEEEEEE),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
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
                            size: 55,
                          ),
                        )
                            : const Icon(
                          Icons.two_wheeler,
                          color: brandOrange,
                          size: 55,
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
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 25,
                        height: 2,
                        color: brandOrange,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ProductSection extends StatefulWidget {
  const _ProductSection();

  @override
  State<_ProductSection> createState() => _ProductSectionState();
}

class _ProductSectionState extends State<_ProductSection> {
  late Future<List<Map<String, dynamic>>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = ShopifyService.getProducts(first: 10);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 305,
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: brandOrange,
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Products load nahi hue.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          }

          final products = snapshot.data ?? [];

          if (products.isEmpty) {
            return const Center(
              child: Text('No product available '),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];

              final title = product['title']?.toString() ?? 'Product';
              final imageUrl = product['featuredImage']?['url']?.toString();
              final price = product['priceRange']?['minVariantPrice']
              ?['amount']
                  ?.toString() ??
                  '0.00';
              final currency = product['priceRange']?['minVariantPrice']
              ?['currencyCode']
                  ?.toString() ??
                  'INR';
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
                  width: 168,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEEEEEE),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              height: 145,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: imageUrl != null && imageUrl.isNotEmpty
                                  ? Image.network(
                                imageUrl,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.two_wheeler,
                                  color: brandOrange,
                                  size: 65,
                                ),
                              )
                                  : const Icon(
                                Icons.two_wheeler,
                                color: brandOrange,
                                size: 65,
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: ListenableBuilder(
                                listenable: WishlistManager.instance,
                                builder: (context, _) {
                                  final productId =
                                      product['id']?.toString() ?? '';
                                  final isFav = WishlistManager.instance
                                      .isWishlisted(productId);
                                  return InkWell(
                                    onTap: () {
                                      WishlistManager.instance
                                          .toggleWishlist(product);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Color(0x1A000000),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        isFav
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        color:
                                        isFav ? Colors.red : Colors.black54,
                                        size: 18,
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
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${currency == 'INR' ? '₹' : '$currency '}${(double.tryParse(price.toString()) ?? 0).toStringAsFixed(2)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        available ? 'In stock' : 'Sold out',
                        style: TextStyle(
                          fontSize: 11,
                          color: available
                              ? Colors.green.shade700
                              : Colors.red,
                        ),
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
    _BrandItem(
      name: 'PULSAR',
      handle: 'pulsar',
      title: 'PULSAR',
    ),
    _BrandItem(
      name: 'DOMINAR',
      handle: 'dominar',
      title: 'DOMINAR',
    ),
    _BrandItem(
      name: 'BAJAJ',
      handle: 'bajaj-kits',
      title: 'BAJAJ',
    ),
    _BrandItem(
      name: 'KTM',
      handle: 'ktm-kits',
      title: 'KTM',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 75,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: brands.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final brand = brands[index];

          return InkWell(
            borderRadius: BorderRadius.circular(10),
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
              width: 100,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: Text(
                brand.name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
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
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
              subtitle: 'Delivery',
            ),
          ),
          Expanded(
            child: _TrustItem(
              icon: Icons.assignment_return_outlined,
              title: 'EASY',
              subtitle: 'Returns',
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
        Icon(icon, color: brandOrange, size: 25),
        const SizedBox(height: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 10),
        ),
      ],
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
          icon: Icon(Icons.favorite_border),
          selectedIcon: Icon(Icons.favorite, color: brandOrange),
          label: 'Wishlist',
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