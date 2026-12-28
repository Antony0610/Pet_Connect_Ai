import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/collar_widgets.dart';
import 'package:petconnect_ai/features/smart_collar/domain/entities/collar_activity_summary.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

/// **Activity Monitoring** — `/owner/collar/activity`.
///
/// Displays strictly real synced activity summaries for the selected pet's
/// paired collar, with honest empty/unpaired states (zero dummy steps or
/// hardcoded heart-rate timelines).
class SmartCollarActivityScreen extends ConsumerStatefulWidget {
  const SmartCollarActivityScreen({super.key});

  @override
  ConsumerState<SmartCollarActivityScreen> createState() =>
      _SmartCollarActivityScreenState();
}

class _SmartCollarActivityScreenState
    extends ConsumerState<SmartCollarActivityScreen> {
  static const int _defaultStepGoal = 10000;
  DateTime _selectedDay = DateTime.now();

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDay = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final width = context.screenWidth;
    final margin = _horizontalMargin(width);
    final selectedPet = ref.watch(selectedPetProvider);
    final collarsAsync = ref.watch(registeredCollarsProvider);

    final collars = collarsAsync.valueOrNull ?? const [];
    final collar = selectedPet != null
        ? collars.where((c) => c.petId == selectedPet.id).firstOrNull
        : null;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: collarAppBar(
        context,
        title: 'Activity',
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded),
            tooltip: 'Change day',
            onPressed: _pickDay,
          ),
        ],
      ),
      body: collar == null
          ? _UnpairedState(petName: selectedPet?.name ?? 'your pet')
          : ref.watch(collarActivitySummariesProvider(collar.id)).when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Unable to load activity summaries right now.',
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                data: (summaries) {
                  final match = summaries
                      .where(
                        (s) =>
                            s.activityDate.year == _selectedDay.year &&
                            s.activityDate.month == _selectedDay.month &&
                            s.activityDate.day == _selectedDay.day,
                      )
                      .firstOrNull;

                  return SingleChildScrollView(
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
                              Text(
                                DateFormat('EEE, MMM d, yyyy')
                                    .format(_selectedDay),
                                style: context.textTheme.labelLarge?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              AppSpacing.vGapSm,
                              if (match == null)
                                _EmptyDayCard(
                                  petName: selectedPet?.name ?? 'Companion',
                                )
                              else ...[
                                _GoalHero(
                                  petName: selectedPet?.name ?? 'Companion',
                                  summary: match,
                                  goal: _defaultStepGoal,
                                ),
                                AppSpacing.vGapLg,
                                _StatGrid(
                                  summary: match,
                                  isWide: width >= AppBreakpoints.tablet,
                                ),
                              ],
                              AppSpacing.vGapLg,
                              Text(
                                'Synced Days',
                                style: context.textTheme.titleLarge?.copyWith(
                                  fontWeight: AppTypography.semiBold,
                                ),
                              ),
                              AppSpacing.vGapSm,
                              _SummaryHistoryList(
                                summaries: summaries,
                                selectedDay: _selectedDay,
                                onSelectDay: (d) =>
                                    setState(() => _selectedDay = d),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
    );
  }

  static double _horizontalMargin(double width) {
    if (width < AppBreakpoints.tablet) return AppSpacing.marginMobile;
    if (width < AppBreakpoints.desktop) return AppSpacing.marginTablet;
    return AppSpacing.marginDesktop;
  }
}

class _UnpairedState extends StatelessWidget {
  const _UnpairedState({required this.petName});
  final String petName;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sensors_off_rounded,
                size: 44,
                color: scheme.onSurfaceVariant,
              ),
              AppSpacing.vGapMd,
              Text(
                'No Smart Collar Connected',
                style: context.textTheme.titleMedium?.copyWith(
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              AppSpacing.vGapXs,
              Text(
                'Pair a collar with $petName to view synced steps, distance, and rest summaries.',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.vGapMd,
              FilledButton.icon(
                onPressed: () => context.push(RoutePaths.ownerCollar),
                icon: const Icon(Icons.bluetooth_searching_rounded, size: 18),
                label: const Text('Go to Smart Collar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDayCard extends StatelessWidget {
  const _EmptyDayCard({required this.petName});
  final String petName;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return AppCard(
      child: Column(
        children: [
          Icon(
            Icons.hourglass_empty_rounded,
            size: 36,
            color: scheme.onSurfaceVariant,
          ),
          AppSpacing.vGapSm,
          Text(
            'No activity synced for this day',
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: AppTypography.semiBold,
            ),
          ),
          AppSpacing.vGapXs,
          Text(
            'Once $petName’s collar syncs data for this date, steps and active minutes will appear here.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalHero extends StatelessWidget {
  const _GoalHero({
    required this.petName,
    required this.summary,
    required this.goal,
  });

  final String petName;
  final CollarActivitySummary summary;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final progress = (summary.stepCount / goal).clamp(0.0, 1.0);
    final pct = (progress * 100).round();

    final readout = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Daily Step Goal',
          style: context.textTheme.titleMedium?.copyWith(
            color: scheme.onSurface,
            fontWeight: AppTypography.semiBold,
          ),
        ),
        AppSpacing.vGapXs,
        Text(
          '${summary.stepCount} of $goal steps recorded for $petName ($pct%).',
          style: context.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final ring = CollarMetricRing(
      progress: progress,
      arcColor: scheme.primary,
      center: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$pct%',
            style: context.textTheme.headlineMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: AppTypography.bold,
              height: 1,
            ),
          ),
          Text(
            'of goal',
            style: context.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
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

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.summary, required this.isWide});

  final CollarActivitySummary summary;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final restHrs = (summary.restMinutes / 60.0).toStringAsFixed(1);

    final stats = [
      (Icons.pets_rounded, 'Steps', '${summary.stepCount}'),
      (Icons.local_fire_department_rounded, 'Calories', '${summary.caloriesBurned} kcal'),
      (Icons.bolt_rounded, 'Active', '${summary.activeMinutes} min'),
      (Icons.bedtime_rounded, 'Rest', '$restHrs hrs'),
    ];

    return GridView.count(
      crossAxisCount: isWide ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.5,
      children: [
        for (final s in stats)
          CollarStatTile(icon: s.$1, label: s.$2, value: s.$3),
      ],
    );
  }
}

class _SummaryHistoryList extends StatelessWidget {
  const _SummaryHistoryList({
    required this.summaries,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final List<CollarActivitySummary> summaries;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    if (summaries.isEmpty) {
      return AppCard(
        child: Text(
          'No synced daily summaries available yet.',
          style: context.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        children: [
          for (var i = 0; i < summaries.length; i++) ...[
            if (i > 0)
              Divider(
                color: scheme.outlineVariant.withValues(alpha: 0.4),
                height: AppSpacing.sm,
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: summaries[i].activityDate.year == selectedDay.year &&
                  summaries[i].activityDate.month == selectedDay.month &&
                  summaries[i].activityDate.day == selectedDay.day,
              leading: Icon(Icons.directions_walk_rounded, color: scheme.primary),
              title: Text(
                DateFormat('EEE, MMM d').format(summaries[i].activityDate),
              ),
              subtitle: Text(
                '${summaries[i].activeMinutes} min active • ${summaries[i].caloriesBurned} kcal',
              ),
              trailing: Text(
                '${summaries[i].stepCount} steps',
                style: context.textTheme.labelLarge?.copyWith(
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              onTap: () => onSelectDay(summaries[i].activityDate),
            ),
          ],
        ],
      ),
    );
  }
}
