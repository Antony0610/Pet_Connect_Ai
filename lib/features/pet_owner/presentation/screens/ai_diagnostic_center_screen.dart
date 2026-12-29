import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/ai_services/domain/services/ai_report_pdf_exporter.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_app_bar.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

/// Clinical AI Diagnostic Center & Veterinary Triage Engine.
/// Provides live multi-symptom triage, percentage differential probabilities,
/// evidence-based WSAVA home care guidance, toxic contraindication warnings, and 1-tap clinic escalation.
class AiDiagnosticCenterScreen extends ConsumerStatefulWidget {
  const AiDiagnosticCenterScreen({super.key});

  @override
  ConsumerState<AiDiagnosticCenterScreen> createState() =>
      _AiDiagnosticCenterScreenState();
}

class _AiDiagnosticCenterScreenState
    extends ConsumerState<AiDiagnosticCenterScreen> {
  static const double _maxContentWidth = 1000;
  String? _selectedPetId;
  String _selectedDuration = '< 24 Hours';
  final Set<String> _selectedSymptoms = {'Skin Itching & Redness'};
  final TextEditingController _notesController = TextEditingController();
  bool _isAnalyzing = false;
  _ClinicalAssessmentResult? _liveResult;

  final List<String> _commonSymptoms = const [
    'Skin Itching & Redness',
    'Vomiting / Nausea',
    'Diarrhea / Loose Stool',
    'Lethargy / Weakness',
    'Limping / Joint Stiffness',
    'Loss of Appetite',
    'Eye / Ear Discharge',
    'Coughing / Wheezing',
    'Fever / Warm Ears',
    'Sneezing / Nasal Drip',
    'Head Shaking / Ear Scratching',
    'Excessive Thirst / Urination',
  ];

  final List<String> _durations = const ['< 24 Hours', '1â€“3 Days', '1+ Week'];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _runClinicalDiagnostic(Pet pet) async {
    await HapticFeedback.mediumImpact();
    setState(() {
      _isAnalyzing = true;
    });

    final symptomsList = _selectedSymptoms.toList();
    final symptomsStr = symptomsList.isNotEmpty
        ? symptomsList.join(', ')
        : 'General wellness check';
    final notes = _notesController.text.trim();

    final petInfo =
        '${pet.name} (${pet.species}, ${pet.breed ?? "Unknown breed"}, Age: ${_formatAge(pet.dateOfBirth)}, Weight: ${pet.weightKg ?? "unknown"} kg)';

    final prompt =
        'Perform a certified veterinary clinical triage and differential diagnosis for:\n'
        'Patient: $petInfo\n'
        'Reported Symptoms: $symptomsStr\n'
        'Symptom Duration: $_selectedDuration\n'
        'Owner Observations: ${notes.isNotEmpty ? notes : "None"}\n\n'
        'Output ONLY a valid JSON object with these exact keys:\n'
        '{\n'
        '  "risk_level": "LOW RISK" or "MODERATE RISK" or "ELEVATED / EMERGENCY RISK",\n'
        '  "primary_condition": "Short clear medical title",\n'
        '  "summary": "Clear, compassionate 2-3 sentence pathophysiological explanation tailored to ${pet.name}",\n'
        '  "differentials": [\n'
        '    {"name": "Condition 1", "prob": "85%"},\n'
        '    {"name": "Condition 2", "prob": "60%"},\n'
        '    {"name": "Condition 3", "prob": "35%"}\n'
        '  ],\n'
        '  "home_care": [\n'
        '    "Actionable WSAVA first-aid step 1",\n'
        '    "Actionable WSAVA first-aid step 2",\n'
        '    "Actionable WSAVA first-aid step 3"\n'
        '  ],\n'
        '  "contraindications": "Warning on dangerous human drugs (e.g. Paracetamol, Ibuprofen, Aspirin) and toxic actions to avoid",\n'
        '  "emergency_red_flags": [\n'
        '    "Red-flag symptom 1",\n'
        '    "Red-flag symptom 2"\n'
        '  ]\n'
        '}';

    String? replyText;
    try {
      final res = await ref
          .read(supabaseClientProvider)
          .functions
          .invoke(
            'ai-assistant',
            body: {
              'prompt': prompt,
              'pet_id': pet.id,
              'rag_context':
                  'Species: ${pet.species}, Breed: ${pet.breed}, Weight: ${pet.weightKg ?? 15}kg',
            },
          )
          .timeout(const Duration(seconds: 20));
      final data = res.data as Map<String, dynamic>?;
      if (res.status < 400 && data?['degraded'] != true) {
        replyText = data?['reply'] as String?;
      }
    } catch (e) {
      ref
          .read(loggerProvider)
          .warning('AI diagnostic center invoke failed: $e');
    }

    if (!mounted) return;

    if (replyText != null && replyText.isNotEmpty) {
      final parsed = _parseClinicalJsonOrText(replyText, pet.name, symptomsStr);
      setState(() {
        _isAnalyzing = false;
        _liveResult = parsed;
      });
    } else {
      // Honest degraded state â€” never fabricate diagnostic certainty when AI fails
      setState(() {
        _isAnalyzing = false;
        _liveResult = null;
      });
      if (mounted) {
        context.showErrorSnack(
          'AI triage is temporarily unavailable. For urgent or worsening symptoms, contact a veterinarian directly.',
        );
      }
    }
  }

  String _formatAge(DateTime? dob) {
    if (dob == null) return 'Adult';
    final now = DateTime.now();
    final yrs = now.year - dob.year;
    return yrs > 0 ? '$yrs yrs' : '${now.month - dob.month} mos';
  }

  _ClinicalAssessmentResult _parseClinicalJsonOrText(
    String rawText,
    String petName,
    String symptoms,
  ) {
    try {
      String jsonStr = rawText;
      if (rawText.contains('```json')) {
        jsonStr = rawText.split('```json')[1].split('```')[0].trim();
      } else if (rawText.contains('```')) {
        jsonStr = rawText.split('```')[1].split('```')[0].trim();
      } else if (rawText.contains('{') && rawText.contains('}')) {
        final start = rawText.indexOf('{');
        final end = rawText.lastIndexOf('}') + 1;
        jsonStr = rawText.substring(start, end).trim();
      }

      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final risk =
          (map['risk_level'] as String?)?.toUpperCase() ?? 'MODERATE RISK';
      final primary =
          (map['primary_condition'] as String?) ??
          'Acute Allergic / Inflammatory Response';
      final summary =
          (map['summary'] as String?) ??
          'Clinical triage evaluation completed for $petName.';

      final diffs = <_Differential>[];
      final rawDiffs = map['differentials'];
      if (rawDiffs is List) {
        for (final item in rawDiffs) {
          if (item is Map) {
            final name = item['name']?.toString().trim();
            final prob = (item['prob'] ?? item['percentage'])
                ?.toString()
                .trim();
            if (name != null && name.isNotEmpty) {
              diffs.add(
                _Differential(
                  name,
                  (prob != null && prob.isNotEmpty) ? prob : 'N/A',
                ),
              );
            }
          }
        }
      }

      final homeCareList = <String>[];
      final rawHomeCare = map['home_care'];
      if (rawHomeCare is List) {
        for (final item in rawHomeCare) {
          homeCareList.add(item.toString());
        }
      } else if (rawHomeCare is String) {
        homeCareList.add(rawHomeCare);
      }
      if (homeCareList.isEmpty) {
        homeCareList.addAll([
          'Maintain strict hydration and monitor energy/vital signs.',
          'Provide a clean, quiet resting area and prevent licking/scratching.',
          'Consult your veterinarian if symptoms escalate or persist.',
        ]);
      }

      String contra =
          'DO NOT administer human pain medications (Paracetamol, Ibuprofen, Aspirin) as they cause fatal organ toxicity in pets.';
      final rawContra = map['contraindications'];
      if (rawContra is List && rawContra.isNotEmpty) {
        contra = rawContra.map((e) => e.toString()).join('\nâ€¢ ');
        contra = 'â€¢ $contra';
      } else if (rawContra is String && rawContra.isNotEmpty) {
        contra = rawContra;
      }

      final redFlags = <String>[];
      final rawRedFlags = map['emergency_red_flags'];
      if (rawRedFlags is List) {
        for (final item in rawRedFlags) {
          redFlags.add(item.toString());
        }
      }
      if (redFlags.isEmpty) {
        redFlags.addAll([
          'Pale or white gums, laboured breathing, or collapse.',
          'Continuous vomiting or dark blood in stool.',
          'Severe acute swelling or extreme abdominal distress.',
        ]);
      }

      return _ClinicalAssessmentResult(
        riskLevel: risk,
        primaryCondition: primary,
        summary: summary,
        differentials: diffs,
        homeCare: homeCareList,
        contraindications: contra,
        emergencyRedFlags: redFlags,
      );
    } catch (_) {
      // Fallback clean text parser
      final cleanText = rawText
          .replaceAll(RegExp(r'```[a-zA-Z]*'), '')
          .replaceAll(RegExp(r'[\{\}\[\]"]'), '')
          .trim();

      String risk = 'MODERATE RISK';
      if (rawText.toLowerCase().contains('elevated') ||
          rawText.toLowerCase().contains('emergency')) {
        risk = 'ELEVATED / EMERGENCY RISK';
      } else if (rawText.toLowerCase().contains('low risk')) {
        risk = 'LOW RISK';
      }

      return _ClinicalAssessmentResult(
        riskLevel: risk,
        primaryCondition: 'Clinical Assessment: $symptoms',
        summary: cleanText.isNotEmpty
            ? cleanText
            : 'Unable to parse structured triage output for $petName.',
        differentials: const [],
        homeCare: [
          'Maintain fresh water access to prevent dehydration.',
          'Monitor breathing, alertness, appetite, and symptoms closely.',
          'Seek an in-person veterinary exam if symptoms persist or worsen.',
        ],
        contraindications:
            'DO NOT administer human pain medications (Paracetamol, Ibuprofen, Aspirin) as they cause severe acute toxicity.',
        emergencyRedFlags: [
          'Persistent vomiting or inability to keep water down.',
          'Pale gums, labored breathing, or sudden weakness.',
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allPets = ref.watch(petsProvider).asData?.value ?? [];
    final selectedPet = _selectedPetId != null
        ? (allPets.where((p) => p.id == _selectedPetId).firstOrNull ??
              allPets.firstOrNull)
        : allPets.firstOrNull;

    final petName = selectedPet?.name ?? 'Companion';

    return Scaffold(
      appBar: OwnerGlassAppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => GoRouter.of(context).pop(),
        ),
        title: Text(
          'AI Diagnostic Center',
          style: context.textTheme.headlineSmall?.copyWith(
            color: scheme.primary,
            fontWeight: AppTypography.bold,
            letterSpacing: -0.25,
          ),
        ),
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
                // â”€â”€ Patient Selector â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                Text(
                  'Active Patient Profile',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? scheme.primary : const Color(0xFF0E1210),
                    fontSize: 13,
                  ),
                ),
                AppSpacing.vGapXs,
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: allPets.map((p) {
                      final isSelected = (selectedPet?.id == p.id);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: const Icon(Icons.pets, size: 16),
                          label: Text('${p.name} (${p.species})'),
                          selected: isSelected,
                          selectedColor: scheme.primaryContainer,
                          backgroundColor: isDark
                              ? const Color(0xFF1C2420)
                              : const Color(0xFFF1F5F9),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isSelected
                                ? (isDark
                                      ? Colors.white
                                      : scheme.onPrimaryContainer)
                                : (isDark
                                      ? const Color(0xFFCBD5E1)
                                      : const Color(0xFF0E1210)),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? scheme.primary
                                : (isDark
                                      ? const Color(0xFF2E3A34)
                                      : const Color(0xFFCBD5E1)),
                          ),
                          onSelected: (val) {
                            if (val) {
                              setState(() {
                                _selectedPetId = p.id;
                                _liveResult = null;
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                AppSpacing.vGapLg,

                // â”€â”€ Multi-Symptom Selector â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                Text(
                  'Select Observed Symptoms (${_selectedSymptoms.length} selected)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? scheme.primary : const Color(0xFF0E1210),
                    fontSize: 13,
                  ),
                ),
                AppSpacing.vGapXs,
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _commonSymptoms.map((symp) {
                    final isSelected = _selectedSymptoms.contains(symp);
                    return FilterChip(
                      label: Text(symp),
                      selected: isSelected,
                      selectedColor: isDark
                          ? scheme.primary.withValues(alpha: 0.25)
                          : scheme.primaryContainer,
                      checkmarkColor: isDark
                          ? scheme.primary
                          : scheme.onPrimaryContainer,
                      backgroundColor: isDark
                          ? const Color(0xFF1C2420)
                          : const Color(0xFFF1F5F9),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: isSelected
                            ? (isDark
                                  ? Colors.white
                                  : scheme.onPrimaryContainer)
                            : (isDark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF0E1210)),
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? scheme.primary
                            : (isDark
                                  ? const Color(0xFF2E3A34)
                                  : const Color(0xFFCBD5E1)),
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedSymptoms.add(symp);
                          } else {
                            if (_selectedSymptoms.length > 1) {
                              _selectedSymptoms.remove(symp);
                            }
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                AppSpacing.vGapLg,

                // â”€â”€ Symptom Duration Selector â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                Text(
                  'Symptom Duration',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? scheme.primary : const Color(0xFF0E1210),
                    fontSize: 13,
                  ),
                ),
                AppSpacing.vGapXs,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: _durations.map((dur) {
                    final isSelected = _selectedDuration == dur;
                    return FilterChip(
                      avatar: Icon(
                        Icons.timer_outlined,
                        size: 16,
                        color: isSelected
                            ? (isDark
                                  ? scheme.primary
                                  : scheme.onPrimaryContainer)
                            : (isDark
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF64748B)),
                      ),
                      label: Text(dur),
                      selected: isSelected,
                      selectedColor: isDark
                          ? scheme.primary.withValues(alpha: 0.25)
                          : scheme.primaryContainer,
                      backgroundColor: isDark
                          ? const Color(0xFF1C2420)
                          : const Color(0xFFF1F5F9),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: isSelected
                            ? (isDark
                                  ? Colors.white
                                  : scheme.onPrimaryContainer)
                            : (isDark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF0E1210)),
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? scheme.primary
                            : (isDark
                                  ? const Color(0xFF2E3A34)
                                  : const Color(0xFFCBD5E1)),
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedDuration = dur);
                        }
                      },
                    );
                  }).toList(),
                ),
                AppSpacing.vGapLg,

                // â”€â”€ Owner Observations Text Field â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF0E1210),
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Additional Clinical Observations (Optional)',
                    hintText:
                        'e.g., Scratching behind ears after walk, mild lethargy...',
                    labelStyle: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                    hintStyle: TextStyle(
                      color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                AppSpacing.vGapLg,

                // â”€â”€ Run AI Diagnostic Button â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isAnalyzing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.psychology_outlined, size: 22),
                    label: Text(
                      _isAnalyzing
                          ? 'Running Clinical AI Triage...'
                          : 'Run Full AI Clinical Diagnostic',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: (_isAnalyzing || selectedPet == null)
                        ? null
                        : () => _runClinicalDiagnostic(selectedPet),
                  ),
                ),
                AppSpacing.vGapXl,

                // â”€â”€ Live Assessment Result Dashboard â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                if (_liveResult != null) ...[
                  _buildDiagnosticResultCard(
                    context,
                    _liveResult!,
                    selectedPet!,
                  ),
                  AppSpacing.vGapXl,
                ],

                // â”€â”€ Veterinary Escalation Banner â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                AppCard(
                  backgroundColor: isDark
                      ? scheme.primaryContainer.withValues(alpha: 0.25)
                      : const Color(0xFFF0FDF4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_hospital_outlined,
                        color: scheme.primary,
                        size: 28,
                      ),
                      AppSpacing.hGapMd,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Need Professional Confirmation?',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0E1210),
                              ),
                            ),
                            Text(
                              'Connect directly with verified veterinarians on PetConnect AI.',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.share, size: 16),
                        label: const Text('Share Record'),
                        onPressed: _liveResult == null
                            ? null
                            : () {
                                final shareText =
                                    '''
ðŸ©º PetConnect AI Clinical Assessment
Patient: $petName
Symptoms: ${_selectedSymptoms.join(", ")}
Duration: $_selectedDuration
Assessed Risk: ${_liveResult!.riskLevel}
Primary Condition: ${_liveResult!.primaryCondition}

Clinical Findings:
${_liveResult!.summary}
''';
                                ExternalActions.shareText(
                                  shareText,
                                  subject: 'Clinical Triage Record: $petName',
                                );
                              },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDiagnosticResultCard(
    BuildContext context,
    _ClinicalAssessmentResult data,
    Pet pet,
  ) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEmergency = data.riskLevel.contains('EMERGENCY');
    final isLowRisk = data.riskLevel.contains('LOW');

    final riskColor = isEmergency
        ? (isDark ? const Color(0xFFF08A65) : const Color(0xFF9E3A1C))
        : (isLowRisk
              ? (isDark ? const Color(0xFF5CC4A0) : const Color(0xFF0F4C3A))
              : (isDark ? const Color(0xFFE0BA68) : const Color(0xFF785312)));
    final riskFg =
        ThemeData.estimateBrightnessForColor(riskColor) == Brightness.dark
        ? Colors.white
        : const Color(0xFF111412);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerLowest : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: riskColor.withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: riskColor.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // â”€â”€ Header Banner â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: riskColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isEmergency
                      ? Icons.warning_rounded
                      : (isLowRisk
                            ? Icons.check_circle
                            : Icons.health_and_safety),
                  color: riskColor,
                  size: 26,
                ),
              ),
              AppSpacing.hGapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Triage: ${pet.name}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: isDark ? Colors.white : const Color(0xFF0E1210),
                      ),
                    ),
                    Text(
                      data.primaryCondition,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? Colors.white70
                            : const Color(0xFF2E3A34),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: riskColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  data.riskLevel,
                  style: TextStyle(
                    color: riskFg,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.vGapLg,

          // â”€â”€ Differential Breakdown Bars â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Text(
            'DIFFERENTIAL PROBABILITY SPECTRUM',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? scheme.primary : const Color(0xFF0F766E),
            ),
          ),
          AppSpacing.vGapSm,
          for (final diff in data.differentials) ...[
            _buildProbabilityBar(
              context,
              label: diff.label,
              percent: diff.percent,
              color: scheme.primary,
              isDark: isDark,
            ),
            const SizedBox(height: 6),
          ],
          AppSpacing.vGapLg,

          // â”€â”€ Clinical Synthesis â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Text(
            'CLINICAL SYNTHESIS & FINDINGS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? scheme.primary : const Color(0xFF0F766E),
            ),
          ),
          AppSpacing.vGapXs,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? scheme.surfaceContainerHigh.withValues(alpha: 0.3)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? scheme.outlineVariant.withValues(alpha: 0.3)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              data.summary,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: isDark ? Colors.white : const Color(0xFF1C2420),
              ),
            ),
          ),
          AppSpacing.vGapLg,

          // â”€â”€ Actionable Home Care â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Text(
            'RECOMMENDED HOME CARE & FIRST AID',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? scheme.primary : const Color(0xFF0F766E),
            ),
          ),
          AppSpacing.vGapXs,
          for (final step in data.homeCare) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C2420)
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: isDark ? Colors.white : const Color(0xFF1C2420),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          AppSpacing.vGapLg,

          // â”€â”€ Contraindication Safety Warning â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFEF4444), width: 1.5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.dangerous_outlined,
                  color: Color(0xFFDC2626),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data.contraindications,
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFF991B1B),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.vGapLg,

          // â”€â”€ Action Buttons â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('Export PDF'),
                  onPressed: () {
                    final profile = ref
                        .read(currentUserProfileProvider)
                        .valueOrNull;
                    AiReportPdfExporter.exportAndShare(
                      context: context,
                      pet: pet,
                      owner: profile,
                      reportTitle: 'Clinical Diagnostic Triage',
                      reportRange: _selectedDuration,
                      reportSummary: data.summary,
                    );
                  },
                ),
              ),
              AppSpacing.hGapSm,
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.chat_outlined, size: 16),
                  label: const Text('Consult AI Chat'),
                  onPressed: () {
                    context.push(
                      '${RoutePaths.ownerAiChat}?prompt=${Uri.encodeComponent("I have a clinical question about ${pet.name}'s diagnosis: ${data.primaryCondition}. Details: ${data.summary}")}',
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProbabilityBar(
    BuildContext context, {
    required String label,
    required String percent,
    required Color color,
    required bool isDark,
  }) {
    final numVal = double.tryParse(percent.replaceAll('%', '')) ?? 50.0;
    final progress = (numVal / 100.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : const Color(0xFF1C2420),
              ),
            ),
            Text(
              percent,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? color : const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: color.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}

class _ClinicalAssessmentResult {
  const _ClinicalAssessmentResult({
    required this.riskLevel,
    required this.primaryCondition,
    required this.summary,
    required this.differentials,
    required this.homeCare,
    required this.contraindications,
    required this.emergencyRedFlags,
  });

  final String riskLevel;
  final String primaryCondition;
  final String summary;
  final List<_Differential> differentials;
  final List<String> homeCare;
  final String contraindications;
  final List<String> emergencyRedFlags;
}

class _Differential {
  const _Differential(this.label, this.percent);
  final String label;
  final String percent;
}
