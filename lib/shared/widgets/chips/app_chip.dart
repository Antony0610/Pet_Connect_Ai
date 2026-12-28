import 'package:flutter/material.dart';

import 'package:petconnect_ai/core/theme/component_tokens/chip_tokens.dart';

/// Visual variants for [AppChip].
enum AppChipVariant { filled, outlined }

/// The canonical chip for PetConnect AI.
///
/// Displays a compact label with an optional leading icon or avatar, a delete
/// action, and tap handling. Colors come from the active [ColorScheme].
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    this.variant = AppChipVariant.filled,
    this.icon,
    this.avatar,
    this.onTap,
    this.onDeleted,
    this.isSelected = false,
    this.backgroundColor,
    this.textColor,
    super.key,
  });

  final String label;
  final AppChipVariant variant;
  final IconData? icon;
  final Widget? avatar;
  final VoidCallback? onTap;
  final VoidCallback? onDeleted;
  final bool isSelected;
  final Color? backgroundColor;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedBg = backgroundColor ?? colorScheme.primaryContainer;
    final selectedFg = textColor ?? colorScheme.onPrimaryContainer;
    final effectiveFg = isSelected
        ? selectedFg
        : (textColor ?? colorScheme.onSurfaceVariant);

    final labelWidget = Text(
      label,
      style: TextStyle(
        color: effectiveFg,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
      ),
    );

    if (variant == AppChipVariant.outlined) {
      return RawChip(
        label: labelWidget,
        selected: isSelected,
        backgroundColor: backgroundColor,
        selectedColor: selectedBg,
        checkmarkColor: selectedFg,
        onSelected: onTap != null ? (_) => onTap!() : null,
        avatar: _buildLeading(effectiveFg),
        deleteIcon: onDeleted != null
            ? Icon(Icons.close, size: ChipTokens.iconSize, color: effectiveFg)
            : null,
        onDeleted: onDeleted,
        side: BorderSide(
          color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      );
    }

    return FilterChip(
      label: labelWidget,
      selected: isSelected,
      backgroundColor: backgroundColor,
      selectedColor: selectedBg,
      checkmarkColor: selectedFg,
      onSelected: onTap != null ? (_) => onTap!() : null,
      avatar: _buildLeading(effectiveFg),
      deleteIcon: onDeleted != null
          ? Icon(Icons.close, size: ChipTokens.iconSize, color: effectiveFg)
          : null,
      onDeleted: onDeleted,
    );
  }

  Widget? _buildLeading(Color iconColor) {
    if (avatar != null) return avatar;
    if (icon != null) {
      return Icon(icon, size: ChipTokens.iconSize, color: iconColor);
    }
    return null;
  }
}
