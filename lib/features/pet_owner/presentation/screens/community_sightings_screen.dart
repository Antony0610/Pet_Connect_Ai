import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_widgets.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_app_bar.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

/// Tactically displays community sighting reports, AI-driven probability clusters,
/// and live location coordinates for missing pets backed by Supabase `lost_pet_sightings`.
class CommunitySightingsScreen extends ConsumerStatefulWidget {
  const CommunitySightingsScreen({super.key});

  @override
  ConsumerState<CommunitySightingsScreen> createState() =>
      _CommunitySightingsScreenState();
}

class _CommunitySightingsScreenState
    extends ConsumerState<CommunitySightingsScreen> {
  static const double _maxContentWidth = 1000;
  String _selectedFilter = 'Nearby';

  final List<String> _filters = const ['Nearby', 'Recent', 'Verified'];

  void _openSubmitSightingDialog(Pet? pet) {
    final locCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.add_location_alt_outlined,
                    color: Colors.teal,
                  ),
                  AppSpacing.hGapSm,
                  Text(
                    'Report a Sighting',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              AppSpacing.vGapMd,
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                  labelText: 'Location / Landmark',
                  hintText: 'e.g. Near City Park entrance, Main St.',
                  prefixIcon: Icon(Icons.place_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              AppSpacing.vGapMd,
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Sighting Notes & Description',
                  hintText:
                      'e.g. Spotted near the fountain, looked calm, wearing collar...',
                  border: OutlineInputBorder(),
                ),
              ),
              AppSpacing.vGapLg,
              FilledButton.icon(
                onPressed: () async {
                  if (pet == null) {
                    context.showSnackbar('Please select a pet first.');
                    return;
                  }
                  final locText = locCtrl.text.trim();
                  if (locText.isEmpty) {
                    context.showSnackbar(
                      'Please enter a location or landmark.',
                    );
                    return;
                  }

                  final activeAlert = ref
                      .read(activeLostAlertProvider(pet.id))
                      .valueOrNull;
                  final profile = ref
                      .read(currentUserProfileProvider)
                      .valueOrNull;
                  final lat =
                      (activeAlert?['latitude'] as num?)?.toDouble() ??
                      profile?.latitude;
                  final lng =
                      (activeAlert?['longitude'] as num?)?.toDouble() ??
                      profile?.longitude;
                  if (lat == null || lng == null) {
                    context.showSnackbar(
                      'Location coordinates are unavailable. Please set your city/location in your profile first.',
                    );
                    return;
                  }

                  Navigator.of(ctx).pop();
                  await HapticFeedback.mediumImpact();

                  try {
                    final repo = ref.read(petRepositoryProvider);
                    final result = await repo.submitSighting(
                      petId: pet.id,
                      latitude: lat,
                      longitude: lng,
                      locationName: locText,
                      note: noteCtrl.text.trim().isNotEmpty
                          ? noteCtrl.text.trim()
                          : 'Sighting reported by community member',
                    );
                    if (!mounted) return;
                    final error = result.fold<String?>(
                      (f) => f.message,
                      (_) => null,
                    );
                    if (error != null) {
                      context.showSnackbar('Failed to submit sighting: $error');
                      return;
                    }
                    ref.invalidate(communitySightingsProvider(pet.id));
                    context.showSnackbar(
                      '✅ Sighting report submitted successfully! Thank you for helping.',
                    );
                  } catch (e) {
                    if (mounted) {
                      context.showSnackbar('Failed to submit sighting: $e');
                    }
                  }
                },
                icon: const Icon(Icons.send_rounded),
                label: const Text('Submit Sighting Report'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selectedPet = ref.watch(selectedPetProvider);
    final allPets = ref.watch(petsProvider).asData?.value;
    final pet =
        selectedPet ??
        (allPets != null && allPets.isNotEmpty ? allPets.first : null);
    final petName = pet?.name ?? 'Companion';
    final petId = pet?.id ?? '';

    final sightingsAsync = ref.watch(communitySightingsProvider(petId));

    return Scaffold(
      appBar: OwnerGlassAppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => GoRouter.of(context).pop(),
        ),
        title: Text(
          'Community Sightings',
          style: theme.textTheme.titleMedium?.copyWith(
            color: scheme.primary,
            fontWeight: AppTypography.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_location_alt_outlined),
            tooltip: 'Report Sighting',
            onPressed: () => _openSubmitSightingDialog(pet),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSubmitSightingDialog(pet),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Report Sighting'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Banner Description ──────────────────────────────
                Text(
                  "Recent community reports matching $petName's description in your area. AI analysis suggests a high-probability corridor.",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.vGapMd,

                // ── Filter Chips Row ────────────────────────────────
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _filters.map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(filter),
                          selected: isSelected,
                          selectedColor: scheme.primary,
                          backgroundColor: scheme.surfaceContainerHigh,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? scheme.onPrimary
                                : scheme.onSurface,
                            fontWeight: AppTypography.semiBold,
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedFilter = filter);
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                AppSpacing.vGapLg,

                // ── AI Cluster Match Banner & Triangulation Map ─────
                sightingsAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (sightings) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildAiClusterCard(theme, scheme, sightings, petName),
                      if (_extractGeoPoints(sightings).isNotEmpty) ...[
                        AppSpacing.vGapMd,
                        _buildTriangulationMapCard(theme, scheme, sightings),
                      ],
                    ],
                  ),
                ),
                AppSpacing.vGapLg,

                // ── Sightings Feed List ────────────────────────────
                Text(
                  'Verified Sighting Feed',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: AppTypography.bold,
                  ),
                ),
                AppSpacing.vGapSm,

                sightingsAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (e, _) => AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text('Error loading sightings: $e'),
                  ),
                  data: (sightings) {
                    if (sightings.isEmpty) {
                      return _buildEmptySightingsView(
                        theme,
                        scheme,
                        petName,
                        pet,
                      );
                    }

                    return Column(
                      children: sightings
                          .map(
                            (s) =>
                                _buildSightingCard(context, theme, scheme, s),
                          )
                          .toList(),
                    );
                  },
                ),

                AppSpacing.vGapXl,
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<LatLng> _extractGeoPoints(List<Map<String, dynamic>> sightings) {
    final pts = <LatLng>[];
    // Chronological order (oldest -> latest) so corridor polyline shows movement.
    for (final s in sightings.reversed) {
      final lat = (s['latitude'] as num?)?.toDouble();
      final lng = (s['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;
      if (lat.abs() < 0.001 && lng.abs() < 0.001) continue;
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      pts.add(LatLng(lat, lng));
    }
    return pts;
  }

  Widget _buildTriangulationMapCard(
    ThemeData theme,
    ColorScheme scheme,
    List<Map<String, dynamic>> sightings,
  ) {
    final pts = _extractGeoPoints(sightings);
    if (pts.isEmpty) return const SizedBox.shrink();
    final latest = pts.last;

    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: latest,
              initialZoom: pts.length == 1 ? 14.5 : 13.5,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.petconnect.ai',
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: latest,
                    radius: 800,
                    useRadiusInMeter: true,
                    color: scheme.error.withValues(alpha: 0.08),
                    borderColor: scheme.error.withValues(alpha: 0.35),
                    borderStrokeWidth: 1.5,
                  ),
                  CircleMarker(
                    point: latest,
                    radius: 300,
                    useRadiusInMeter: true,
                    color: scheme.error.withValues(alpha: 0.14),
                    borderColor: scheme.error.withValues(alpha: 0.6),
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
              if (pts.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: pts,
                      strokeWidth: 3,
                      color: scheme.primary.withValues(alpha: 0.85),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (var i = 0; i < pts.length; i++)
                    Marker(
                      point: pts[i],
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: i == pts.length - 1
                              ? scheme.error
                              : scheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Center(
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                'Search Corridor • ${pts.length} pin${pts.length == 1 ? '' : 's'}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiClusterCard(
    ThemeData theme,
    ColorScheme scheme,
    List<Map<String, dynamic>> sightings,
    String petName,
  ) {
    final hasSightings = sightings.isNotEmpty;
    final topLocation = hasSightings
        ? ((sightings.first['sighting_location'] ??
                      sightings.first['location_name'])
                  as String? ??
              'Last Known Area')
        : null;
    final confidence = sightings.isNotEmpty
        ? '${sightings.length} report${sightings.length == 1 ? '' : 's'}'
        : 'No reports';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primary.withValues(alpha: 0.15),
            scheme.secondary.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology, color: scheme.primary, size: 22),
              AppSpacing.hGapSm,
              Text(
                'AI Spatial Clustering',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: AppTypography.bold,
                ),
              ),
              const Spacer(),
              AiConfidenceBadge(percentage: confidence),
            ],
          ),
          AppSpacing.vGapSm,
          Text(
            hasSightings ? topLocation! : 'Continuous Corridor Monitoring',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: AppTypography.bold,
            ),
          ),
          AppSpacing.vGapXs,
          Text(
            hasSightings
                ? '${sightings.length} community report${sightings.length > 1 ? 's' : ''} logged. Roaming cluster correlated around $topLocation.'
                : 'Listening for real-time community reports. When sightings are submitted, spatial algorithms will triangulate movement corridors here.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSightingCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    Map<String, dynamic> sighting,
  ) {
    final loc =
        (sighting['sighting_location'] ?? sighting['location_name'])
            as String? ??
        'Nearby Location';
    final notes = sighting['notes'] as String? ?? 'Sighting recorded';
    final rawStatus = (sighting['status'] ?? 'UNVERIFIED')
        .toString()
        .toUpperCase();
    final isVerified = rawStatus == 'VERIFIED';
    final createdAtRaw = sighting['sighting_time'] ?? sighting['created_at'];
    final timeStr = createdAtRaw != null
        ? DateFormat(
            'MMM d • h:mm a',
          ).format(DateTime.tryParse(createdAtRaw.toString()) ?? DateTime.now())
        : 'Recently';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.location_on,
                    color: scheme.onPrimaryContainer,
                    size: 18,
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        timeStr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (isVerified
                                ? const Color(0xFF10B981)
                                : const Color(0xFFD97706))
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    isVerified ? 'Verified' : 'Unverified',
                    style: TextStyle(
                      color: isVerified
                          ? const Color(0xFF10B981)
                          : const Color(0xFFD97706),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.vGapSm,
            Text(
              notes,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySightingsView(
    ThemeData theme,
    ColorScheme scheme,
    String petName,
    Pet? pet,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.visibility_off_outlined,
              size: 42,
              color: scheme.onSurfaceVariant,
            ),
            AppSpacing.vGapSm,
            Text(
              'No Sightings Reported Yet',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            AppSpacing.vGapXs,
            Text(
              'When local searchers or volunteers spot $petName, their reports with GPS coordinates will stream here in real-time.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            AppSpacing.vGapMd,
            FilledButton.icon(
              onPressed: () => _openSubmitSightingDialog(pet),
              icon: const Icon(Icons.add_location_alt_outlined, size: 16),
              label: const Text('Submit Sighting Report'),
            ),
          ],
        ),
      ),
    );
  }
}
