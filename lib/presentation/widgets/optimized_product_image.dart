import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class OptimizedProductImage extends StatelessWidget {
  final String imageUrl;
  final double width;
  final double height;
  final BoxFit fit;
  final String? heroTag;
  final VoidCallback? onImageLoaded;

  const OptimizedProductImage({
    Key? key,
    required this.imageUrl,
    this.width = 200,
    this.height = 200,
    this.fit = BoxFit.cover,
    this.heroTag,
    this.onImageLoaded,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Skip network jika URL invalid
    if (imageUrl.isEmpty || !imageUrl.startsWith('http')) {
      return _buildPlaceholder();
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      cacheManager: _getCacheManager(),

      // Placeholder: instant color + progress
      placeholder: (context, url) => _buildShimmerPlaceholder(),

      // Error fallback
      errorWidget: (context, url, error) {
        // Log error silently, don't show it to user
        debugPrint('⚠️ Image cache error for $imageUrl: $error');
        return _buildPlaceholder();
      },

      // Fade-in animation
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 200),

      // Build image dengan callback
      imageBuilder: (context, imageProvider) {
        onImageLoaded?.call();

        // Optional: Hero animation
        if (heroTag != null) {
          return Hero(
            tag: heroTag!,
            child: Image(
              image: imageProvider,
              fit: fit,
              width: width,
              height: height,
            ),
          );
        }

        return Image(
          image: imageProvider,
          fit: fit,
          width: width,
          height: height,
        );
      },
    );
  }

  // Shimmer placeholder untuk loading effect
  Widget _buildShimmerPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[300],
      child: Center(
        child: SizedBox(
          width: width * 0.6,
          height: height * 0.6,
          child: const CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
          ),
        ),
      ),
    );
  }

  // Placeholder saat offline atau error
  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[300],
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey[600],
        size: 40,
      ),
    );
  }

  // Cache manager dengan aggressive caching
  static CacheManager _getCacheManager() {
    return CacheManager(
      Config(
        'shaokao_product_images',
        stalePeriod: const Duration(days: 30),
        maxNrOfCacheObjects: 500, // Cache max 500 images
      ),
    );
  }
}
