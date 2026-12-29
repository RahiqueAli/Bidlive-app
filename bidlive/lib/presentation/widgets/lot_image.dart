import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// User-selected photos, and existing hosted images.
class LotImage extends StatelessWidget {
  const LotImage(
      {super.key,
      required this.imageUrl,
      required this.fit,
      this.placeholder,
      required this.errorWidget});
  final String imageUrl;
  final BoxFit fit;
  final Widget Function(BuildContext, String)? placeholder;
  final Widget Function(BuildContext, String, Object) errorWidget;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.startsWith('data:image/')) {
      try {
        return Image.memory(UriData.parse(imageUrl).contentAsBytes(),
            fit: fit,
            errorBuilder: (context, error, _) =>
                errorWidget(context, imageUrl, error));
      } on FormatException catch (e) {
        return errorWidget(context, imageUrl, e);
      }
    }
    if (imageUrl.isEmpty)
      return errorWidget(context, imageUrl, 'Missing image');
    return CachedNetworkImage(
        imageUrl: imageUrl,
        fit: fit,
        placeholder: placeholder,
        errorWidget: errorWidget);
  }
}
