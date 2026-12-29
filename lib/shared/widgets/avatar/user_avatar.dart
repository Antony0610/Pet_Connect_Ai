import 'package:flutter/material.dart';
import 'package:petconnect_ai/shared/widgets/media/app_network_image.dart';

/// A circular avatar displaying a user image, initials, or a default icon.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    this.imageUrl,
    this.initials,
    this.name,
    this.size = 40,
    this.radius,
    this.backgroundColor,
    super.key,
  });

  final String? imageUrl;
  final String? initials;
  final String? name;
  final double size;
  final double? radius;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveBackgroundColor =
        backgroundColor ?? colorScheme.primaryContainer;
    final effectiveForegroundColor = backgroundColor != null
        ? (ThemeData.estimateBrightnessForColor(backgroundColor!) ==
                  Brightness.dark
              ? Colors.white
              : const Color(0xFF171916))
        : colorScheme.onPrimaryContainer;
    final effectiveSize = radius != null ? radius! * 2 : size;
    final effectiveInitials =
        initials ??
        (name != null && name!.isNotEmpty ? name![0].toUpperCase() : null);

    Widget fallback() {
      if (effectiveInitials != null && effectiveInitials.isNotEmpty) {
        return Text(
          effectiveInitials,
          style: TextStyle(
            color: effectiveForegroundColor,
            fontSize: effectiveSize * 0.4,
            fontWeight: FontWeight.w600,
          ),
        );
      }
      return Icon(
        Icons.person_rounded,
        size: effectiveSize * 0.6,
        color: effectiveForegroundColor,
      );
    }

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: effectiveSize / 2,
        backgroundColor: effectiveBackgroundColor,
        child: ClipOval(
          child: SizedBox.square(
            dimension: effectiveSize,
            child: AppCachedImage(
              imageUrl: imageUrl!,
              width: effectiveSize,
              height: effectiveSize,
              fit: BoxFit.cover,
              errorWidget: (_) => Center(child: fallback()),
            ),
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: effectiveSize / 2,
      backgroundColor: effectiveBackgroundColor,
      child: fallback(),
    );
  }
}
