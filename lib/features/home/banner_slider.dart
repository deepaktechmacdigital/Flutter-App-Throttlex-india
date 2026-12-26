import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../collections/collection_page.dart';

const Color _brandOrange = Color(0xFFFF4D00);

enum BannerMediaType { image, video }

class _BannerSlide {
  final String source; // URL ('https://...') ya Asset ('assets/...')
  final BannerMediaType type;
  final String handle;
  final String collectionTitle;

  const _BannerSlide({
    required this.source,
    required this.type,
    this.handle = '',
    this.collectionTitle = '',
  });

  bool get isNetwork =>
      source.startsWith('http://') || source.startsWith('https://');
}

class BannerSlider extends StatefulWidget {
  const BannerSlider({super.key});

  @override
  State<BannerSlider> createState() => _BannerSliderState();
}

class _BannerSliderState extends State<BannerSlider>
    with AutomaticKeepAliveClientMixin {
  static final Set<String> _loadedSources = <String>{};

  final PageController _pageController = PageController();
  Timer? _timer;
  int _currentIndex = 0;

  @override
  bool get wantKeepAlive => true;

  static const List<_BannerSlide> _customBanners = [
    _BannerSlide(
      source: 'assets/images/banner_1.png',
      type: BannerMediaType.image,
      handle: 'ktm-kits',
      collectionTitle: 'KTM Kits',
    ),
    _BannerSlide(
      source: 'assets/images/banner_2.png',
      type: BannerMediaType.image,
      handle: 'enfield-kits',
      collectionTitle: 'Enfield Kits',
    ),
    _BannerSlide(
      source: 'assets/images/banner_3.png',
      type: BannerMediaType.image,
      handle: 'dominar',
      collectionTitle: 'Dominar',
    ),
    _BannerSlide(
      source: 'assets/images/banner_4.png',
      type: BannerMediaType.image,
      handle: 'pulsar',
      collectionTitle: 'Pulsar',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _scheduleNextSlide();
  }

  void _scheduleNextSlide() {
    _timer?.cancel();
    if (_customBanners.length <= 1) return;

    _timer = Timer(const Duration(milliseconds: 3500), () {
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
          collectionTitle: slide.collectionTitle,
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

  void _markSourceLoaded(String source) {
    if (_loadedSources.contains(source)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_loadedSources.contains(source)) {
        _loadedSources.add(source);
      }
    });
  }

  Widget _buildImageSlide(_BannerSlide slide) {
    final bool alreadyLoaded = _loadedSources.contains(slide.source);

    if (slide.isNetwork) {
      return Image.network(
        slide.source,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            _markSourceLoaded(slide.source);
            return child;
          }
          if (alreadyLoaded) return child;
          return const _BannerShimmerBox();
        },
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
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          _markSourceLoaded(slide.source);
          return child;
        }
        if (alreadyLoaded) return child;
        return const _BannerShimmerBox();
      },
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_customBanners.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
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
                  return _KeepAliveBannerSlide(
                    key: ValueKey('banner_slide_${slide.source}'),
                    child: GestureDetector(
                      onTap: () => _openSlideTarget(slide),
                      child: slide.type == BannerMediaType.video
                          ? _BannerVideoSlide(
                        source: slide.source,
                        isNetwork: slide.isNetwork,
                        onInitialized: () => _markSourceLoaded(slide.source),
                        alreadyLoaded: _loadedSources.contains(slide.source),
                      )
                          : _buildImageSlide(slide),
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

class _KeepAliveBannerSlide extends StatefulWidget {
  final Widget child;

  const _KeepAliveBannerSlide({
    super.key,
    required this.child,
  });

  @override
  State<_KeepAliveBannerSlide> createState() => _KeepAliveBannerSlideState();
}

class _KeepAliveBannerSlideState extends State<_KeepAliveBannerSlide>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _BannerShimmerBox extends StatefulWidget {
  const _BannerShimmerBox();

  @override
  State<_BannerShimmerBox> createState() => _BannerShimmerBoxState();
}

class _BannerShimmerBoxState extends State<_BannerShimmerBox>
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
        width: double.infinity,
        height: double.infinity,
        color: const Color(0xFFE5E7EB),
      ),
    );
  }
}

class _BannerVideoSlide extends StatefulWidget {
  final String source;
  final bool isNetwork;
  final bool alreadyLoaded;
  final VoidCallback? onInitialized;

  const _BannerVideoSlide({
    required this.source,
    required this.isNetwork,
    this.alreadyLoaded = false,
    this.onInitialized,
  });

  @override
  State<_BannerVideoSlide> createState() => _BannerVideoSlideState();
}

class _BannerVideoSlideState extends State<_BannerVideoSlide>
    with AutomaticKeepAliveClientMixin {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isMuted = true;

  @override
  bool get wantKeepAlive => true;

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
      widget.onInitialized?.call();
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
    super.build(context);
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
      if (widget.alreadyLoaded) {
        return const ColoredBox(color: Color(0xFF111111));
      }
      return const _BannerShimmerBox();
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