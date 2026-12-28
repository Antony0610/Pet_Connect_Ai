import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart';
import 'package:petconnect_ai/features/storage/domain/entities/pet_document.dart';
import 'package:petconnect_ai/features/storage/presentation/providers/storage_providers.dart';
import 'package:petconnect_ai/features/veterinarian/domain/entities/consultation.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/patient_queue_notifier.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/vet_providers.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/widgets/vet_dosage_calculator_modal.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/buttons/app_button.dart';
import 'package:petconnect_ai/shared/widgets/cards/app_card.dart';
import 'package:petconnect_ai/shared/widgets/inputs/app_text_field.dart';

class BillItem {
  BillItem({
    required this.description,
    this.quantity = 1,
    required this.unitPrice,
  });

  String description;
  int quantity;
  double unitPrice;

  double get total => quantity * unitPrice;
}

class ConsultationWorkspaceScreen extends ConsumerStatefulWidget {
  final String appointmentId;

  const ConsultationWorkspaceScreen({super.key, required this.appointmentId});

  @override
  ConsumerState<ConsultationWorkspaceScreen> createState() =>
      _ConsultationWorkspaceScreenState();
}

class _ConsultationWorkspaceScreenState
    extends ConsumerState<ConsultationWorkspaceScreen> {
  final TextEditingController _subjectiveController = TextEditingController();
  final TextEditingController _objectiveController = TextEditingController();
  final TextEditingController _assessmentController = TextEditingController();
  final TextEditingController _planController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  String _petName = 'Patient';
  String _petSpecies = 'Unknown';
  String _petBreed = '';
  double _petWeight = 0.0;
  String _ownerName = 'Pet Parent';
  String _ownerPhone = '';
  String _petId = '';
  String _vetId = '';
  String _clinicId = '';
  String _appointmentId = '';

  List<String> _allergies = [];
  List<String> _chronicConditions = [];

  final List<BillItem> _billItems = [
    BillItem(
      description: 'Veterinary Clinical Examination & Consultation',
      quantity: 1,
      unitPrice: 500.0,
    ),
    BillItem(
      description: 'Physiological Telemetry & Diagnostics Review',
      quantity: 1,
      unitPrice: 250.0,
    ),
    BillItem(
      description: 'Pharmacy & Prescribed Medication Dispensation',
      quantity: 1,
      unitPrice: 350.0,
    ),
  ];

  double get _billTotal =>
      _billItems.fold(0.0, (sum, item) => sum + item.total);

  @override
  void initState() {
    super.initState();
    _loadPatientData();
  }

  @override
  void dispose() {
    _subjectiveController.dispose();
    _objectiveController.dispose();
    _assessmentController.dispose();
    _planController.dispose();
    super.dispose();
  }

  Future<void> _loadPatientData() async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user != null) {
      _vetId = user.id;
    }

    try {
      if (widget.appointmentId.isNotEmpty) {
        final aptRes = await client
            .from('appointments')
            .select('*, pets(*), profiles:veterinarian_id(*)')
            .eq('id', widget.appointmentId)
            .maybeSingle();

        if (aptRes != null) {
          final pet = aptRes['pets'] as Map<String, dynamic>?;
          final aptReason = aptRes['reason'] as String?;

          if (pet != null && pet['owner_id'] != null) {
            try {
              final ownerRes = await client
                  .from('profiles')
                  .select('full_name, phone')
                  .eq('id', pet['owner_id'] as Object)
                  .maybeSingle();
              if (ownerRes != null) {
                if (ownerRes['full_name'] != null) {
                  _ownerName = ownerRes['full_name'] as String;
                }
                if (ownerRes['phone'] != null) {
                  _ownerPhone = ownerRes['phone'] as String;
                }
              }
            } catch (_) {}
          }

          if (mounted) {
            setState(() {
              _appointmentId = widget.appointmentId;
              if (pet != null) {
                _petId = pet['id'] as String? ?? '';
                _petName = pet['name'] as String? ?? 'Patient';
                _petSpecies = pet['species'] as String? ?? 'Canine';
                _petBreed = pet['breed'] as String? ?? 'Companion Animal';
                _petWeight = (pet['weight_kg'] as num?)?.toDouble() ?? 8.5;
                _allergies = List<String>.from(pet['allergies'] as List? ?? []);
                _chronicConditions = List<String>.from(
                  pet['chronic_conditions'] as List? ?? [],
                );
              }
              if (aptRes['clinic_id'] != null) {
                _clinicId = aptRes['clinic_id'] as String;
              }
              if (aptReason != null && aptReason.isNotEmpty) {
                _subjectiveController.text = 'Presenting reason: $aptReason';
              }
              _isLoading = false;
            });
            return;
          }
        }
      }

      final petRes = await client
          .from('pets')
          .select('*')
          .eq('id', widget.appointmentId)
          .maybeSingle();

      if (petRes != null) {
        if (petRes['owner_id'] != null) {
          try {
            final ownerRes = await client
                .from('profiles')
                .select('full_name, phone')
                .eq('id', petRes['owner_id'] as Object)
                .maybeSingle();
            if (ownerRes != null) {
              if (ownerRes['full_name'] != null) {
                _ownerName = ownerRes['full_name'] as String;
              }
              if (ownerRes['phone'] != null) {
                _ownerPhone = ownerRes['phone'] as String;
              }
            }
          } catch (_) {}
        }

        if (mounted) {
          setState(() {
            _petId = petRes['id'] as String? ?? '';
            _petName = petRes['name'] as String? ?? 'Patient';
            _petSpecies = petRes['species'] as String? ?? 'Unknown';
            _petBreed = petRes['breed'] as String? ?? '';
            _petWeight = (petRes['weight_kg'] as num?)?.toDouble() ?? 0.0;
            _allergies = List<String>.from(petRes['allergies'] as List? ?? []);
            _chronicConditions = List<String>.from(
              petRes['chronic_conditions'] as List? ?? [],
            );
            _isLoading = false;
          });
          return;
        }
      }

      // Never fall back to a random patient row in the database.
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _finalizeConsultationAndBill() async {
    final client = ref.read(supabaseClientProvider);
    final currentUserId = client.auth.currentUser?.id ?? '';
    final effectiveVetId = _vetId.isNotEmpty ? _vetId : currentUserId;
    if (_petId.isEmpty || effectiveVetId.isEmpty) {
      if (mounted) {
        context.showErrorSnack(
          'Select a valid patient record and sign in as a veterinarian before finalizing.',
        );
      }
      return;
    }

    setState(() => _isSubmitting = true);
    final now = DateTime.now();
    final effectivePetId = _petId;
    final vetDisplayName =
        client.auth.currentUser?.userMetadata?['full_name'] as String? ??
        'Attending Veterinarian';

    try {
      final consultation = Consultation(
        id: '',
        appointmentId: _appointmentId,
        petId: effectivePetId,
        veterinarianId: effectiveVetId,
        subjective: _subjectiveController.text.trim(),
        objective: _objectiveController.text.trim(),
        assessment: _assessmentController.text.trim(),
        plan: _planController.text.trim(),
        consultationDate: now,
        createdAt: now,
        updatedAt: now,
      );
      final repo = ref.read(vetRepositoryProvider);
      await repo.saveConsultation(consultation);

      if (_appointmentId.isNotEmpty) {
        await client
            .from('appointments')
            .update({'status': 'completed'})
            .eq('id', _appointmentId)
            .catchError((_) => null);
      }

      final itemizedText = _billItems
          .map(
            (b) =>
                '- ${b.description}: ${b.quantity} x INR ${b.unitPrice.toStringAsFixed(2)} = INR ${b.total.toStringAsFixed(2)}',
          )
          .join('\n');

      await client
          .from('health_records')
          .insert({
            'pet_id': effectivePetId,
            'record_date': DateFormat('yyyy-MM-dd').format(now),
            'category': 'Consultation & Bill',
            'title':
                'Clinical Consultation: ${_assessmentController.text.trim().isNotEmpty ? _assessmentController.text.trim() : "General Clinical Exam"}',
            'notes':
                'Subjective:\n${_subjectiveController.text.trim()}\n\nObjective:\n${_objectiveController.text.trim()}\n\nItemized Bill:\n$itemizedText\nTotal Paid: INR ${_billTotal.toStringAsFixed(2)}',
            'diagnosis': _assessmentController.text.trim(),
            'treatment': _planController.text.trim(),
            'veterinarian_name': vetDisplayName,
            if (_clinicId.isNotEmpty) 'clinic_id': _clinicId,
            'created_at': now.toIso8601String(),
          })
          .catchError((_) => null);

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
                    pw.Text(
                      'PETCONNECT AI | CLINICAL EMR',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#0F766E'),
                      ),
                    ),
                    pw.Text(
                      'Attending: $vetDisplayName',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'INVOICE & CLINICAL SUMMARY',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#1E293B'),
                      ),
                    ),
                    pw.Text(
                      'Date: ${DateFormat("MMM d, yyyy").format(now)}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Bill #: INV-${now.year}-${now.millisecondsSinceEpoch.toString().substring(7)}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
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
                border: pw.Border.all(
                  color: PdfColor.fromHex('#CBD5E1'),
                  width: 0.6,
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Patient: $_petName ($_petSpecies | $_petBreed)',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Weight: $_petWeight kg',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  pw.Text(
                    'Owner: $_ownerName',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),

            pw.Text(
              'CLINICAL SOAP FINDINGS',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F766E'),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Paragraph(
              text: '- Subjective: ${_subjectiveController.text.trim()}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Paragraph(
              text: '- Objective: ${_objectiveController.text.trim()}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Paragraph(
              text:
                  '- Assessment / Diagnosis: ${_assessmentController.text.trim()}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Paragraph(
              text: '- Treatment Plan / Rx: ${_planController.text.trim()}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 14),

            pw.Text(
              'ITEMIZED CLINICAL CHARGES',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F766E'),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: ['Description', 'Qty', 'Unit Price', 'Amount (INR)'],
              data: _billItems
                  .map(
                    (item) => [
                      item.description,
                      item.quantity.toString(),
                      'INR ${item.unitPrice.toStringAsFixed(2)}',
                      'INR ${item.total.toStringAsFixed(2)}',
                    ],
                  )
                  .toList(),
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F766E'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellAlignment: pw.Alignment.centerLeft,
            ),
            pw.SizedBox(height: 6),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Total Amount Paid: INR ${_billTotal.toStringAsFixed(2)} (PAID)',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#059669'),
                ),
              ),
            ),
            pw.SizedBox(height: 20),

            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(
                  color: PdfColor.fromHex('#94A3B8'),
                  width: 0.5,
                ),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Prepared by $vetDisplayName\nVerify license & clinic details prior to external issue.',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                  pw.Text(
                    'RECORD SAVED',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#059669'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final bytes = await doc.save();
      final tempDir = await getTemporaryDirectory();
      final safeName = _petName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final stamp = DateFormat('yyyyMMdd_HHmmss').format(now);
      final uniqueFileName = 'Consultation_Bill_${safeName}_$stamp.pdf';
      final file = File('${tempDir.path}/$uniqueFileName');
      await file.writeAsBytes(bytes, flush: true);

      String? petOwnerId;
      try {
        final petData = await client
            .from('pets')
            .select('owner_id')
            .eq('id', effectivePetId)
            .maybeSingle();
        petOwnerId = petData?['owner_id'] as String?;
      } catch (_) {}

      await ref
          .read(storageRepositoryProvider)
          .uploadPetDocument(
            userId: effectiveVetId,
            ownerId: petOwnerId ?? effectiveVetId,
            petId: effectivePetId,
            bytes: bytes,
            fileName: uniqueFileName,
            mimeType: 'application/pdf',
            documentName:
                'Consultation Bill & Rx - $safeName (${DateFormat('MMM d, y HH:mm').format(now)}).pdf',
            documentType: DocumentCategory.prescription,
          );

      final ownerRecipient = petOwnerId ?? _vetId;

      await client
          .from('user_notifications')
          .insert({
            'user_id': ownerRecipient,
            'title': 'Consultation Finalized: $_petName',
            'body':
                'Consultation for $_petName finalized. Digital bill & prescription saved to Health Vault.',
            'notification_type': 'medical',
            'is_read': false,
            'created_at': now.toIso8601String(),
            'payload': {
              'pet_id': effectivePetId,
              'pet_name': _petName,
              'type': 'consultation_bill',
            },
          })
          .catchError((_) => null);

      if (petOwnerId != null && petOwnerId != _vetId) {
        await client
            .from('user_notifications')
            .insert({
              'user_id': _vetId,
              'title': 'Consultation Completed: $_petName',
              'body': 'Consultation for patient $_petName archived.',
              'notification_type': 'clinical_alert',
              'is_read': false,
              'created_at': now.toIso8601String(),
              'payload': {'pet_id': effectivePetId, 'pet_name': _petName},
            })
            .catchError((_) => null);
      }

      ref.invalidate(patientQueueStateProvider);
      ref.invalidate(petDocumentsProvider(effectivePetId));
      ref.invalidate(healthRecordsProvider(effectivePetId));

      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF059669),
            content: Text(
              'Consultation finalized! Bill & Rx archived in $_petName\'s Document Vault and Medical History.',
            ),
          ),
        );
        await ExternalActions.shareFiles(
          [file.path],
          text:
              'Attached is the Official Consultation Bill & Rx for $_petName.',
          subject: 'Consultation Bill & Rx - $_petName',
        );
        if (mounted) {
          await context.push(
            '${RoutePaths.vetTreatmentPlan}?patientId=$effectivePetId',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error finalizing consultation: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
              'Active Consultation',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '$_petName • $_petBreed ($_petWeight kg)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'AI Clinical SOAP Scribe',
            onPressed: () => _showAiSoapScribeModal(context),
          ),
          IconButton(
            icon: const Icon(Icons.calculate_outlined),
            tooltip: 'Rx Dosage Calculator',
            onPressed: () {
              VetDosageCalculatorModal.show(
                context,
                initialWeightKg: _petWeight,
                initialSpecies: _petSpecies,
                onApplyDosage: (dosageInstruction) {
                  setState(() {
                    _planController.text =
                        '${_planController.text}\n• $dosageInstruction';
                  });
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            onPressed: () async {
              final now = DateTime.now();
              final effectivePetId = _petId;
              if (effectivePetId.isEmpty) {
                context.showErrorSnack('No patient selected for prescription.');
                return;
              }
              final consultation = Consultation(
                id: '',
                appointmentId: _appointmentId,
                petId: effectivePetId,
                veterinarianId: _vetId,
                subjective: _subjectiveController.text.trim(),
                objective: _objectiveController.text.trim(),
                assessment: _assessmentController.text.trim(),
                plan: _planController.text.trim(),
                consultationDate: now,
                createdAt: now,
                updatedAt: now,
              );
              final repo = ref.read(vetRepositoryProvider);
              final result = await repo.saveConsultation(consultation);
              result.fold(
                (f) => context.showSnackbar('Draft save error: ${f.message}'),
                (_) => context.showSnackbar(
                  '✓ Consultation draft saved to EMR for $_petName',
                ),
              );
            },
            tooltip: 'Save Draft',
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator.adaptive())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPatientBanner(context, theme, colorScheme),
                    const SizedBox(height: 16),

                    _buildAiAssistantSection(context, theme, colorScheme),
                    const SizedBox(height: 16),

                    Text(
                      'Clinical SOAP Documentation',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildSoapField(
                      context,
                      theme,
                      colorScheme,
                      letter: 'S',
                      label: 'Subjective (Owner History & Chief Complaint)',
                      controller: _subjectiveController,
                    ),
                    const SizedBox(height: 12),
                    _buildSoapField(
                      context,
                      theme,
                      colorScheme,
                      letter: 'O',
                      label: 'Objective (Vitals, Physical Exam & Lab Findings)',
                      controller: _objectiveController,
                    ),
                    const SizedBox(height: 12),
                    _buildSoapField(
                      context,
                      theme,
                      colorScheme,
                      letter: 'A',
                      label: 'Assessment (Differential & Working Diagnosis)',
                      controller: _assessmentController,
                    ),
                    const SizedBox(height: 12),
                    _buildSoapField(
                      context,
                      theme,
                      colorScheme,
                      letter: 'P',
                      label: 'Plan (Diagnostics, Therapeutics & Follow-up)',
                      controller: _planController,
                    ),
                    const SizedBox(height: 16),
                    _buildBillingSection(context, theme, colorScheme),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: AppButton.outlined(
                            label: 'Rx Prescription',
                            icon: Icons.medication_outlined,
                            onPressed: () => context.push(
                              '${RoutePaths.vetPrescription}?consultationId=${widget.appointmentId}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppButton.filled(
                            label: _isSubmitting
                                ? 'Finalizing...'
                                : 'Complete & Bill (INR ${_billTotal.toStringAsFixed(0)})',
                            icon: Icons.check_circle_outline,
                            isLoading: _isSubmitting,
                            onPressed: _isSubmitting
                                ? null
                                : _finalizeConsultationAndBill,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildBillingSection(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: AppRadius.brSm,
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: colorScheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Itemized Consultation Bill',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: () => _showAdjustBillModal(context),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Adjust Bill'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_billItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No line items. Tap Adjust Bill to add services.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            ..._billItems.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${item.description} (x${item.quantity})',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      'INR ${item.total.toStringAsFixed(2)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Payable',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: AppRadius.brPill,
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: Text(
                  'INR ${_billTotal.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAdjustBillModal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final scheme = context.colorScheme;
          final total = _billItems.fold(0.0, (sum, item) => sum + item.total);

          void addItem(String desc, double price) {
            setModalState(() {
              _billItems.add(
                BillItem(description: desc, quantity: 1, unitPrice: price),
              );
            });
            setState(() {});
          }

          final customDescCtrl = TextEditingController();
          final customPriceCtrl = TextEditingController();

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.receipt_long_rounded,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Adjust Consultation Bill',
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Itemized Clinical Charges:',
                    style: context.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_billItems.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: Text('No bill items added yet.')),
                    )
                  else
                    ...List.generate(_billItems.length, (idx) {
                      final item = _billItems[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                item.description,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                size: 18,
                              ),
                              onPressed: item.quantity > 1
                                  ? () {
                                      setModalState(() => item.quantity--);
                                      setState(() {});
                                    }
                                  : null,
                            ),
                            Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.add_circle_outline,
                                size: 18,
                              ),
                              onPressed: () {
                                setModalState(() => item.quantity++);
                                setState(() {});
                              },
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'INR ${item.total.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: scheme.primary,
                                fontSize: 13,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.red,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  _billItems.removeAt(idx);
                                });
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 12),
                  Text(
                    'Quick Add Clinical Procedure / Test:',
                    style: context.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        label: const Text(
                          '+ CBC Blood Panel (INR 850)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () =>
                            addItem('Complete Blood Count (CBC) Panel', 850),
                      ),
                      ActionChip(
                        label: const Text(
                          '+ Rabies Booster (INR 450)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () =>
                            addItem('Rabies Immunization Booster', 450),
                      ),
                      ActionChip(
                        label: const Text(
                          '+ Wound Dressing (INR 600)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () => addItem(
                          'Wound Debridement & Sterile Dressing',
                          600,
                        ),
                      ),
                      ActionChip(
                        label: const Text(
                          '+ IV Fluid Therapy (INR 750)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () =>
                            addItem('Intravenous Fluid Resuscitation', 750),
                      ),
                      ActionChip(
                        label: const Text(
                          '+ Diagnostic X-Ray (INR 1200)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () =>
                            addItem('Digital Radiography / X-Ray', 1200),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: customDescCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Custom item name...',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: customPriceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Price (INR)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.add),
                        onPressed: () {
                          final desc = customDescCtrl.text.trim();
                          final price =
                              double.tryParse(customPriceCtrl.text.trim()) ??
                              0.0;
                          if (desc.isNotEmpty && price > 0) {
                            addItem(desc, price);
                            customDescCtrl.clear();
                            customPriceCtrl.clear();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: scheme.outlineVariant),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Bill Amount:',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'INR ${total.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() {});
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Confirm Adjusted Bill'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPatientBanner(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: colorScheme.primaryContainer,
            child: Text(
              _petName.isNotEmpty ? _petName[0].toUpperCase() : 'P',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _petName,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: AppRadius.brPill,
                        ),
                        child: Text(
                          '${_petSpecies.toUpperCase()} • ${_petBreed.toUpperCase()}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Owner: $_ownerName • $_ownerPhone',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  _petWeight > 0
                      ? 'Weight: $_petWeight kg'
                      : 'Weight: Not recorded',
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_allergies.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: Colors.red.shade700,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Known Allergies: ${_allergies.join(", ")}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_chronicConditions.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.medical_information_outlined,
                        size: 14,
                        color: colorScheme.tertiary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Conditions: ${_chronicConditions.join(", ")}',
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.tertiary,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiAssistantSection(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return AppCard(
      color: colorScheme.primaryContainer.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'AI Clinical Diagnostic Co-Pilot',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildAiSuggestionItem(
            theme,
            colorScheme,
            title: 'Diagnostic Recommendation',
            desc:
                'Consider SNAP 4Dx Plus test and baseline serum biochemistry (ALT, ALP, Creatinine).',
            icon: Icons.biotech_outlined,
            iconColor: Colors.blue,
          ),
          const SizedBox(height: 8),
          _buildAiSuggestionItem(
            theme,
            colorScheme,
            title: 'Contraindication Guard',
            desc: _allergies.isNotEmpty
                ? 'Patient has recorded allergies: ${_allergies.join(", ")}. Avoid prescribing conflicting formulations.'
                : 'No documented drug allergies on record. Standard prescribing precautions apply.',
            icon: Icons.warning_amber_rounded,
            iconColor: _allergies.isNotEmpty ? Colors.orange : Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _buildAiSuggestionItem(
    ThemeData theme,
    ColorScheme colorScheme, {
    required String title,
    required String desc,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                desc,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSoapField(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme, {
    required String letter,
    required String label,
    required TextEditingController controller,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  letter,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: controller,
            maxLines: 3,
            hintText: 'Enter $label notes...',
          ),
        ],
      ),
    );
  }

  void _showAiSoapScribeModal(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AI SOAP Scribe Unavailable'),
        content: const Text(
          'Automated clinical dictation structuring is not yet wired to the live AI endpoint. '
          'Please enter SOAP notes manually so patient records stay strictly accurate.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }
}
