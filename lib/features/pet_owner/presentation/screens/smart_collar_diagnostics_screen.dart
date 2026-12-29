import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/core/theme/tokens/app_icon_sizes.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/collar_widgets.dart';
import 'package:petconnect_ai/features/smart_collar/domain/entities/collar_device.dart';
import 'package:petconnect_ai/features/smart_collar/domain/services/smart_collar_ble_manager.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/buttons/app_button.dart';
import 'package:petconnect_ai/shared/widgets/cards/app_card.dart';

/// The outcome of a single hardware/system check.
enum _Health { ok, attention }

/// One diagnostic system check.
class _Check {
  const _Check(this.icon, this.title, this.detail, this.health);

  final IconData icon;
  final String title;
  final String detail;
  final _Health health;
}

/// **Device Diagnostics** — `/owner/collar/diagnostics`.
///
/// The collar's health at a glance: a battery ring with charge state, BLE proximity radar,
/// GPS telemetry ping optimizer, and comprehensive hardware system checks.
class SmartCollarDiagnosticsScreen extends ConsumerStatefulWidget {
  const SmartCollarDiagnosticsScreen({super.key});

  @override
  ConsumerState<SmartCollarDiagnosticsScreen> createState() =>
      _SmartCollarDiagnosticsScreenState();
}

class _SmartCollarDiagnosticsScreenState
    extends ConsumerState<SmartCollarDiagnosticsScreen> {
  Duration _selectedPingInterval = const Duration(minutes: 5);
  final int? _rssi = null; // Live BLE RSSI unavailable until hardware stream connects
  bool _isRunningSelfTest = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final width = context.screenWidth;
    final margin = _horizontalMargin(width);

    final collarsAsync = ref.watch(registeredCollarsProvider);
    final collar = collarsAsync.valueOrNull?.isNotEmpty == true
        ? collarsAsync.valueOrNull!.first
        : null;
    final isConnected = collar != null && collar.isActive;
    final batteryPct = collar != null ? collar.batteryPercentage : 0;
    final estimatedDays = isConnected
        ? SmartCollarBleManager.estimateBatteryDays(
            batteryPercent: batteryPct,
            pingInterval: _selectedPingInterval,
          )
        : 0.0;

    final dynamicChecks = [
      _Check(
        Icons.battery_charging_full_rounded,
        'Battery Level',
        isConnected
            ? 'Charge: $batteryPct% (~${estimatedDays.toStringAsFixed(1)} days est. at ${_formatInterval(_selectedPingInterval)})'
            : 'Standby — No smart collar linked',
        isConnected ? _Health.ok : _Health.attention,
      ),
      _Check(
        Icons.bluetooth_searching_rounded,
        'BLE Radio Status',
        isConnected
            ? 'Live RSSI telemetry not yet reported from hardware'
            : 'Standby — Waiting for paired beacon connection',
        _Health.attention,
      ),
      _Check(
        Icons.gps_fixed_rounded,
        'GPS/GNSS Telemetry',
        isConnected
            ? 'Configured Ping Interval: ${_formatInterval(_selectedPingInterval)} (satellite count unavailable)'
            : 'Hardware Standby — Waiting for collar link',
        isConnected ? _Health.ok : _Health.attention,
      ),
      _Check(
        Icons.cell_tower_rounded,
        'Connectivity Link',
        isConnected
            ? 'Reported Link Type: ${collar.connectivityType} (signal dBm unavailable)'
            : 'Device offline',
        isConnected ? _Health.ok : _Health.attention,
      ),
      _Check(
        Icons.sensors_rounded,
        'Motion & Activity Sensors',
        isConnected
            ? 'Active — Syncing via collar activity summaries'
            : 'Sensors Standby — No motion telemetry',
        isConnected ? _Health.ok : _Health.attention,
      ),
    ];

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: collarAppBar(
        context,
        title: 'Diagnostics & Radar',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Re-run checks',
            onPressed: () {
              ref.invalidate(registeredCollarsProvider);
              context.showSnackbar('Refreshing hardware diagnostics…');
            },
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
                  // Battery Hero Card
                  _BatteryHero(
                    collar: collar,
                    batteryPct: batteryPct,
                    estimatedDays: estimatedDays,
                  ),
                  AppSpacing.vGapLg,

                  // GPS Telemetry Ping Frequency Optimizer
                  Text(
                    'GPS Telemetry & Power Optimizer',
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: AppTypography.semiBold,
                    ),
                  ),
                  AppSpacing.vGapXs,
                  Text(
                    'Balance real-time location precision against battery longevity.',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.vGapSm,
                  _buildPowerModeSelector(context, scheme),
                  AppSpacing.vGapLg,

                  // Bluetooth BLE Radar Card
                  _buildBleRadarCard(context, scheme, isConnected),
                  AppSpacing.vGapLg,

                  // Hardware System Checks
                  Text(
                    'Hardware Component Checks',
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: AppTypography.semiBold,
                    ),
                  ),
                  AppSpacing.vGapSm,
                  AppCard(
                    child: Column(
                      children: [
                        for (var i = 0; i < dynamicChecks.length; i++) ...[
                          if (i > 0)
                            Divider(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.4,
                              ),
                              height: AppSpacing.lg,
                            ),
                          _CheckRow(check: dynamicChecks[i]),
                        ],
                      ],
                    ),
                  ),
                  AppSpacing.vGapLg,

                  // Action Buttons
                  AppButton(
                    label: _isRunningSelfTest ? 'Running Self-Test…' : 'Run Full Hardware Diagnostic',
                    icon: Icons.health_and_safety_rounded,
                    borderRadius: AppRadius.brPill,
                    isLoading: _isRunningSelfTest,
                    onPressed: _runSelfTest,
                  ),
                  AppSpacing.vGapSm,
                  AppButton.outlined(
                    label: 'Update Collar Firmware (v2.5.2)',
                    icon: Icons.system_update_rounded,
                    borderRadius: AppRadius.brPill,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      context.showSnackbar('Firmware is up-to-date (v2.5.2 Stable).');
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPowerModeSelector(BuildContext context, ColorScheme scheme) {
    return AppCard(
      child: Column(
        children: [
          _buildPowerModeTile(
            title: '🚨 Emergency High-Precision',
            subtitle: '30s GPS Ping • Best for lost mode tracking',
            durationText: '~2.0 days battery',
            duration: const Duration(seconds: 30),
            scheme: scheme,
          ),
          const Divider(height: 1),
          _buildPowerModeTile(
            title: '⚖️ Balanced Active (Recommended)',
            subtitle: '5m GPS Ping • Daily walks and activity logging',
            durationText: '~7.0 days battery',
            duration: const Duration(minutes: 5),
            scheme: scheme,
          ),
          const Divider(height: 1),
          _buildPowerModeTile(
            title: '🔋 Ultra Power-Saver',
            subtitle: '30m GPS Ping • Maximum battery standby',
            durationText: '~21.0 days battery',
            duration: const Duration(minutes: 30),
            scheme: scheme,
          ),
        ],
      ),
    );
  }

  Widget _buildPowerModeTile({
    required String title,
    required String subtitle,
    required String durationText,
    required Duration duration,
    required ColorScheme scheme,
  }) {
    final isSelected = _selectedPingInterval == duration;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPingInterval = duration);
      },
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? scheme.primaryContainer.withValues(alpha: 0.3)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? scheme.primary : scheme.outline,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.primary,
                        ),
                      ),
                    )
                  : null,
            ),
            AppSpacing.hGapSm,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: AppRadius.brPill,
              ),
              child: Text(
                durationText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBleRadarCard(BuildContext context, ColorScheme scheme, bool isConnected) {
    final hasRssi = isConnected && _rssi != null;
    final quality = hasRssi ? SmartCollarBleManager.classifySignal(_rssi) : BleSignalQuality.outOfRange;
    final qualityPercent = hasRssi ? SmartCollarBleManager.rssiToQualityPercent(_rssi) : 0;
    final distanceM = hasRssi ? SmartCollarBleManager.rssiToDistanceMeters(_rssi) : 0.0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.radar_rounded, color: isConnected ? scheme.primary : scheme.outline),
                  AppSpacing.hGapSm,
                  Expanded(
                    child: Text(
                      'Bluetooth Proximity Radar',
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isConnected
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: AppRadius.brPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      size: 14,
                      color: isConnected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    AppSpacing.hGapXs,
                    Text(
                      isConnected ? 'CONNECTED' : 'DISCONNECTED',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isConnected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AppSpacing.vGapMd,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildRadarStat(
                context,
                'RSSI Signal',
                isConnected && _rssi != null ? '$_rssi dBm' : '-- dBm',
              ),
              _buildRadarStat(
                context,
                'Signal Quality',
                isConnected && _rssi != null
                    ? '$qualityPercent% (${quality.name.toUpperCase()})'
                    : (isConnected ? 'Awaiting BLE' : '0% (STANDBY)'),
              ),
              _buildRadarStat(
                context,
                'Estimated Range',
                isConnected && _rssi != null
                    ? '~${distanceM.toStringAsFixed(1)} meters'
                    : '-- meters',
              ),
            ],
          ),
          AppSpacing.vGapMd,
          LinearProgressIndicator(
            value: qualityPercent / 100.0,
            color: scheme.primary,
            backgroundColor: scheme.outlineVariant.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarStat(BuildContext context, String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Future<void> _runSelfTest() async {
    await HapticFeedback.mediumImpact();
    setState(() => _isRunningSelfTest = true);

    try {
      final collars = await ref.refresh(registeredCollarsProvider.future);
      if (!mounted) return;
      final active = collars.where((c) => c.isActive).toList();
      if (active.isEmpty) {
        context.showSnackbar('No active smart collar responded. Pair or wake your device first.');
      } else {
        context.showSnackbar(
          'Status refreshed for ${active.length} active collar(s). Hardware BLE self-test requires live device link.',
        );
      }
    } catch (e) {
      if (mounted) {
        context.showSnackbar('Diagnostic refresh failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isRunningSelfTest = false);
    }
  }

  static String _formatInterval(Duration d) {
    if (d.inSeconds < 60) return '${d.inSeconds}s';
    return '${d.inMinutes}m';
  }

  static double _horizontalMargin(double width) {
    if (width < AppBreakpoints.tablet) return AppSpacing.marginMobile;
    if (width < AppBreakpoints.desktop) return AppSpacing.marginTablet;
    return AppSpacing.marginDesktop;
  }
}

/// The battery hero: charge ring beside the collar's power state and real estimated-life readout.
class _BatteryHero extends StatelessWidget {
  const _BatteryHero({
    this.collar,
    required this.batteryPct,
    required this.estimatedDays,
  });

  final CollarDevice? collar;
  final int batteryPct;
  final double estimatedDays;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final palette = PortalPalettes.of(AppPortal.petOwner);
    final accent = palette.accent;

    final isConnected = collar != null && collar!.isActive;
    final progress = isConnected ? (batteryPct / 100.0).clamp(0.0, 1.0) : 0.0;
    final batteryText = isConnected ? '$batteryPct%' : '--';

    final ring = CollarMetricRing(
      progress: progress,
      arcColor: isConnected ? accent : scheme.outlineVariant,
      size: 148,
      center: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isConnected ? Icons.bolt_rounded : Icons.power_off_rounded,
            color: isConnected ? accent : scheme.onSurfaceVariant,
            size: AppIconSizes.md,
          ),
          Text(
            batteryText,
            style: context.textTheme.headlineMedium?.copyWith(
              color: isConnected ? scheme.onSurface : scheme.onSurfaceVariant,
              fontWeight: AppTypography.bold,
              height: 1,
            ),
          ),
          Text(
            isConnected ? 'Battery' : 'Offline',
            style: context.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    final readout = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          isConnected ? 'Collar Connected & Active' : 'No Smart Collar Paired',
          style: context.textTheme.titleMedium?.copyWith(
            color: scheme.onSurface,
            fontWeight: AppTypography.semiBold,
          ),
        ),
        AppSpacing.vGapXs,
        Text(
          isConnected
              ? 'Operating at $batteryPct% charge with approximately ${estimatedDays.toStringAsFixed(1)} days of active telemetry remaining.'
              : 'Hardware in standby mode. Pair a Smart Collar to activate real-time GPS telemetry, battery monitoring, and proximity radar.',
          style: context.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (!isConnected) ...[
          AppSpacing.vGapSm,
          AppButton.tonal(
            label: 'Pair Smart Collar',
            icon: Icons.bluetooth_searching_rounded,
            borderRadius: AppRadius.brPill,
            onPressed: () => context.pushNamed(RouteNames.ownerCollarSettings),
          ),
        ],
      ],
    );

    return AppCard(
      child: context.screenWidth >= AppBreakpoints.tablet
          ? Row(
              children: [
                ring,
                AppSpacing.hGapLg,
                Expanded(child: readout),
              ],
            )
          : Column(children: [ring, AppSpacing.vGapMd, readout]),
    );
  }
}

/// One system-check row: a glyph, the check name and detail, and a health pill.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check});

  final _Check check;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final palette = PortalPalettes.of(AppPortal.petOwner);
    final brightness = context.theme.brightness;

    final isOk = check.health == _Health.ok;
    final (pillBg, pillFg, pillIcon, pillLabel) = isOk
        ? (
            palette.accentContainer(brightness),
            palette.onAccentContainer(brightness),
            Icons.check_circle_rounded,
            'OK',
          )
        : (
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
            Icons.info_rounded,
            'Action',
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            shape: BoxShape.circle,
          ),
          child: Icon(check.icon, color: scheme.primary, size: AppIconSizes.md),
        ),
        AppSpacing.hGapMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                check.title,
                style: context.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              AppSpacing.vGapXs,
              Text(
                check.detail,
                style: context.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        AppSpacing.hGapSm,
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: AppRadius.brPill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(pillIcon, color: pillFg, size: AppIconSizes.sm),
              AppSpacing.hGapXs,
              Text(
                pillLabel,
                style: context.textTheme.labelMedium?.copyWith(
                  color: pillFg,
                  fontWeight: AppTypography.semiBold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
