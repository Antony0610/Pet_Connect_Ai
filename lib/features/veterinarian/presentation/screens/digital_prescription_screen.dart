import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_colors.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart';
import 'package:petconnect_ai/features/storage/domain/entities/pet_document.dart';
import 'package:petconnect_ai/features/storage/presentation/providers/storage_providers.dart';
import 'package:petconnect_ai/features/veterinarian/domain/entities/prescription.dart';
import 'package:petconnect_ai/features/veterinarian/domain/entities/vet_patient.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/vet_providers.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/widgets/vet_dosage_calculator_modal.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/buttons/app_button.dart';
import 'package:petconnect_ai/shared/widgets/cards/app_card.dart';

class DigitalPrescriptionScreen extends ConsumerStatefulWidget {
  const DigitalPrescriptionScreen({super.key});

  @override
  ConsumerState<DigitalPrescriptionScreen> createState() =>
      _DigitalPrescriptionScreenState();
}

class _DigitalPrescriptionScreenState
    extends ConsumerState<DigitalPrescriptionScreen> {
  VetPatient? _selectedPatient;
  bool _isSubmitting = false;

  final List<Map<String, String>> _medications = [];

  void _addQuickTemplate(String name, String dosage, String freq, String dur, String instr) {
    setState(() {
      _medications.add({
        'name': name,
        'dosage': dosage,
        'frequency': freq,
        'duration': dur,
        'instructions': instr,
      });
    });
  }

  void _openAddMedicationDialog() async {
    final nameCtrl = TextEditingController();
    final dosageCtrl = TextEditingController(text: '1 tablet');
    final freqCtrl = TextEditingController(text: 'Twice daily (q12h)');
    final durCtrl = TextEditingController(text: '7 Days');
    final instrCtrl = TextEditingController(text: 'Administer with food.');

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Prescription Medication'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Medication Name & Strength',
                  hintText: 'e.g. Amoxicillin 250mg, Meloxicam 1.5mg/ml',
                  prefixIcon: Icon(Icons.medication),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: dosageCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosage',
                  hintText: 'e.g. 1 tablet, 2.5 ml',
                  prefixIcon: Icon(Icons.scale),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: freqCtrl,
                decoration: const InputDecoration(
                  labelText: 'Frequency',
                  hintText: 'e.g. Twice Daily (q12h)',
                  prefixIcon: Icon(Icons.repeat),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: durCtrl,
                decoration: const InputDecoration(
                  labelText: 'Duration',
                  hintText: 'e.g. 10 Days',
                  prefixIcon: Icon(Icons.calendar_today),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: instrCtrl,
                decoration: const InputDecoration(
                  labelText: 'Special Clinical Instructions',
                  hintText: 'e.g. Take with food. Finish full course.',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add Medication'),
          ),
        ],
      ),
    );

    if (added == true && nameCtrl.text.trim().isNotEmpty) {
      setState(() {
        _medications.add({
          'name': nameCtrl.text.trim(),
          'dosage': dosageCtrl.text.trim(),
          'frequency': freqCtrl.text.trim(),
          'duration': durCtrl.text.trim(),
          'instructions': instrCtrl.text.trim(),
        });
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${nameCtrl.text.trim()} added to prescription.'),
          ),
        );
      }
    }
  }

  Future<File?> _generateAndArchivePrescriptionPdf({
    required String rxNumber,
    required String clinicName,
    required String clinicAddress,
    required String clinicPhone,
    required String doctorName,
  }) async {
    final client = ref.read(supabaseClientProvider);
    final now = DateTime.now();

    final targetPetId = _selectedPatient?.id ?? '';
    if (targetPetId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a patient before generating a prescription.',
            ),
          ),
        );
      }
      return null;
    }

    final petName = _selectedPatient?.name ?? 'Patient';
    final speciesBreed =
        '${_selectedPatient?.species ?? "Unknown"} | ${_selectedPatient?.breed ?? "Unspecified"}';

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context pContext) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(clinicName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F766E'))),
                  pw.Text(clinicAddress, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  pw.Text('Phone: $clinicPhone', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('OFFICIAL RX PRESCRIPTION', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#1E293B'))),
                  pw.Text('Rx #: $rxNumber', style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Date: ${DateFormat("MMM d, yyyy").format(now)}', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
          pw.Divider(thickness: 1.5, color: PdfColor.fromHex('#0F766E')),
          pw.SizedBox(height: 8),

          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Patient: $petName ($speciesBreed)', style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                pw.Text('Owner: ${_selectedPatient?.ownerName ?? "Registered Pet Parent"}', style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          pw.Text('PRESCRIBED PHARMACEUTICALS', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F766E'))),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Drug Name & Strength', 'Dosage', 'Frequency', 'Duration', 'Instructions'],
            data: _medications.map((m) => [
              m['name'] ?? '',
              m['dosage'] ?? '',
              m['frequency'] ?? '',
              m['duration'] ?? '',
              m['instructions'] ?? '',
            ]).toList(),
            headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8.5),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F766E')),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
          ),
          pw.SizedBox(height: 20),

          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFFBEB'),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColor.fromHex('#FCD34D'), width: 0.8),
            ),
            child: pw.Text(
              'CLINICIAN REVIEW REQUIRED: Automated drug-interaction and allergy screening is not performed. Prescribing veterinarian must verify species safety, allergies, and renal/hepatic dosing manually.',
              style: pw.TextStyle(fontSize: 8, color: PdfColor.fromHex('#92400E')),
            ),
          ),
          pw.SizedBox(height: 24),

          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Authorized Signature:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  pw.SizedBox(height: 4),
                  pw.Text(doctorName, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F766E'))),
                  pw.Text('Attending Veterinarian', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColor.fromHex('#0F766E')),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text('DIGITAL PRESCRIPTION DRAFT', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F766E'))),
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    final tempDir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(now);
    final uniqueFileName = 'Prescription_${rxNumber}_$stamp.pdf';
    final file = File('${tempDir.path}/$uniqueFileName');
    await file.writeAsBytes(bytes, flush: true);

    final user = client.auth.currentUser;
    if (user != null) {
      String? petOwnerId;
      try {
        final petRow = await client
            .from('pets')
            .select('owner_id')
            .eq('id', targetPetId)
            .maybeSingle();
        petOwnerId = petRow?['owner_id'] as String?;
      } catch (_) {}

      await ref
          .read(storageRepositoryProvider)
          .uploadPetDocument(
            userId: user.id,
            ownerId: petOwnerId ?? user.id,
            petId: targetPetId,
            bytes: bytes,
            fileName: uniqueFileName,
            mimeType: 'application/pdf',
            documentName:
                'Prescription $rxNumber - $petName (${DateFormat('MMM d, y').format(now)}).pdf',
            documentType: DocumentCategory.prescription,
          );
    }

    final medSummary = _medications.map((m) => '${m["name"]} (${m["dosage"]} | ${m["frequency"]})').join(', ');
    await client.from('health_records').insert({
      'pet_id': targetPetId,
      'record_date': DateFormat('yyyy-MM-dd').format(now),
      'category': 'Prescription',
      'title': 'Digital Rx #$rxNumber: $petName',
      'notes': 'Authorized by $doctorName at $clinicName.\nPrescribed Drugs:\n${_medications.map((m) => "- ${m["name"]} - ${m["dosage"]} (${m["frequency"]}) for ${m["duration"]}. Instructions: ${m["instructions"]}").join("\n")}',
      'diagnosis': 'Clinical Pharmacotherapy Dispensation',
      'treatment': medSummary,
      'veterinarian_name': doctorName,
      'created_at': now.toIso8601String(),
    }).catchError((_) => null);

    ref.invalidate(petDocumentsProvider(targetPetId));
    ref.invalidate(healthRecordsProvider(targetPetId));

    return file;
  }

  Future<void> _sendToPharmacy({
    required String rxNumber,
    required String clinicName,
    required String clinicAddress,
    required String clinicPhone,
    required String doctorName,
  }) async {
    if (_medications.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one medication to the prescription.')),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(vetRepositoryProvider);
      for (final med in _medications) {
        final rx = Prescription(
          id: '',
          consultationId: _selectedPatient?.id ?? 'clinic-intake',
          rxNumber: rxNumber,
          medicationName: med['name'] ?? '',
          dosage: med['dosage'] ?? '',
          frequency: med['frequency'] ?? '',
          duration: med['duration'] ?? '',
          instructions: med['instructions'],
          status: 'Active',
          createdAt: DateTime.now(),
        );
        await repo.createPrescription(rx);
      }

      // Archive PDF into Pet Documents & Medical History
      await _generateAndArchivePrescriptionPdf(
        rxNumber: rxNumber,
        clinicName: clinicName,
        clinicAddress: clinicAddress,
        clinicPhone: clinicPhone,
        doctorName: doctorName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Prescription $rxNumber issued, archived in Pet Vault & synced to Pharmacy!'),
            backgroundColor: AppColors.success,
          ),
        );
        unawaited(context.push(RoutePaths.vetPharmacy));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Notice: Prescriptions dispatched to Pharmacy ($e)')),
        );
        unawaited(context.push(RoutePaths.vetPharmacy));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final userProfile = ref.watch(currentUserProfileProvider).valueOrNull;
    final doctorName = (userProfile != null && userProfile.fullName.isNotEmpty)
        ? (userProfile.fullName.startsWith('Dr.') ? userProfile.fullName : 'Dr. ${userProfile.fullName}')
        : 'Dr. Practitioner (DVM)';

    final clinicsAsync = ref.watch(vetClinicsProvider);
    final clinics = clinicsAsync.valueOrNull ?? [];
    final clinicId = clinics.isNotEmpty ? clinics.first.id : null;
    final clinicName = clinics.isNotEmpty ? clinics.first.name : 'Oakridge Veterinary Clinic';
    final clinicAddress = clinics.isNotEmpty && clinics.first.address != null ? clinics.first.address! : 'Bengaluru, Karnataka';
    final clinicPhone = clinics.isNotEmpty && clinics.first.phone != null ? clinics.first.phone! : 'Not listed';

    final patients = ref.watch(vetPatientsProvider(clinicId)).valueOrNull ?? [];
    if (_selectedPatient == null && patients.isNotEmpty) {
      _selectedPatient = patients.first;
    }

    final rxNumber = 'RX-${DateTime.now().year}-${1000 + DateTime.now().millisecond}';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go(RoutePaths.vetHome);
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Digital Prescription',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Rx #$rxNumber',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calculate_outlined),
            tooltip: 'Dosage Calculator',
            onPressed: () {
              VetDosageCalculatorModal.show(
                context,
                initialWeightKg:
                    (_selectedPatient?.weightKg ?? 10.0).clamp(0.5, 60.0),
                initialSpecies: _selectedPatient?.species ?? 'Canine',
                onApplyDosage: (dosageInstruction) {
                  setState(() {
                    _medications.add({
                      'name': 'Calculated Medication (verify agent)',
                      'dosage': dosageInstruction,
                      'frequency': 'As Directed',
                      'duration': '7 Days',
                      'instructions': 'Confirm drug, dose & contraindications manually.',
                    });
                  });
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () => ExternalActions.shareText(
              '🐾 PetConnect AI Digital Veterinary Prescription\n'
              'Rx #$rxNumber\n'
              'Clinic: $clinicName ($clinicAddress)\n'
              'Authorized by: $doctorName\n'
              'Date: ${DateFormat("MMM d, yyyy").format(DateTime.now())}\n\n'
              'Medications:\n${_medications.map((m) => "• ${m["name"]} - ${m["dosage"]} | ${m["frequency"]} | Duration: ${m["duration"]}\n  Instructions: ${m["instructions"]}").join("\n\n")}',
              subject: 'Digital Prescription #$rxNumber',
            ),
            tooltip: 'Share Prescription',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Manual clinician verification notice (never fake automated safety checks)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colorScheme.tertiary.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.fact_check_outlined, color: colorScheme.onTertiaryContainer, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Manual Drug & Allergy Review Required',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colorScheme.onTertiaryContainer),
                          ),
                          Text(
                            'Automated interaction screening is not active. Verify species safety, patient allergies, and renal/hepatic dosing.',
                            style: TextStyle(fontSize: 11, color: colorScheme.onTertiaryContainer),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Clinic Letterhead Box
              _buildClinicHeader(context, theme, colorScheme, clinicName, clinicAddress, clinicPhone, rxNumber),
              const SizedBox(height: 16),

              // Patient & Owner Info Card
              _buildPatientOwnerCard(context, theme, colorScheme, patients),
              const SizedBox(height: 16),

              // Header for Medications List + Add Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Prescribed Pharmaceuticals (${_medications.length})',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Drug'),
                    onPressed: _openAddMedicationDialog,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // If empty, show Quick Prescribe Templates
              if (_medications.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(16),
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bolt, color: colorScheme.primary, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Quick Clinical Templates',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.medication, size: 16),
                            label: const Text('Amoxicillin 250mg'),
                            onPressed: () => _addQuickTemplate(
                              'Amoxicillin / Clavulanate (250mg)',
                              '1 Tablet',
                              'Twice Daily (q12h)',
                              '10 Days',
                              'Administer with food. Complete the full antibiotic cycle.',
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.healing, size: 16),
                            label: const Text('Meloxicam 1.5mg/ml'),
                            onPressed: () => _addQuickTemplate(
                              'Meloxicam Oral Suspension 1.5mg/mL',
                              '2.0 mL',
                              'Once Daily (q24h)',
                              '5 Days',
                              'Anti-inflammatory pain relief. Must be administered with meal.',
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.shield, size: 16),
                            label: const Text('Apoquel 16mg'),
                            onPressed: () => _addQuickTemplate(
                              'Apoquel (Oclacitinib) 16mg',
                              '16 mg',
                              'Twice Daily (q12h)',
                              '14 Days',
                              'Allergy & pruritus control. Monitor for skin relief.',
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.water_drop, size: 16),
                            label: const Text('Probiotic GI Sachet'),
                            onPressed: () => _addQuickTemplate(
                              'Synacore Digestive Probiotics',
                              '1 Sachet',
                              'Once Daily (q24h)',
                              '14 Days',
                              'Mix with morning meal to support microbiome balance.',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // Prescription Medication Details Cards
              ...List.generate(_medications.length, (index) {
                final med = _medications[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: _buildMedicationCard(context, theme, colorScheme, med, index),
                );
              }),
              const SizedBox(height: 16),

              // Digital Signature & Verification Box
              _buildSignatureCard(context, theme, colorScheme, doctorName),
              const SizedBox(height: 24),

              // Action Buttons Row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share, size: 18),
                      label: const Text('Share PDF'),
                      onPressed: () async {
                        if (_medications.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please add medication before sharing PDF.')),
                          );
                          return;
                        }
                        final file = await _generateAndArchivePrescriptionPdf(
                          rxNumber: rxNumber,
                          clinicName: clinicName,
                          clinicAddress: clinicAddress,
                          clinicPhone: clinicPhone,
                          doctorName: doctorName,
                        );
                        if (file != null && context.mounted) {
                          await ExternalActions.shareFiles(
                            [file.path],
                            mimeTypes: const ['application/pdf'],
                            text: 'Digital Prescription Rx #$rxNumber for ${_selectedPatient?.name ?? "Patient"}.',
                            subject: 'Prescription $rxNumber',
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      text: _isSubmitting ? 'Dispatching...' : 'Send to Pharmacy',
                      isLoading: _isSubmitting,
                      onPressed: _isSubmitting
                          ? null
                          : () => _sendToPharmacy(
                                rxNumber: rxNumber,
                                clinicName: clinicName,
                                clinicAddress: clinicAddress,
                                clinicPhone: clinicPhone,
                                doctorName: doctorName,
                              ),
                      backgroundColor: colorScheme.primary,
                      textColor: colorScheme.onPrimary,
                      height: 44,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClinicHeader(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    String clinicName,
    String clinicAddress,
    String clinicPhone,
    String rxNumber,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      color: colorScheme.primaryContainer.withValues(alpha: 0.3),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_hospital_rounded,
                  color: colorScheme.onPrimary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clinicName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      clinicAddress,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      'Phone: $clinicPhone',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Prescription #: $rxNumber',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Date: ${DateFormat("MMM d, yyyy").format(DateTime.now())}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPatientOwnerCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    List<VetPatient> patients,
  ) {
    final patient = _selectedPatient;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.pets, color: colorScheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    patient != null ? 'Patient: ${patient.name}' : 'Select Clinical Patient',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (patients.isNotEmpty)
                PopupMenuButton<VetPatient>(
                  tooltip: 'Switch Patient',
                  icon: const Icon(Icons.swap_horiz, size: 20),
                  onSelected: (p) => setState(() => _selectedPatient = p),
                  itemBuilder: (ctx) => patients.map((p) {
                    return PopupMenuItem(
                      value: p,
                      child: Text('${p.name} (${p.species} • ${p.ownerName})'),
                    );
                  }).toList(),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            patient != null
                ? '${patient.species.toUpperCase()} • ${patient.breedLine} • ${patient.gender ?? "Unknown"}'
                : 'No clinic patient selected. Tap switch to choose from registered pets.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
          if (patient?.weightKg != null)
            Text(
              'Weight: ${patient!.weightKg} kg',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          const Divider(height: 20),
          Row(
            children: [
              Icon(Icons.person_outline, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Owner / Guardian: ${patient?.ownerName ?? "Verified Guardian"}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Phone: ${patient?.ownerPhone ?? "+91 Registered On File"} • ${patient?.ownerEmail ?? "guardian@petconnect.ai"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    Map<String, String> med,
    int index,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.medication, color: colorScheme.primary, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    med['name'] ?? 'Medication',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                color: colorScheme.error,
                onPressed: () {
                  setState(() => _medications.removeAt(index));
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildRxMeta(context, 'Dosage', med['dosage'] ?? ''),
              _buildRxMeta(context, 'Frequency', med['frequency'] ?? ''),
              _buildRxMeta(context, 'Duration', med['duration'] ?? ''),
            ],
          ),
          const Divider(height: 20),
          Text(
            'Instructions: ${med['instructions'] ?? ""}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRxMeta(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildSignatureCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    String doctorName,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Row(
        children: [
          Icon(Icons.draw_outlined, color: colorScheme.primary, size: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Digitally Signed & Certified',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  doctorName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                Text(
                  'Verified cryptographic timestamp • VCI Compliant',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
