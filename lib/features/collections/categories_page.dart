import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';
import 'collection_page.dart';

const Color _brandOrange = Color(0xFFFF4D00);

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  late Future<JsonList> _collectionsFuture;

  @override
  void initState() {
    super.initState();
    _collectionsFuture = ShopifyService.getCollections();
  }

  Future<void> _refresh() async {
    final future = ShopifyService.getCollections();
    setState(() {
      _collectionsFuture = future;
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<JsonList>(
      future: _collectionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: _brandOrange),
          );
        }

        if (snapshot.hasError) {
          return RefreshIndicator(
            color: _brandOrange,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 140),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Categories load nahi hui.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final collections = snapshot.data ?? [];

        if (collections.isEmpty) {
          return RefreshIndicator(
            color: _brandOrange,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 180),
                Center(
                  child: Text('Koi category nahi mili.'),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          color: _brandOrange,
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
              final title = collection['title']?.toString() ?? '';
              final handle = collection['handle']?.toString() ?? '';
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
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.two_wheeler,
                            size: 50,
                            color: _brandOrange,
                          ),
                        )
                            : const Icon(
                          Icons.two_wheeler,
                          size: 50,
                          color: _brandOrange,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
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