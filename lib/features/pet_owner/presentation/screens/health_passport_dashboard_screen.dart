import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/core/theme/tokens/app_icon_sizes.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/health_passport_exporter.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/pet_health_summary_service.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/medication_adherence_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/health_widgets.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/pet_emergency_qr_modal.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/patient_queue_notifier.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// **Health Passport Dashboard** — the `/owner/health` hub.
///
/// Frozen Stitch comp: a wellness-score gauge, an AI health insight, a
/// horizontal quick-action rail into the four sub-passports, a 2×2 stat grid,
/// a recent event and an article promo. Emerald in the comp maps to the Pet
/// Owner portal **accent**; every other color to the active [ColorScheme].
class HealthPassportDashboardScreen extends ConsumerWidget {
  const HealthPassportDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final width = context.screenWidth;
    final margin = _horizontalMargin(width);
    final selectedPet = ref.watch(selectedPetProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: healthAppBar(
        context,
        title: selectedPet != null ? "${selectedPet.name}'s Health" : 'Health',
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_2_rounded),
            tooltip: 'Emergency Pet ID & QR',
            onPressed: () => _showEmergencyMedicalPass(context, selectedPet),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Export Health Passport',
            onPressed: () => _exportHealthPassport(context, ref, selectedPet),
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
              child: _DashboardBody(
                petId: selectedPet?.id,
                petName: selectedPet?.name,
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

  void _showEmergencyMedicalPass(BuildContext context, Pet? pet) {
    if (pet != null) {
      PetEmergencyQrModal.show(context, pet);
    } else {
      context.showSnackbar(
        'Please select a pet to generate an Emergency Pass.',
      );
    }
  }

  Future<void> _exportHealthPassport(
    BuildContext context,
    WidgetRef ref,
    Pet? pet,
  ) async {
    if (pet == null) {
      context.showSnackbar(
        'Please select a pet to export the Health Passport.',
      );
      return;
    }

    final owner = ref.read(currentUserProfileProvider).valueOrNull;
    final vaccinations =
        ref.read(vaccinationsProvider(pet.id)).valueOrNull ?? [];
    final healthRecords =
        ref.read(healthRecordsProvider(pet.id)).valueOrNull ?? [];
    final weightLogs =
        ref.read(petWeightLogsProvider(pet.id)).valueOrNull ?? [];

    await HealthPassportExporter.exportAndShare(
      context: context,
      pet: pet,
      owner: owner,
      vaccinations: vaccinations,
      healthRecords: healthRecords,
      weightLogs: weightLogs,
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({this.petId, this.petName});

  final String? petId;
  final String? petName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = PortalPalettes.of(AppPortal.petOwner);
    final brightness = context.theme.brightness;
    final accent = context.colorScheme.primary;
    final onAccent = context.colorScheme.onPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WellnessCard(
          accent: accent,
          onAccent: onAccent,
          container: palette.accentContainer(brightness),
          onContainer: palette.onAccentContainer(brightness),
        ),
        AppSpacing.vGapMd,
        if (petId != null && petId!.isNotEmpty) ...[
          _MedicationAdherenceCard(petId: petId!),
          AppSpacing.vGapMd,
        ],
        _QuickActionRail(accent: accent),
        AppSpacing.vGapLg,
        const _StatGrid(),
        AppSpacing.vGapLg,
        const _RecentEventCard(),
        AppSpacing.vGapLg,
        const _ArticleCard(),
      ],
    );
  }
}

class _MedicationAdherenceCard extends ConsumerWidget {
  const _MedicationAdherenceCard({required this.petId});

  final String petId;

  void _showAddReminderDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final dosageCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '08:00 AM');
    final notesCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Daily Care Reminder'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reminder / Medication Title',
                  hintText: 'e.g. Ear drops, Joint Supplement',
                ),
              ),
              AppSpacing.vGapSm,
              TextField(
                controller: dosageCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosage / Portion',
                  hintText: 'e.g. 1 chewable tablet, 2 drops',
                ),
              ),
              AppSpacing.vGapSm,
              TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Scheduled Time',
                  hintText: 'e.g. 08:00 AM, 06:30 PM',
                ),
              ),
              AppSpacing.vGapSm,
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Instructions (Optional)',
                  hintText: 'e.g. Give with food',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final t = titleCtrl.text.trim();
              final d = dosageCtrl.text.trim();
              if (t.isEmpty) return;
              ref
                  .read(medicationAdherenceProvider(petId).notifier)
                  .addItem(
                    title: t,
                    dosage: d.isNotEmpty ? d : 'As directed',
                    scheduledTime: timeCtrl.text.trim(),
                    instructions: notesCtrl.text.trim().isNotEmpty
                        ? notesCtrl.text.trim()
                        : null,
                  );
              Navigator.of(ctx).pop();
            },
            child: const Text('Save Reminder'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final items = ref.watch(medicationAdherenceProvider(petId));
    final notifier = ref.read(medicationAdherenceProvider(petId).notifier);
    final completedCount = items.where((i) => i.isCompleted).length;
    final totalCount = items.length;
    final isAllDone = totalCount > 0 && completedCount == totalCount;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.5),
                        borderRadius: AppRadius.brMd,
                      ),
                      child: Icon(
                        Icons.medication_liquid_rounded,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ),
                    AppSpacing.hGapSm,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Care & Medication',
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: AppTypography.bold,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            items.isNotEmpty
                                ? '$completedCount of $totalCount completed today'
                                : 'Routine preventative wellness',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (isAllDone)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: AppRadius.brPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 14,
                        color: scheme.onPrimaryContainer,
                      ),
                      AppSpacing.hGapXs,
                      Text(
                        'ALL DONE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                )
              else
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  tooltip: 'Add Care Reminder',
                  color: scheme.primary,
                  onPressed: () => _showAddReminderDialog(context, ref),
                ),
            ],
          ),
          AppSpacing.vGapMd,
          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: AppRadius.brMd,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      AppSpacing.hGapSm,
                      Expanded(
                        child: Text(
                          'No active medications required. Routine wellness is active.',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.vGapSm,
                  Row(
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Reminder'),
                        onPressed: () => _showAddReminderDialog(context, ref),
                      ),
                      AppSpacing.hGapSm,
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () =>
                            notifier.loadStandardWellnessProtocol(),
                        child: const Text('Load Protocol'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            ...items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Material(
                  color: item.isCompleted
                      ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
                      : scheme.surfaceContainerLowest,
                  borderRadius: AppRadius.brMd,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      notifier.toggleItem(item.id);
                    },
                    borderRadius: AppRadius.brMd,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: item.isCompleted,
                            activeColor: scheme.primary,
                            onChanged: (_) {
                              HapticFeedback.lightImpact();
                              notifier.toggleItem(item.id);
                            },
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    fontWeight: AppTypography.semiBold,
                                    decoration: item.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: item.isCompleted
                                        ? scheme.onSurfaceVariant
                                        : scheme.onSurface,
                                  ),
                                ),
                                Text(
                                  '${item.scheduledTime} • ${item.dosage}',
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.6,
                            ),
                            tooltip: 'Remove',
                            onPressed: () => notifier.removeItem(item.id),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Wellness score
// ═══════════════════════════════════════════════════════════════════

class _WellnessCard extends ConsumerWidget {
  const _WellnessCard({
    required this.accent,
    required this.onAccent,
    required this.container,
    required this.onContainer,
  });

  final Color accent;
  final Color onAccent;
  final Color container;
  final Color onContainer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final selectedPet = ref.watch(selectedPetProvider);

    int score = 0;
    String statusLabel = 'No Pet Selected';
    String statusSubtitle = 'Select a pet to view health status';
    Color chipBg = container;
    Color chipFg = onContainer;
    IconData chipIcon = Icons.verified_rounded;

    if (selectedPet != null) {
      final summaryAsync = ref.watch(petHealthSummaryProvider(selectedPet));
      summaryAsync.when(
        loading: () {
          statusLabel = 'Calculating…';
          statusSubtitle = 'Checking vaccines, records & treatments';
          chipBg = scheme.surfaceContainerHighest;
          chipFg = scheme.onSurfaceVariant;
          chipIcon = Icons.hourglass_top_rounded;
        },
        error: (_, __) {
          statusLabel = 'Unavailable';
          statusSubtitle = 'Pull or reopen to retry loading health records';
          chipBg = scheme.surfaceContainerHighest;
          chipFg = scheme.onSurfaceVariant;
          chipIcon = Icons.error_outline_rounded;
        },
        data: (summary) {
          score = summary.score;
          statusLabel = summary.label;
          statusSubtitle = summary.subtitle;
          (chipBg, chipFg, chipIcon) = switch (summary.tier) {
            PetHealthTier.healthy => (
              container,
              onContainer,
              Icons.verified_rounded,
            ),
            PetHealthTier.boosterDueSoon => (
              scheme.tertiaryContainer,
              scheme.onTertiaryContainer,
              Icons.event_available_rounded,
            ),
            PetHealthTier.underCare => (
              scheme.tertiaryContainer,
              scheme.onTertiaryContainer,
              Icons.medical_information_rounded,
            ),
            PetHealthTier.attentionNeeded => (
              scheme.errorContainer,
              scheme.onErrorContainer,
              Icons.warning_amber_rounded,
            ),
            PetHealthTier.setupNeeded => (
              scheme.surfaceContainerHighest,
              scheme.onSurfaceVariant,
              Icons.assignment_outlined,
            ),
          };
        },
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Text(
            'Overall Wellness Score',
            style: context.textTheme.titleMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: AppTypography.semiBold,
            ),
          ),
          AppSpacing.vGapLg,
          SizedBox(
            width: 176,
            height: 176,
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0.0,
                  end: (score / 100).clamp(0.0, 1.0),
                ),
                duration: const Duration(milliseconds: 580),
                curve: const Cubic(0.16, 1.0, 0.3, 1.0),
                builder: (context, value, _) => CustomPaint(
                  painter: _WellnessGaugePainter(
                    progress: value,
                    track: scheme.outlineVariant.withValues(alpha: 0.4),
                    accent: accent,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(value * 100).round()}',
                          style: context.textTheme.displayMedium?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: AppTypography.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            height: 1,
                          ),
                        ),
                        Text(
                          'out of 100',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppSpacing.vGapLg,
          HealthCategoryChip(
            label: statusLabel,
            icon: chipIcon,
            background: chipBg,
            foreground: chipFg,
          ),
          AppSpacing.vGapSm,
          Text(
            statusSubtitle,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.vGapLg,
          HealthAccentButton(
            label: 'Share Milestone',
            icon: Icons.share_rounded,
            accent: accent,
            onAccent: onAccent,
            onPressed: () {
              if (selectedPet != null) {
                ExternalActions.shareMilestone(
                  context: context,
                  petName: selectedPet.name,
                  species: selectedPet.breed ?? selectedPet.species,
                  status: selectedPet.healthStatus,
                  weightKg: selectedPet.weightKg,
                );
              } else {
                context.showSnackbar(
                  'Please select a pet to share milestones.',
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Paints the wellness ring: a full track plus an accent arc for [progress].
class _WellnessGaugePainter extends CustomPainter {
  const _WellnessGaugePainter({
    required this.progress,
    required this.track,
    required this.accent,
  });

  final double progress;
  final Color track;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = track
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [accent.withValues(alpha: 0.7), accent],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_WellnessGaugePainter old) =>
      old.progress != progress || old.accent != accent || old.track != track;
}

// ═══════════════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════════════
// ═══════════════════════════════════════════════════════════════════
// Quick actions & Real Clinical Consultation Booking
// ═══════════════════════════════════════════════════════════════════

void _showBookConsultationModal(BuildContext context, WidgetRef ref) {
  final client = ref.read(supabaseClientProvider);
  final pets = ref.read(petsProvider).valueOrNull ?? [];
  final activePet =
      ref.read(selectedPetProvider) ?? (pets.isNotEmpty ? pets.first : null);
  final owner = ref.read(currentUserProfileProvider).valueOrNull;

  if (activePet == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Please select or add a pet first to schedule a consultation.',
        ),
      ),
    );
    return;
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _BookConsultationSheet(
      client: client,
      pet: activePet,
      ownerName: owner?.fullName ?? 'Pet Parent',
      onBooked: () {
        ref.invalidate(patientQueueStateProvider);
        ref.invalidate(petAppointmentsProvider(activePet.id));
      },
    ),
  );
}

class _BookConsultationSheet extends StatefulWidget {
  const _BookConsultationSheet({
    required this.client,
    required this.pet,
    required this.ownerName,
    required this.onBooked,
  });

  final SupabaseClient client;
  final Pet pet;
  final String ownerName;
  final VoidCallback onBooked;

  @override
  State<_BookConsultationSheet> createState() => _BookConsultationSheetState();
}

class _BookConsultationSheetState extends State<_BookConsultationSheet> {
  int _currentTabIndex = 0; // 0: New Consultation, 1: Scheduled Consultations
  bool _isLoadingVets = true;
  bool _isLoadingScheduled = false;
  bool _isSubmitting = false;

  List<Map<String, dynamic>> _realVets = [];
  List<Map<String, dynamic>> _scheduledAppointments = [];

  String? _selectedVetId;
  String? _selectedClinicId;
  DateTime _selectedDate = DateTime.now();
  String _selectedTime = '10:00 AM';
  String _selectedPriority = 'routine';
  final TextEditingController _reasonController = TextEditingController(
    text: 'General Clinical Health Checkup',
  );

  final List<String> _timeSlots = const [
    '09:30 AM',
    '11:00 AM',
    '02:30 PM',
    '04:00 PM',
    '05:30 PM',
  ];

  final List<String> _commonReasons = const [
    'General Health Checkup',
    'Vaccination Booster',
    'Skin Allergy & Itching',
    'Lethargy & Reduced Appetite',
    'Digestive & Stomach Issue',
  ];

  @override
  void initState() {
    super.initState();
    _loadVetsAndClinics();
    _loadScheduledConsultations();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadVetsAndClinics() async {
    try {
      final results = await Future.wait([
        widget.client
            .from('profiles')
            .select('id, full_name, city, avatar_url, phone')
            .eq('role', 'veterinarian'),
        widget.client.from('vet_clinics').select('id, name, address, phone'),
        widget.client
            .from('clinic_staff')
            .select('clinic_id, user_id, role, is_active'),
      ]);

      final vetsData = results[0] as List<dynamic>;
      final clinicsData = results[1] as List<dynamic>;
      final staffData = results[2] as List<dynamic>;

      final clinicsMap = <String, Map<String, dynamic>>{};
      for (final c in clinicsData) {
        final map = c as Map<String, dynamic>;
        clinicsMap[map['id'] as String] = map;
      }

      final staffMap = <String, String>{};
      for (final s in staffData) {
        final map = s as Map<String, dynamic>;
        if (map['is_active'] == true &&
            map['user_id'] != null &&
            map['clinic_id'] != null) {
          staffMap[map['user_id'] as String] = map['clinic_id'] as String;
        }
      }

      final parsed = <Map<String, dynamic>>[];
      for (final v in vetsData) {
        final map = v as Map<String, dynamic>;
        final vetId = map['id'] as String;
        final clinicId =
            staffMap[vetId] ??
            (clinicsData.isNotEmpty
                ? (clinicsData.first as Map<String, dynamic>)['id'] as String
                : '');
        final clinic = clinicsMap[clinicId];
        final rawName = (map['full_name'] as String?)?.trim() ?? 'Veterinarian';
        final displayName = rawName.toLowerCase().startsWith('dr.')
            ? rawName
            : 'Dr. $rawName';

        parsed.add({
          'id': vetId,
          'name': displayName,
          'clinic': clinic?['name'] as String? ?? 'Veterinary Clinic',
          'clinic_id': clinicId,
          'address':
              clinic?['address'] as String? ??
              (map['city'] as String? ?? 'Kerala, India'),
          'avatar_url': map['avatar_url'] as String?,
          'phone': map['phone'] as String?,
          'city': map['city'] as String?,
        });
      }

      if (parsed.isNotEmpty) {
        _realVets = parsed;
      }
    } catch (e) {
      debugPrint('Error loading real vets: $e');
    }

    if (mounted) {
      setState(() {
        _isLoadingVets = false;
        _selectedVetId = _realVets.isNotEmpty
            ? _realVets.first['id'] as String?
            : null;
        _selectedClinicId = _realVets.isNotEmpty
            ? _realVets.first['clinic_id'] as String?
            : null;
      });
    }
  }

  Future<void> _loadScheduledConsultations() async {
    setState(() => _isLoadingScheduled = true);
    try {
      final res = await widget.client
          .from('appointments')
          .select(
            '*, profiles:veterinarian_id(full_name, city, avatar_url), vet_clinics:clinic_id(name, address)',
          )
          .eq('pet_id', widget.pet.id)
          .order('appointment_date', ascending: false);

      if (mounted) {
        setState(() {
          _scheduledAppointments = List<Map<String, dynamic>>.from(res as List);
          _isLoadingScheduled = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading scheduled appointments: $e');
      if (mounted) {
        setState(() => _isLoadingScheduled = false);
      }
    }
  }

  Future<void> _cancelAppointment(String appointmentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Consultation?'),
        content: const Text(
          'Are you sure you want to cancel this scheduled veterinary consultation?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Appointment'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.client
          .from('appointments')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', appointmentId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF475569),
            content: Text('Consultation has been cancelled.'),
          ),
        );
        await _loadScheduledConsultations();
        widget.onBooked();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel consultation: $e')),
        );
      }
    }
  }

  void _showVetSelectionSheet() {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF131B26) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.medical_services_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Select Real Veterinarian',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ..._realVets.map((v) {
                final isSelected = v['id'] == _selectedVetId;
                final avatarUrl = v['avatar_url'] as String?;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? scheme.primary.withValues(alpha: 0.08)
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? scheme.primary
                          : scheme.outlineVariant.withValues(alpha: 0.2),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: scheme.primary.withValues(alpha: 0.15),
                      backgroundImage: avatarUrl != null
                          ? cachedNetworkImageProvider(
                              avatarUrl,
                              maxWidth: 120,
                              maxHeight: 120,
                            )
                          : null,
                      child: avatarUrl == null
                          ? Icon(
                              Icons.person_rounded,
                              color: scheme.primary,
                              size: 20,
                            )
                          : null,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            v['name'] as String,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: isSelected
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 12,
                                color: Color(0xFF10B981),
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Verified',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          '${v['clinic']} • ${v['address']}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: scheme.primary,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedVetId = v['id'] as String;
                        _selectedClinicId = v['clinic_id'] as String;
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submitAppointment() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please describe the reason for consultation.'),
        ),
      );
      return;
    }

    if (_realVets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No veterinarians are currently available to book.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final selectedVet = _realVets.firstWhere(
        (v) => v['id'] == _selectedVetId,
        orElse: () => _realVets.first,
      );

      final vetId = selectedVet['id'] as String;
      final clinicId = (_selectedClinicId?.isNotEmpty == true)
          ? _selectedClinicId!
          : (selectedVet['clinic_id'] as String? ?? '');
      if (clinicId.isEmpty) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No clinic is linked to this veterinarian yet. Please choose another vet.',
            ),
          ),
        );
        return;
      }

      // Combine selected date with selected time slot in local time, then store UTC.
      final parsedSlot = _parseTimeSlot(_selectedTime);
      final appointmentTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        parsedSlot.hour,
        parsedSlot.minute,
      ).toUtc();

      await widget.client.from('appointments').insert({
        'pet_id': widget.pet.id,
        'clinic_id': clinicId,
        'veterinarian_id': vetId,
        'appointment_date': appointmentTime.toIso8601String(),
        'status': 'waiting',
        'priority': _selectedPriority,
        'duration_minutes': 30,
        'reason': reason,
        'notes': 'Booked by ${widget.ownerName} via Pet Health Passport',
      });

      // Dispatch real clinical alert notification to the attending veterinarian
      await widget.client
          .from('user_notifications')
          .insert({
            'user_id': vetId,
            'title': '🩺 New Consultation: ${widget.pet.name}',
            'body':
                '${widget.pet.name} (${widget.pet.species}) booked on ${DateFormat('MMM d').format(_selectedDate)} at $_selectedTime. Reason: $reason',
            'notification_type': 'vet_consultation',
            'is_read': false,
            'created_at': DateTime.now().toIso8601String(),
          })
          .catchError((_) => null);

      // Dispatch real appointment confirmation notification to Pet Owner
      final currentUserId = widget.client.auth.currentUser?.id;
      if (currentUserId != null) {
        await widget.client
            .from('user_notifications')
            .insert({
              'user_id': currentUserId,
              'title': '📅 Appointment Confirmed: ${widget.pet.name}',
              'body':
                  'Your consultation for ${widget.pet.name} with ${selectedVet['name']} is booked for ${DateFormat('MMM d, yyyy').format(_selectedDate)} at $_selectedTime.',
              'notification_type': 'appointment',
              'is_read': false,
              'created_at': DateTime.now().toIso8601String(),
            })
            .catchError((_) => null);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF059669),
            content: Text(
              '✓ Consultation for ${widget.pet.name} scheduled with ${selectedVet['name']}!',
            ),
          ),
        );
        setState(() {
          _isSubmitting = false;
          _currentTabIndex = 1; // Switch to Scheduled tab
        });
        await _loadScheduledConsultations();
        widget.onBooked();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to book appointment: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131B26) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  color: Color(0xFFE11D48),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Veterinary Consultations',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      'For ${widget.pet.name} • ${widget.pet.breed ?? widget.pet.species}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Segmented Navigation Tab Switch
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _currentTabIndex = 0),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _currentTabIndex == 0
                            ? scheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _currentTabIndex == 0
                            ? [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_circle_outline_rounded,
                            size: 15,
                            color: _currentTabIndex == 0
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Book Visit',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: _currentTabIndex == 0
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: _currentTabIndex == 0
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() => _currentTabIndex = 1);
                      _loadScheduledConsultations();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _currentTabIndex == 1
                            ? scheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _currentTabIndex == 1
                            ? [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 15,
                            color: _currentTabIndex == 1
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Scheduled (${_scheduledAppointments.length})',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: _currentTabIndex == 1
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: _currentTabIndex == 1
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Tab Body
          Expanded(
            child: _currentTabIndex == 0
                ? _buildBookingTab(context, scheme)
                : _buildScheduledTab(context, scheme),
          ),
        ],
      ),
    );
  }

  TimeOfDay _parseTimeSlot(String slot) {
    try {
      final dt = DateFormat('hh:mm a').parseStrict(slot.trim());
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {
      return const TimeOfDay(hour: 10, minute: 0);
    }
  }

  Widget _buildBookingTab(BuildContext context, ColorScheme scheme) {
    if (_isLoadingVets) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    if (_realVets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.medical_services_outlined,
                size: 40,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              Text(
                'No veterinarians available right now',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Please check back later or contact your clinic directly.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentVet = _realVets.firstWhere(
      (v) => v['id'] == _selectedVetId,
      orElse: () => _realVets.first,
    );
    final avatarUrl = currentVet['avatar_url'] as String?;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Doctor & Clinic Selection
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Attending Veterinarian',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
              ),
              if (_realVets.length > 1)
                TextButton.icon(
                  onPressed: _showVetSelectionSheet,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                  label: const Text(
                    'Change Vet',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: _realVets.length > 1 ? _showVetSelectionSheet : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: scheme.primary.withValues(alpha: 0.15),
                    backgroundImage: avatarUrl != null
                        ? cachedNetworkImageProvider(
                            avatarUrl,
                            maxWidth: 120,
                            maxHeight: 120,
                          )
                        : null,
                    child: avatarUrl == null
                        ? Icon(
                            Icons.person_rounded,
                            color: scheme.primary,
                            size: 20,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                currentVet['name'] as String,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF10B981,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 11,
                                    color: Color(0xFF10B981),
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'Verified Vet',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${currentVet['clinic']}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '📍 ${currentVet['address']}',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.8,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_realVets.length > 1) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.keyboard_arrow_right_rounded,
                      size: 20,
                      color: Colors.grey,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Date Picker
          Text(
            'Consultation Date',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.today_rounded, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      DateFormat('EEE, MMM d, yyyy').format(_selectedDate),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Time Slots
          Text(
            'Preferred Time Slot',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: _timeSlots.map((slot) {
              final isSelected = slot == _selectedTime;
              return ChoiceChip(
                label: Text(slot),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedTime = slot),
                selectedColor: scheme.primary,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.white : scheme.onSurface,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // Priority Selection
          Text(
            'Triage Urgency Priority',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Routine (P3)')),
                  selected: _selectedPriority == 'routine',
                  onSelected: (_) =>
                      setState(() => _selectedPriority = 'routine'),
                  selectedColor: const Color(0xFF0F4C3A),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _selectedPriority == 'routine'
                        ? Colors.white
                        : scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Urgent (P2)')),
                  selected: _selectedPriority == 'urgent',
                  onSelected: (_) =>
                      setState(() => _selectedPriority = 'urgent'),
                  selectedColor: const Color(0xFF785312),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _selectedPriority == 'urgent'
                        ? Colors.white
                        : scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Critical (P1)')),
                  selected: _selectedPriority == 'critical',
                  onSelected: (_) =>
                      setState(() => _selectedPriority = 'critical'),
                  selectedColor: const Color(0xFF9E3A1C),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _selectedPriority == 'critical'
                        ? Colors.white
                        : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Symptoms / Clinical Reason
          Text(
            'Symptoms / Clinical Reason',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _reasonController,
            decoration: InputDecoration(
              hintText: 'Describe signs, symptoms, or reason for visit...',
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: _commonReasons.map((reason) {
              return ActionChip(
                label: Text(reason),
                labelStyle: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
                padding: EdgeInsets.zero,
                onPressed: () =>
                    setState(() => _reasonController.text = reason),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded),
              label: Text(
                _isSubmitting
                    ? 'Booking Consultation...'
                    : 'Confirm & Schedule Consultation',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFBE123C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _isSubmitting ? null : _submitAppointment,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildScheduledTab(BuildContext context, ColorScheme scheme) {
    if (_isLoadingScheduled) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    if (_scheduledAppointments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.event_busy_rounded,
                  size: 40,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'No Consultations Scheduled',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'You have not scheduled any clinical consultations for ${widget.pet.name} yet.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => setState(() => _currentTabIndex = 0),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Schedule New Visit'),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadScheduledConsultations,
      child: ListView.separated(
        itemCount: _scheduledAppointments.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (ctx, index) {
          final apt = _scheduledAppointments[index];
          final aptId = apt['id'] as String;
          final dateStr = apt['appointment_date'] as String?;
          final status = (apt['status'] as String? ?? 'waiting').toLowerCase();
          final priority = (apt['priority'] as String? ?? 'routine')
              .toLowerCase();
          final reason = apt['reason'] as String? ?? 'General Consultation';
          final vetMap = apt['profiles'] as Map<String, dynamic>?;
          final clinicMap = apt['vet_clinics'] as Map<String, dynamic>?;

          final vetName =
              (vetMap?['full_name'] as String?)?.trim() ??
              'Attending Veterinarian';
          final displayVetName = vetName.toLowerCase().startsWith('dr.')
              ? vetName
              : 'Dr. $vetName';
          final clinicName =
              clinicMap?['name'] as String? ?? 'Veterinary Clinic';
          final clinicAddress =
              clinicMap?['address'] as String? ??
              (vetMap?['city'] as String? ?? '');

          DateTime? parsedDate;
          if (dateStr != null) {
            try {
              parsedDate = DateTime.parse(dateStr).toLocal();
            } catch (_) {}
          }

          Color statusColor;
          IconData statusIcon;
          String statusLabel;

          switch (status) {
            case 'confirmed':
              statusColor = const Color(0xFF10B981);
              statusIcon = Icons.check_circle_rounded;
              statusLabel = 'Confirmed';
              break;
            case 'completed':
              statusColor = const Color(0xFF3B82F6);
              statusIcon = Icons.task_alt_rounded;
              statusLabel = 'Completed';
              break;
            case 'cancelled':
              statusColor = const Color(0xFFEF4444);
              statusIcon = Icons.cancel_rounded;
              statusLabel = 'Cancelled';
              break;
            case 'waiting':
            default:
              statusColor = const Color(0xFFF59E0B);
              statusIcon = Icons.hourglass_top_rounded;
              statusLabel = 'Pending Triage';
              break;
          }

          final canCancel = status == 'waiting' || status == 'confirmed';

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row: Date and Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_month_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          parsedDate != null
                              ? DateFormat(
                                  'EEE, MMM d, yyyy',
                                ).format(parsedDate)
                              : 'Date Pending',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, size: 12, color: statusColor),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Doctor and Clinic Info
                Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: scheme.primary.withValues(alpha: 0.15),
                      child: Icon(
                        Icons.medical_services_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayVetName,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$clinicName${clinicAddress.isNotEmpty ? ' • $clinicAddress' : ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Reason & Priority
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reason: $reason',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (priority != 'routine')
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: priority == 'critical'
                                ? const Color(
                                    0xFFEF4444,
                                  ).withValues(alpha: 0.15)
                                : const Color(
                                    0xFFF59E0B,
                                  ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            priority.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: priority == 'critical'
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Cancellation Action
                if (canCancel) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _cancelAppointment(aptId),
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 14,
                        color: Color(0xFFEF4444),
                      ),
                      label: const Text(
                        'Cancel Appointment',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFEF4444),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuickActionRail extends ConsumerWidget {
  const _QuickActionRail({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = [
      QuickActionItemSpec(
        icon: Icons.calendar_month_rounded,
        title: 'Book\nConsultation',
        gradientColors: const [Color(0xFFC2512D), Color(0xFF9A3E20)],
        badgeText: 'VET',
        onTap: () => _showBookConsultationModal(context, ref),
      ),
      QuickActionItemSpec(
        icon: Icons.vaccines_rounded,
        title: 'Vaccines',
        gradientColors: const [Color(0xFF0F4C3A), Color(0xFF0A372A)],
        onTap: () => context.push(RoutePaths.ownerHealthVaccinations),
      ),
      QuickActionItemSpec(
        icon: Icons.history_rounded,
        title: 'Medical\nHistory',
        gradientColors: const [Color(0xFF1E4E79), Color(0xFF163A5C)],
        onTap: () => context.push(RoutePaths.ownerHealthMedical),
      ),
      QuickActionItemSpec(
        icon: Icons.monitor_weight_rounded,
        title: 'Weight\nAnalytics',
        gradientColors: const [Color(0xFF165B6B), Color(0xFF0F434F)],
        onTap: () => context.push(RoutePaths.ownerHealthGrowth),
      ),
      QuickActionItemSpec(
        icon: Icons.medication_rounded,
        title: 'Treatment\nPlans',
        gradientColors: const [Color(0xFF9A6F22), Color(0xFF7A5618)],
        onTap: () => context.push(RoutePaths.ownerHealthTreatment),
      ),
      QuickActionItemSpec(
        icon: Icons.folder_shared_rounded,
        title: 'Doc Vault',
        gradientColors: const [Color(0xFF3F4D7A), Color(0xFF2D3859)],
        onTap: () => context.push(RoutePaths.ownerHealthVault),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Quick Actions',
                style: context.textTheme.titleMedium?.copyWith(
                  fontWeight: AppTypography.bold,
                ),
              ),
              Text(
                '${actions.length} Tools',
                style: context.textTheme.labelSmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        QuickActionsGridContainer(
          items: actions,
          crossAxisCount: 3,
          tabletCrossAxisCount: 6,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Stat grid
// ═══════════════════════════════════════════════════════════════════

class _StatGrid extends ConsumerWidget {
  const _StatGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPet = ref.watch(selectedPetProvider);
    final petId = selectedPet?.id ?? '';
    final vaxAsync = petId.isNotEmpty
        ? ref.watch(vaccinationsProvider(petId))
        : null;
    final treatmentsAsync = petId.isNotEmpty
        ? ref.watch(treatmentPlansProvider(petId))
        : null;

    final vaxCount = vaxAsync?.valueOrNull?.length ?? 0;
    final vaxStr = vaxCount > 0 ? '$vaxCount Logged' : '0 Recorded';

    final medCount =
        treatmentsAsync?.valueOrNull
            ?.where((t) => t.status.toLowerCase() == 'active')
            .length ??
        0;
    final medStr = '$medCount Active';

    final weightStr = selectedPet?.weightKg != null
        ? '${selectedPet!.weightKg} kg'
        : '—';

    final upcomingAppt = petId.isNotEmpty
        ? ref.watch(upcomingAppointmentProvider(petId))
        : null;
    final nextVaccineDue = selectedPet != null
        ? ref
              .watch(petHealthSummaryProvider(selectedPet))
              .valueOrNull
              ?.nextVaccineDueDate
        : null;
    final nextApptStr = upcomingAppt != null
        ? DateFormat('MMM d').format(upcomingAppt.appointmentDate)
        : nextVaccineDue != null
        ? DateFormat('MMM d').format(nextVaccineDue)
        : '—';

    final stats = [
      _Stat(Icons.vaccines_rounded, 'Vaccinations', vaxStr),
      _Stat(
        Icons.event_rounded,
        upcomingAppt != null
            ? 'Next Appt'
            : (nextVaccineDue != null ? 'Vax Due' : 'Next Appt'),
        nextApptStr,
      ),
      _Stat(Icons.monitor_weight_rounded, 'Weight', weightStr),
      _Stat(Icons.medication_rounded, 'Medication', medStr),
    ];

    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [for (final s in stats) _StatTile(stat: s)],
    );
  }
}

class _Stat {
  const _Stat(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(stat.icon, color: scheme.primary, size: AppIconSizes.sm),
          AppSpacing.vGapXs,
          Text(
            stat.label,
            style: context.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            stat.value,
            style: context.textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: AppTypography.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Recent event + article
// ═══════════════════════════════════════════════════════════════════

class _RecentEventCard extends ConsumerWidget {
  const _RecentEventCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final selectedPet = ref.watch(selectedPetProvider);
    final petId = selectedPet?.id ?? '';
    final eventsAsync = petId.isNotEmpty
        ? ref.watch(healthTimelineEventsProvider(petId))
        : null;
    final recordsAsync = petId.isNotEmpty
        ? ref.watch(healthRecordsProvider(petId))
        : null;

    final recentEvent = eventsAsync?.valueOrNull?.firstOrNull;
    final recentRecord = recordsAsync?.valueOrNull?.firstOrNull;

    final title = recentEvent?.title ?? recentRecord?.title;
    final meta =
        recentEvent?.description ??
        recentRecord?.diagnosis ??
        (recentRecord != null
            ? 'Recorded by ${recentRecord.veterinarianName ?? 'Clinic'}'
            : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            'Recent Event',
            style: context.textTheme.titleLarge?.copyWith(
              fontWeight: AppTypography.semiBold,
            ),
          ),
        ),
        AppCard(
          onTap: () => context.pushNamed(RouteNames.ownerHealthTimeline),
          child: title != null
              ? HealthRecordRow(
                  leading: HealthCircleIcon(
                    icon: Icons.health_and_safety_rounded,
                    background: scheme.secondaryContainer,
                    foreground: scheme.onSecondaryContainer,
                  ),
                  title: title,
                  meta: [if (meta != null) HealthMetaLine(meta)],
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      HealthCircleIcon(
                        icon: Icons.event_note_rounded,
                        background: scheme.surfaceContainerHigh,
                        foreground: scheme.onSurfaceVariant,
                      ),
                      AppSpacing.hGapMd,
                      Expanded(
                        child: Text(
                          'No health events recorded yet',
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _ArticleCard extends ConsumerWidget {
  const _ArticleCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final pet = ref.watch(selectedPetProvider);

    String articleTitle = 'Companion Preventative Care Guide';
    String articleSubtitle = 'Health Hub • Evidence-Based Care';

    if (pet != null) {
      final species = pet.species.toLowerCase();
      final ageStr = pet.breedLine;
      if (species.contains('cat')) {
        articleTitle = 'Feline Hydration & Renal Health Essentials';
        articleSubtitle = 'Tailored for ${pet.name} • Feline Care';
      } else if (species.contains('dog')) {
        if (ageStr.toLowerCase().contains('mo') ||
            ageStr.toLowerCase().contains('puppy')) {
          articleTitle = 'Puppy Socialization & Nutrition Milestones';
          articleSubtitle = 'Tailored for ${pet.name} • Growth Guide';
        } else if (ageStr.contains(RegExp(r'([7-9]|1[0-9])\s*yr'))) {
          articleTitle = 'Maintaining Senior Dog Mobility & Vitality';
          articleSubtitle = 'Tailored for ${pet.name} • Senior Care';
        } else {
          articleTitle = 'Active Canine Joint Care & Nutrition';
          articleSubtitle = 'Tailored for ${pet.name} • Wellness Guide';
        }
      } else {
        articleTitle = '${pet.species} Preventative Care Essentials';
        articleSubtitle = 'Tailored for ${pet.name} • Health Hub';
      }
    }

    return AppCard(
      child: Row(
        children: [
          HealthCircleIcon(
            icon: Icons.menu_book_rounded,
            background: scheme.tertiaryContainer,
            foreground: scheme.onTertiaryContainer,
          ),
          AppSpacing.hGapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  articleTitle,
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: AppTypography.semiBold,
                  ),
                ),
                Text(
                  articleSubtitle,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.hGapSm,
          TextButton(
            onPressed: () => context.push(RoutePaths.ownerHealthTimeline),
            style: TextButton.styleFrom(foregroundColor: scheme.primary),
            child: const Text('Timeline'),
          ),
        ],
      ),
    );
  }
}
