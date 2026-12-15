import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../collections/collection_page.dart';

const Color _brandOrange = Color(0xFFFF4D00);

enum BannerMediaType { image, video }

class _BannerSlide {
  final String source; // URL ('https://...') ya Asset ('assets/...')
  final BannerMediaType type;
  final String heading;
  final String subtitle;
  final String buttonText;
  final String handle;
  final String collectionTitle;

  const _BannerSlide({
    required this.source,
    required this.type,
    this.heading = '',
    this.subtitle = '',
    this.buttonText = '',
    this.handle = '',
    this.collectionTitle = '',
  });

  bool get isNetwork =>
      source.startsWith('http://') || source.startsWith('https://');

  bool get hasOverlayText =>
      heading.isNotEmpty || subtitle.isNotEmpty || buttonText.isNotEmpty;
}

class BannerSlider extends StatefulWidget {
  const BannerSlider({super.key});

  @override
  State<BannerSlider> createState() => _BannerSliderState();
}

class _BannerSliderState extends State<BannerSlider> {
  final PageController _pageController = PageController();
  Timer? _timer;
  int _currentIndex = 0;

  // Har slide par apna Video/Image (URL ya Asset) aur upar ka Text set kar sakte hain.
  // Agar kisi image banner par pehle se text bana hua ho, toh heading/subtitle khaali chhod dein.
  static const List<_BannerSlide> _customBanners = [
    // 1. VIDEO (URL) + Reference Screenshot jaisa Text Overlay
    // _BannerSlide(
    //   source:
    //   'https://cdn.shopify.com/videos/c/o/v/f9cd234928354b7bbd9751fc50ae11dd.mp4',
    //   type: BannerMediaType.video,
    //   heading:
    //   'Bringing a Century of Industrial Excellence into the World of Safety Equipment',
    //   subtitle:
    //   'A CUTTING-EDGE, FULLY VERTICALLY INTEGRATED COMPANY, FROM YARN EXTRUSION TO THE FINAL PRODUCT.',
    //   buttonText: 'Explore Our Products',
    //   handle: 'rope-access',
    //   collectionTitle: 'Rope Access',
    // ),
    _BannerSlide(
      source: 'https://throttlexindia.com/cdn/shop/files/banner-new-image.jpg',
      type: BannerMediaType.image,
      handle: 'enfield-kits',
      collectionTitle: 'Enfield Kits',
    ),

    // 2. IMAGE (URL) + Text Overlay Example (uncomment karke apna URL lagayein)
    // _BannerSlide(
    //   source: 'https://cdn.shopify.com/s/files/.../banner1.jpg',
    //   type: BannerMediaType.image,
    //   heading: 'Engineered for Extreme Heights & Rescue Operations',
    //   subtitle: 'CERTIFIED ROPES & HARDWARE BUILT FOR MAXIMUM SAFETY.',
    //   buttonText: 'Shop Collection',
    //   handle: 'ice-climbing',
    //   collectionTitle: 'Ice Climbing',
    // ),

    // 3. IMAGE (LOCAL ASSET) Example (assets/images/ mein file rakh kar uncomment karein)
    // _BannerSlide(
    //   source: 'assets/images/banner1.jpg',
    //   type: BannerMediaType.image,
    //   heading: 'Trusted Arborist & Tree Care Gear',
    //   subtitle: 'HIGH-STRENGTH ROPES FOR PROFESSIONAL RIGGING.',
    //   buttonText: 'Explore Now',
    //   handle: 'arborist-tree-care',
    //   collectionTitle: 'Arborist & Tree Care',
    // ),

    // 4. VIDEO (LOCAL ASSET) Example (assets/videos/ mein file rakh kar uncomment karein)
    // _BannerSlide(
    //   source: 'assets/videos/promo.mp4',
    //   type: BannerMediaType.video,
    //   heading: 'Built for Adventure & Caving',
    //   subtitle: 'DURABLE PERFORMANCE IN EVERY CONDITION.',
    //   buttonText: 'View Products',
    //   handle: 'caving',
    //   collectionTitle: 'Caving',
    // ),
  ];

  @override
  void initState() {
    super.initState();
    _scheduleNextSlide();
  }

  void _scheduleNextSlide() {
    _timer?.cancel();
    if (_customBanners.length <= 1) return;

    _timer = Timer(const Duration(seconds: 3), () {
      if (!mounted || !_pageController.hasClients) return;
      final nextPage = (_currentIndex + 1) % _customBanners.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  void _openSlideTarget(_BannerSlide slide) {
    if (slide.handle.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionPage(
          collectionHandle: slide.handle,
          collectionTitle: slide.collectionTitle.isNotEmpty
              ? slide.collectionTitle
              : slide.buttonText,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildImageSlide(_BannerSlide slide) {
    if (slide.isNetwork) {
      return Image.network(
        slide.source,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const ColoredBox(
          color: Color(0xFF222222),
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              size: 40,
              color: Colors.white54,
            ),
          ),
        ),
      );
    }

    return Image.asset(
      slide.source,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const ColoredBox(
        color: Color(0xFF222222),
        child: Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 40,
            color: Colors.white54,
          ),
        ),
      ),
    );
  }

  Widget _buildTextOverlay(_BannerSlide slide) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x4D000000),
            Color(0x66000000),
            Color(0x80000000),
          ],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (slide.heading.isNotEmpty)
            Text(
              slide.heading,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                height: 1.22,
                fontWeight: FontWeight.w800,
                shadows: [
                  Shadow(
                    color: Color(0x99000000),
                    blurRadius: 6,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          if (slide.subtitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x73000000),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                slide.subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8.8,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.7,
                ),
              ),
            ),
          ],
          if (slide.buttonText.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _openSlideTarget(slide),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x26000000),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.white, width: 1.1),
                ),
                child: Text(
                  slide.buttonText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_customBanners.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PageView.builder(
                controller: _pageController,
                itemCount: _customBanners.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                  _scheduleNextSlide();
                },
                itemBuilder: (context, index) {
                  final slide = _customBanners[index];
                  return GestureDetector(
                    onTap: () => _openSlideTarget(slide),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        slide.type == BannerMediaType.video
                            ? _BannerVideoSlide(
                          source: slide.source,
                          isNetwork: slide.isNetwork,
                        )
                            : _buildImageSlide(slide),
                        if (slide.hasOverlayText) _buildTextOverlay(slide),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_customBanners.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_customBanners.length, (index) {
                final bool isActive = index == _currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: isActive ? 20 : 6,
                  decoration: BoxDecoration(
                    color: isActive ? _brandOrange : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerVideoSlide extends StatefulWidget {
  final String source;
  final bool isNetwork;

  const _BannerVideoSlide({
    required this.source,
    required this.isNetwork,
  });

  @override
  State<_BannerVideoSlide> createState() => _BannerVideoSlideState();
}

class _BannerVideoSlideState extends State<_BannerVideoSlide> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isMuted = true;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    try {
      _controller = widget.isNetwork
          ? VideoPlayerController.networkUrl(Uri.parse(widget.source))
          : VideoPlayerController.asset(widget.source);

      await _controller.initialize();
      await _controller.setLooping(true);
      await _controller.setVolume(0);
      await _controller.play();

      if (!mounted) return;
      setState(() => _isInitialized = true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    }
  }

  void _toggleMute() {
    if (!_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
      _controller.setVolume(_isMuted ? 0 : 1);
    });
  }

  @override
  void dispose() {
    if (_isInitialized || !_hasError) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return const ColoredBox(
        color: Color(0xFF1F1F1F),
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: Colors.white54,
            size: 40,
          ),
        ),
      );
    }

    if (!_isInitialized) {
      return const ColoredBox(
        color: Color(0xFF111111),
        child: Center(
          child: CircularProgressIndicator(color: _brandOrange),
        ),
      );
    }

    final size = _controller.value.size;
    final width = size.width > 0 ? size.width : 16.0;
    final height = size.height > 0 ? size.height : 9.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.black,
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: width,
              height: height,
              child: VideoPlayer(_controller),
            ),
          ),
        ),
        Positioned(
          right: 10,
          bottom: 10,
          child: GestureDetector(
            onTap: _toggleMute,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Color(0x99000000),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isMuted ? Icons.volume_off : Icons.volume_up,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}