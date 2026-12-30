import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/core/utils/qr_generator_helper.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/emergency_wallet_cache.dart';
import 'package:petconnect_ai/shared/widgets/avatar/user_avatar.dart';
import 'package:petconnect_ai/shared/widgets/buttons/app_button.dart';
import 'package:petconnect_ai/shared/widgets/cards/app_card.dart';

/// Modal bottom sheet / dialog displaying a pet's scannable Emergency QR Tag,
/// offline wallet medical alerts, microchip identifier, and one-tap emergency actions.
class PetEmergencyQrModal extends ConsumerWidget {
  const PetEmergencyQrModal({
    super.key,
    required this.pet,
  });

  final Pet pet;

  /// Convenience method to display the modal from any screen.
  static Future<void> show(BuildContext context, Pet pet) {
    HapticFeedback.mediumImpact();
    final isDesktop = AppBreakpoints.isDesktop(context.screenWidth);

    if (isDesktop) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: PetEmergencyQrModal(pet: pet),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PetEmergencyQrModal(pet: pet),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final prefs = ref.watch(sharedPreferencesProvider);
    final userId =
        profileAsync.valueOrNull?.id ??
        ref.read(supabaseClientProvider).auth.currentUser?.id ??
        '';

    // Opaque server-resolved ID only — avoid leaking owner PII or forgeable fields in QR URL.
    final qrPayload = QrCodeHelper.buildEmergencyUrl(pet.id);
    final ownerName = profileAsync.valueOrNull?.fullName ?? 'Pet Owner';
    final ownerEmail =
        profileAsync.valueOrNull?.email ?? 'emergency@petconnect.ai';
    final ownerPhone = profileAsync.valueOrNull?.phone?.trim();

    if (userId.isNotEmpty) {
      unawaited(
        EmergencyWalletCache.save(
          prefs,
          userId: userId,
          pet: pet,
          emergencyUrl: qrPayload,
          ownerName: ownerName,
          ownerPhone: ownerPhone,
        ),
      );
    }
    final cachedWallet = userId.isNotEmpty
        ? EmergencyWalletCache.load(prefs, userId: userId, petId: pet.id)
        : null;
    final allergies = pet.allergies.isNotEmpty
        ? pet.allergies
        : (cachedWallet?.allergies ?? const <String>[]);
    final chronicConditions = pet.chronicConditions.isNotEmpty
        ? pet.chronicConditions
        : (cachedWallet?.chronicConditions ?? const <String>[]);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxxl),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.md,
        bottom: context.viewPadding.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Drag handle
            Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            AppSpacing.vGapMd,

            // Header with emergency & offline wallet badges
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.emergency,
                            size: 14,
                            color: scheme.onErrorContainer,
                          ),
                          AppSpacing.hGapXs,
                          Text(
                            'EMERGENCY PASS',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: AppTypography.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.offline_pin_rounded,
                            size: 13,
                            color: Color(0xFF059669),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'OFFLINE WALLET',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF059669),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            AppSpacing.vGapSm,

            // Pet Summary Tile
            Row(
              children: [
                UserAvatar(
                  imageUrl: pet.imageUrl,
                  name: pet.name,
                  radius: 28,
                ),
                AppSpacing.hGapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pet.name,
                        style: context.textTheme.titleLarge?.copyWith(
                          fontWeight: AppTypography.bold,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        pet.breedLine,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppSpacing.vGapLg,

            // QR Code Display Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.06),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  PetQrCodeView(
                    data: qrPayload,
                    size: 190,
                    foregroundColor: Colors.black,
                    backgroundColor: Colors.white,
                    padding: 4,
                    interactive: true,
                  ),
                  AppSpacing.vGapSm,
                  Text(
                    'Tap to test or scan with any camera to view emergency profile',
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: Colors.black87,
                      fontWeight: AppTypography.medium,
                    ),
                  ),
                ],
              ),
            ),
            AppSpacing.vGapMd,

            // Microchip & Identity Details
            AppCard(
              isOutlined: true,
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMetaItem(
                    context,
                    label: 'Microchip ID',
                    value: pet.microchipId?.isNotEmpty == true
                        ? pet.microchipId!
                        : 'Unchipped',
                    icon: Icons.memory,
                  ),
                  Container(
                    height: 28,
                    width: 1,
                    color: scheme.outlineVariant,
                  ),
                  _buildMetaItem(
                    context,
                    label: 'Emergency Owner',
                    value: ownerName,
                    icon: Icons.person_outline,
                  ),
                ],
              ),
            ),
            AppSpacing.vGapSm,

            // Offline Medical Alerts Snapshot
            AppCard(
              isOutlined: true,
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.medical_information_outlined,
                        size: 16,
                        color: scheme.primary,
                      ),
                      AppSpacing.hGapXs,
                      Text(
                        'Offline Medical Summary',
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: AppTypography.bold,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Allergies: ${allergies.isNotEmpty ? allergies.join(", ") : "None recorded"}',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: allergies.isNotEmpty
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                      fontWeight: allergies.isNotEmpty
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Conditions: ${chronicConditions.isNotEmpty ? chronicConditions.join(", ") : "None recorded"}',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pet.showPhoneOnEmergencyQr
                        ? 'QR Phone Privacy: Shared on all scans'
                        : 'QR Phone Privacy: Hidden unless Lost Mode is active',
                    style: context.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            AppSpacing.vGapLg,

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: AppButton.outlined(
                    label: 'Share QR Link',
                    icon: Icons.share,
                    textColor: isDark ? Colors.white : scheme.primary,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      ExternalActions.shareText(
                        '🚨 ${pet.name}\'s Emergency PetConnect Pass:\n$qrPayload\n\nIf found, please contact: $ownerEmail',
                        subject: '${pet.name}\'s Emergency Pet Tag',
                      );
                    },
                  ),
                ),
                AppSpacing.hGapMd,
                Expanded(
                  child: AppButton.filled(
                    label: (ownerPhone != null && ownerPhone.isNotEmpty)
                        ? 'Call Guardian'
                        : 'No Phone Set',
                    icon: Icons.phone,
                    backgroundColor:
                        (ownerPhone != null && ownerPhone.isNotEmpty)
                        ? const Color(0xFF0F4C3A)
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    textColor: (ownerPhone != null && ownerPhone.isNotEmpty)
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    onPressed: (ownerPhone != null && ownerPhone.isNotEmpty)
                        ? () {
                            HapticFeedback.lightImpact();
                            ExternalActions.callPhoneNumber(ownerPhone);
                          }
                        : null,
                  ),
                ),
              ],
            ),
            AppSpacing.vGapSm,
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark
                      ? const Color(0xFF2DD4BF)
                      : scheme.primary,
                  side: BorderSide(
                    color: isDark
                        ? const Color(0xFF2DD4BF).withValues(alpha: 0.6)
                        : scheme.primary.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: const Text(
                  'Test QR Code / Open Emergency Web Page',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                onPressed: () => PetQrCodeView.showQrActionSheet(
                  context,
                  qrPayload,
                  title: '🚨 Emergency Pass: ${pet.name}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaItem(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
  }) {
    final scheme = context.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: scheme.primary),
        AppSpacing.hGapXs,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: context.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
            Text(
              value,
              style: context.textTheme.bodySmall?.copyWith(
                fontWeight: AppTypography.semiBold,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
