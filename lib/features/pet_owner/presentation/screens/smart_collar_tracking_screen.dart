import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/core/theme/tokens/app_icon_sizes.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/collar_widgets.dart';
import 'package:petconnect_ai/features/smart_collar/domain/entities/collar_device.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

/// **Live GPS Tracking** — `/owner/collar/tracking`.
///
/// A live map hero over the current-location detail grid, a safe-zone status
/// banner and the primary "Get directions" action. Composes the frozen collar
/// primitives; every value is token-driven so one tree serves both themes.
class SmartCollarTrackingScreen extends ConsumerStatefulWidget {
  const SmartCollarTrackingScreen({super.key});

  @override
  ConsumerState<SmartCollarTrackingScreen> createState() =>
      _SmartCollarTrackingScreenState();
}

class _SmartCollarTrackingScreenState
    extends ConsumerState<SmartCollarTrackingScreen> {
  int _recenterTrigger = 0;

  void _showLocationHistorySheet(
    BuildContext context,
    String collarId,
    String petName,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        builder: (ctx, scrollCtrl) => Consumer(
          builder: (ctx, sheetRef, _) {
            final historyAsync = sheetRef.watch(
              collarLocationHistoryProvider(collarId),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text(
                    '$petName’s Location History',
                    style: ctx.textTheme.titleMedium?.copyWith(
                      fontWeight: AppTypography.semiBold,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: historyAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load GPS history: $err',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    data: (items) {
                      if (items.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No GPS waypoints recorded for this collar yet.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final g = items[i];
                          final t = g.gpsTimestamp.toLocal();
                          final hh = t.hour.toString().padLeft(2, '0');
                          final mm = t.minute.toString().padLeft(2, '0');
                          return ListTile(
                            leading: Icon(
                              g.isOfflineTelemetry
                                  ? Icons.cloud_off_rounded
                                  : Icons.location_on_rounded,
                              color: ctx.colorScheme.primary,
                            ),
                            title: Text(
                              '${g.latitude.toStringAsFixed(5)}, ${g.longitude.toStringAsFixed(5)}',
                            ),
                            subtitle: Text(
                              '$hh:$mm • ${g.isOfflineTelemetry ? 'Buffered' : 'Live GPS'}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Directions',
                              icon: const Icon(Icons.directions_rounded),
                              onPressed: () =>
                                  ExternalActions.openMapDirections(
                                    latitude: g.latitude,
                                    longitude: g.longitude,
                                    label: '$petName ($hh:$mm)',
                                    context: ctx,
                                  ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final width = context.screenWidth;
    final margin = _horizontalMargin(width);
    final isWide = width >= AppBreakpoints.tablet;

    final selectedPet = ref.watch(selectedPetProvider);
    final petName = selectedPet?.name ?? 'Companion';
    final petsAsync = ref.watch(petsProvider);

    final collarsAsync = ref.watch(registeredCollarsProvider);
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;

    final defaultLat = profile?.latitude ?? 10.0;
    final defaultLng = profile?.longitude ?? 76.0;

    final collars = collarsAsync.valueOrNull ?? [];
    final matchingCollars = collars.where((c) => c.petId == selectedPet?.id);
    final CollarDevice? collar = matchingCollars.isNotEmpty
        ? matchingCollars.first
        : null;

    final gpsStreamAsync = collar != null
        ? ref.watch(liveGpsLocationStreamProvider(collar.id))
        : null;
    final latestGps = gpsStreamAsync?.valueOrNull;

    final double lat = latestGps?.latitude ?? defaultLat;
    final double lng = latestGps?.longitude ?? defaultLng;

    final locationText = collar != null
        ? (gpsStreamAsync?.when(
                data: (gps) =>
                    'Lat: ${gps.latitude.toStringAsFixed(4)}, Lng: ${gps.longitude.toStringAsFixed(4)} (${gps.isOfflineTelemetry ? "Buffered" : "Live"})',
                loading: () => 'Receiving Realtime GPS Telemetry…',
                error: (_, __) => 'Collar GPS Standby',
              ) ??
              'Collar GPS Standby')
        : 'No Collar Connected (Standby)';

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: collarAppBar(
        context,
        title: 'Live Tracking',
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location_rounded),
            tooltip: 'Center on $petName',
            onPressed: () => setState(() => _recenterTrigger++),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.maxContentWidth,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                margin,
                AppSpacing.md,
                margin,
                AppSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Pet Switcher
                  petsAsync.maybeWhen(
                    data: (pets) {
                      if (pets.isEmpty) return const SizedBox.shrink();
                      final selectedId = selectedPet?.id ?? pets.first.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final p in pets) ...[
                                Padding(
                                  padding: const EdgeInsets.only(
                                    right: AppSpacing.sm,
                                  ),
                                  child: FilterChip(
                                    avatar: CircleAvatar(
                                      backgroundImage:
                                          (p.imageUrl != null &&
                                              p.imageUrl!.isNotEmpty)
                                          ? NetworkImage(p.imageUrl!)
                                          : null,
                                      child:
                                          (p.imageUrl == null ||
                                              p.imageUrl!.isEmpty)
                                          ? const Icon(Icons.pets, size: 14)
                                          : null,
                                    ),
                                    label: Text(p.name),
                                    selected: p.id == selectedId,
                                    onSelected: (selected) {
                                      if (selected) {
                                        ref
                                            .read(
                                              selectedPetIdProvider.notifier,
                                            )
                                            .state = p
                                            .id;
                                      }
                                    },
                                    selectedColor: scheme.primaryContainer,
                                    checkmarkColor: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                    orElse: () => const SizedBox.shrink(),
                  ),
                  CollarMapPreview(
                    locationLabel: locationText,
                    latitude: lat,
                    longitude: lng,
                    petName: petName,
                    recenterTrigger: _recenterTrigger,
                    height: isWide ? 380 : 300,
                    onTap: () => context.showSnackbar(
                      collar != null
                          ? 'Interactive GPS Tracking Active'
                          : 'Pair a Smart Collar to activate realtime GPS tracking',
                    ),
                  ),
                  AppSpacing.vGapMd,
                  if (collar != null) ...[
                    _TelemetryStatusBanner(
                      petName: petName,
                      hasLiveFix: latestGps != null,
                      isOffline: latestGps?.isOfflineTelemetry ?? false,
                      recordedAt: latestGps?.gpsTimestamp,
                    ),
                    AppSpacing.vGapLg,
                    Text(
                      'Location Details',
                      style: context.textTheme.titleLarge?.copyWith(
                        fontWeight: AppTypography.semiBold,
                      ),
                    ),
                    AppSpacing.vGapSm,
                    _DetailGrid(
                      isWide: isWide,
                      connectivity: collar.connectivityType,
                      battery: '${collar.batteryPercentage}%',
                      status: latestGps == null
                          ? 'Awaiting Fix'
                          : (latestGps.isOfflineTelemetry
                                ? 'Buffered'
                                : 'Live GPS'),
                      lastSync: latestGps != null
                          ? '${latestGps.gpsTimestamp.hour.toString().padLeft(2, '0')}:${latestGps.gpsTimestamp.minute.toString().padLeft(2, '0')}'
                          : 'No fix yet',
                    ),
                    AppSpacing.vGapLg,
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Get Directions',
                            icon: Icons.directions_rounded,
                            borderRadius: AppRadius.brPill,
                            onPressed: () => ExternalActions.openMapDirections(
                              latitude: lat,
                              longitude: lng,
                              label: '$petName Live Location',
                              context: context,
                            ),
                          ),
                        ),
                        AppSpacing.hGapSm,
                        IconButton.outlined(
                          onPressed: () => _showLocationHistorySheet(
                            context,
                            collar.id,
                            petName,
                          ),
                          icon: const Icon(
                            Icons.history_rounded,
                            size: AppIconSizes.md,
                          ),
                          tooltip: 'Location history',
                        ),
                      ],
                    ),
                  ] else ...[
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        children: [
                          Icon(
                            Icons.wifi_off_rounded,
                            size: 40,
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.6,
                            ),
                          ),
                          AppSpacing.vGapSm,
                          Text(
                            'No Smart Collar Connected',
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: AppTypography.bold,
                            ),
                          ),
                          AppSpacing.vGapXs,
                          Text(
                            'Pair a smart GPS collar to view realtime coordinates, movement heatmaps, and geofence alerts.',
                            textAlign: TextAlign.center,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          AppSpacing.vGapMd,
                          FilledButton.icon(
                            onPressed: () =>
                                context.push(RoutePaths.ownerCollarSettings),
                            icon: const Icon(Icons.add_link_rounded),
                            label: const Text('Pair Smart Collar'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _horizontalMargin(double width) {
    if (width < AppBreakpoints.tablet) return AppSpacing.marginMobile;
    if (width < AppBreakpoints.desktop) return AppSpacing.marginTablet;
    return AppSpacing.marginDesktop;
  }
}

// __CONT_1__
/// Honest telemetry status banner reflecting whether a real GPS fix exists.
class _TelemetryStatusBanner extends StatelessWidget {
  const _TelemetryStatusBanner({
    required this.petName,
    required this.hasLiveFix,
    required this.isOffline,
    this.recordedAt,
  });

  final String petName;
  final bool hasLiveFix;
  final bool isOffline;
  final DateTime? recordedAt;

  @override
  Widget build(BuildContext context) {
    final palette = PortalPalettes.of(AppPortal.petOwner);
    final scheme = context.colorScheme;
    final brightness = context.theme.brightness;

    final bgColor = hasLiveFix && !isOffline
        ? palette.accentContainer(brightness)
        : scheme.surfaceContainerHigh;
    final fgColor = hasLiveFix && !isOffline
        ? palette.onAccentContainer(brightness)
        : scheme.onSurface;

    final title = hasLiveFix
        ? (isOffline
              ? 'Showing buffered GPS location for $petName'
              : 'Live GPS fix received for $petName')
        : 'Waiting for first GPS fix from $petName\'s collar';
    final subtitle = recordedAt != null
        ? 'Recorded at ${recordedAt!.hour.toString().padLeft(2, '0')}:${recordedAt!.minute.toString().padLeft(2, '0')} · Move outdoors for best accuracy'
        : 'No coordinates reported yet. Map centers on your profile location.';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: bgColor, borderRadius: AppRadius.brCard),
      child: Row(
        children: [
          Icon(
            hasLiveFix ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
            color: fgColor,
            size: AppIconSizes.md,
          ),
          AppSpacing.hGapSm,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: fgColor,
                    fontWeight: AppTypography.semiBold,
                  ),
                ),
                Text(
                  subtitle,
                  style: context.textTheme.bodySmall?.copyWith(color: fgColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One labelled current-location fact.
class _Detail {
  const _Detail(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;
}

/// A responsive grid of real collar telemetry details.
class _DetailGrid extends StatelessWidget {
  const _DetailGrid({
    required this.isWide,
    required this.connectivity,
    required this.battery,
    required this.status,
    required this.lastSync,
  });

  final bool isWide;
  final String connectivity;
  final String battery;
  final String status;
  final String lastSync;

  @override
  Widget build(BuildContext context) {
    final details = [
      _Detail(Icons.router_rounded, 'Link', connectivity),
      _Detail(Icons.battery_charging_full_rounded, 'Battery', battery),
      _Detail(Icons.satellite_alt_rounded, 'Fix Status', status),
      _Detail(Icons.schedule_rounded, 'Last Fix', lastSync),
    ];

    return GridView.count(
      crossAxisCount: isWide ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.5,
      children: [
        for (final d in details)
          CollarStatTile(icon: d.icon, label: d.label, value: d.value),
      ],
    );
  }
}
