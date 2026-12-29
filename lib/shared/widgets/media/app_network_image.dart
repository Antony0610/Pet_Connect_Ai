import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Shared disk- + memory-cached network image widget powered by
/// [CachedNetworkImage] with tight default decode bounds and snappy fades.
class AppCachedImage extends StatelessWidget {
  const AppCachedImage({
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.memCacheWidth,
    this.memCacheHeight,
    this.placeholder,
    this.errorWidget,
    this.fadeInDuration = const Duration(milliseconds: 140),
    this.fadeOutDuration = const Duration(milliseconds: 100),
    super.key,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final WidgetBuilder? placeholder;
  final WidgetBuilder? errorWidget;
  final Duration fadeInDuration;
  final Duration fadeOutDuration;

  int? _resolveCacheDim(double? logical, int? explicit, double dpr) {
    if (explicit != null) return explicit;
    if (logical == null || !logical.isFinite || logical <= 0) return null;
    return (logical * dpr).round().clamp(32, 1600);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
    final cacheW = _resolveCacheDim(width, memCacheWidth, dpr);
    final cacheH = _resolveCacheDim(height, memCacheHeight, dpr);
    final scheme = Theme.of(context).colorScheme;

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: cacheW,
      memCacheHeight: cacheH,
      fadeInDuration: fadeInDuration,
      fadeOutDuration: fadeOutDuration,
      placeholder: (ctx, _) => placeholder != null
          ? placeholder!(ctx)
          : ColoredBox(color: scheme.surfaceContainerLow),
      errorWidget: (ctx, _, __) => errorWidget != null
          ? errorWidget!(ctx)
          : ColoredBox(
              color: scheme.surfaceContainerLow,
              child: Icon(
                Icons.broken_image_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }
}

/// Shared disk- + memory-cached [ImageProvider] for `CircleAvatar` and
/// `DecorationImage` slots.
ImageProvider<Object> cachedNetworkImageProvider(
  String url, {
  int? maxWidth,
  int? maxHeight,
}) {
  return CachedNetworkImageProvider(
    url,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
  );
}
