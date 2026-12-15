import 'package:flutter/material.dart';
import '../../services/shopify_service.dart';

const Color _brandOrange = Color(0xFFFF4D00);

class TopCategoryStrip extends StatefulWidget {
  final JsonList collections;
  final void Function(JsonMap collection) onCollectionTap;
  final VoidCallback? onForYouTap;

  const TopCategoryStrip({
    super.key,
    required this.collections,
    required this.onCollectionTap,
    this.onForYouTap,
  });

  @override
  State<TopCategoryStrip> createState() => _TopCategoryStripState();
}

class _TopCategoryStripState extends State<TopCategoryStrip> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final totalCount = 1 + widget.collections.length;

    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        itemCount: totalCount,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isSelected = _selectedIndex == 0;
            return _buildCategoryTile(
              title: 'For you',
              isSelected: isSelected,
              showSaleBadge: false,
              isFullBleedImage: false,
              visual: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xD9FFFFFF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  color: _brandOrange,
                  size: 24,
                ),
              ),
              onTap: () {
                setState(() => _selectedIndex = 0);
                widget.onForYouTap?.call();
              },
            );
          }

          final collection = widget.collections[index - 1];
          final title = collection['title']?.toString() ?? 'Category';
          final imageUrl =
              collection['image']?['url']?.toString() ??
                  collection['imageUrl']?.toString();
          final isSelected = _selectedIndex == index;
          final bool showSale =
              index == 1 || title.toLowerCase().contains('sale');

          return _buildCategoryTile(
            title: title,
            isSelected: isSelected,
            showSaleBadge: showSale,
            isFullBleedImage: true,
            visual: imageUrl != null && imageUrl.isNotEmpty
                ? Image.network(
              imageUrl,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(
                  Icons.category_outlined,
                  color: _brandOrange,
                  size: 28,
                ),
              ),
            )
                : const Center(
              child: Icon(
                Icons.category_outlined,
                color: _brandOrange,
                size: 28,
              ),
            ),
            onTap: () {
              setState(() => _selectedIndex = index);
              widget.onCollectionTap(collection);
            },
          );
        },
      ),
    );
  }

  Widget _buildCategoryTile({
    required String title,
    required bool isSelected,
    required bool showSaleBadge,
    required bool isFullBleedImage,
    required Widget visual,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 84,
            padding: isFullBleedImage
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(6, 10, 6, 8),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFC15E), Color(0xFFFFF4D6)],
              )
                  : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF6EB), Color(0xFFFFFCF7)],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFFFFA726)
                    : const Color(0xFFF3E5D8),
                width: isSelected ? 1.2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isFullBleedImage)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: visual,
                      ),
                    ),
                  )
                else ...[
                  visual,
                  const SizedBox(height: 6),
                ],
                Padding(
                  padding: isFullBleedImage
                      ? const EdgeInsets.symmetric(horizontal: 5, vertical: 6)
                      : EdgeInsets.zero,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showSaleBadge)
            Positioned(
              top: -6,
              right: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFE53935),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Text(
                  'SALE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}