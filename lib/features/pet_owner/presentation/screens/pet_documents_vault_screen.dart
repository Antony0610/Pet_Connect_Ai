import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_icon_sizes.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/document_viewer_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_app_bar.dart';
import 'package:petconnect_ai/features/storage/domain/entities/pet_document.dart';
import 'package:petconnect_ai/features/storage/domain/usecases/storage_usecases.dart';
import 'package:petconnect_ai/features/storage/presentation/providers/storage_providers.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

/// Real private **Pet Documents Vault** (`/owner/health/vault`).
///
/// Supports category filtering across canonical & legacy types, in-app PDF and
/// image viewing ([DocumentViewerScreen]), Android SAF downloads via
/// [FilePicker.saveFile], native [SharePlus] sharing, and safe DB + Storage +
/// cache deletion.
class PetDocumentsVaultScreen extends ConsumerStatefulWidget {
  const PetDocumentsVaultScreen({super.key});

  @override
  ConsumerState<PetDocumentsVaultScreen> createState() =>
      _PetDocumentsVaultScreenState();
}

class _PetDocumentsVaultScreenState
    extends ConsumerState<PetDocumentsVaultScreen> {
  static const double _maxContentWidth = 1000;
  String _selectedCategory = 'All';
  final _searchController = TextEditingController();
  final Set<String> _busyDocIds = {};

  final List<String> _categories = const [
    'All',
    'Vaccinations',
    'Lab Results',
    'Prescriptions',
    'Insurances',
    'Treatment Plans',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final selectedPet = ref.watch(selectedPetProvider);
    final activePetId = selectedPet?.id ?? '';
    final petName = selectedPet?.name ?? 'Pet';
    final docsAsync = activePetId.isNotEmpty
        ? ref.watch(petDocumentsProvider(activePetId))
        : null;

    return Scaffold(
      appBar: OwnerGlassAppBar(
        title: Text(
          selectedPet != null
              ? "$petName's Document Vault"
              : 'Pet Documents Vault',
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: AppTypography.bold,
          ),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (GoRouter.of(context).canPop()) {
              GoRouter.of(context).pop();
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file_outlined),
            tooltip: 'Upload Document',
            onPressed: activePetId.isEmpty
                ? () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Add or select a pet before uploading.'),
                      ),
                    );
                  }
                : () => _showUploadDocumentSheet(context, petName, activePetId),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (activePetId.isNotEmpty) {
            ref.invalidate(petDocumentsProvider(activePetId));
            await ref
                .read(petDocumentsProvider(activePetId).future)
                .catchError((_) => <PetDocument>[]);
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  context.viewPadding.top + 64 + AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppTextField(
                      controller: _searchController,
                      hintText: 'Search by title or category...',
                      prefixIcon: const Icon(Icons.search),
                      onChanged: (_) => setState(() {}),
                    ),
                    AppSpacing.vGapMd,
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _categories.map((cat) {
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            child: FilterChip(
                              label: Text(cat),
                              selected: isSelected,
                              selectedColor: scheme.primary,
                              checkmarkColor: scheme.onPrimary,
                              backgroundColor: scheme.surfaceContainerHigh,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                                fontWeight: AppTypography.semiBold,
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() => _selectedCategory = cat);
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    AppSpacing.vGapMd,
                    docsAsync?.when(
                          loading: () => const Column(
                            children: [
                              SkeletonLoader(height: 88),
                              SizedBox(height: AppSpacing.sm),
                              SkeletonLoader(height: 88),
                              SizedBox(height: AppSpacing.sm),
                              SkeletonLoader(height: 88),
                            ],
                          ),
                          error: (_, __) => ErrorView(
                            message: 'Unable to load vault documents.',
                            onRetry: () => ref.invalidate(
                              petDocumentsProvider(activePetId),
                            ),
                          ),
                          data: (docs) {
                            final query = _searchController.text
                                .toLowerCase()
                                .trim();
                            final filteredDocs = docs.where((doc) {
                              final matchesCat =
                                  DocumentCategory.matchesFilterChip(
                                    doc.documentType,
                                    _selectedCategory,
                                  );
                              final matchesQuery =
                                  query.isEmpty ||
                                  doc.documentName.toLowerCase().contains(
                                    query,
                                  ) ||
                                  doc.categoryLabel.toLowerCase().contains(
                                    query,
                                  );
                              return matchesCat && matchesQuery;
                            }).toList();

                            if (filteredDocs.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.folder_open_rounded,
                                        size: 44,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      AppSpacing.vGapSm,
                                      Text(
                                        'No documents found in this category.',
                                        style: context.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return Column(
                              children: filteredDocs
                                  .map(
                                    (doc) => _buildDocumentCard(context, doc),
                                  )
                                  .toList(),
                            );
                          },
                        ) ??
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Text(
                              'Select a pet to view its documents.',
                              style: context.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentCard(BuildContext context, PetDocument doc) {
    final scheme = context.colorScheme;
    final sizeKb = ((doc.fileSize ?? 0) / 1024).round();
    final formatLabel = doc.isImage ? 'IMAGE' : 'PDF';
    final timestamp = DateFormat(
      'MMM d, y • h:mm a',
    ).format(doc.createdAt.toLocal());
    final busy = _busyDocIds.contains(doc.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => _openInAppViewer(context, doc),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: doc.isLegacyLocalPath
                            ? scheme.tertiaryContainer
                            : scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        doc.isImage
                            ? Icons.image_outlined
                            : Icons.picture_as_pdf_outlined,
                        color: doc.isLegacyLocalPath
                            ? scheme.onTertiaryContainer
                            : scheme.onPrimaryContainer,
                        size: AppIconSizes.md,
                      ),
                    ),
                    AppSpacing.hGapMd,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.documentName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.titleSmall?.copyWith(
                              fontWeight: AppTypography.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$formatLabel • ${sizeKb > 0 ? '$sizeKb KB' : 'File'} • $timestamp',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer.withValues(
                                    alpha: 0.65,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  doc.categoryLabel,
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: AppTypography.semiBold,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              if (doc.isLegacyLocalPath)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Device-only legacy',
                                    style: TextStyle(
                                      color: scheme.onTertiaryContainer,
                                      fontWeight: AppTypography.semiBold,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else ...[
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: const Text('View'),
                        onPressed: () => _openInAppViewer(context, doc),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.file_download_outlined,
                          color: scheme.onSurfaceVariant,
                          size: 20,
                        ),
                        tooltip: 'Save to Device',
                        onPressed: () => _downloadDocument(context, doc),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.share_outlined,
                          color: scheme.onSurfaceVariant,
                          size: 19,
                        ),
                        tooltip: 'Share Document',
                        onPressed: () => _shareDocument(context, doc),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: scheme.error,
                          size: 20,
                        ),
                        tooltip: 'Delete Document',
                        onPressed: () => _confirmDeleteDocument(context, doc),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openInAppViewer(BuildContext context, PetDocument doc) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentViewerScreen(
          document: doc,
          onDelete: () => _confirmDeleteDocument(context, doc),
        ),
      ),
    );
  }

  Future<void> _downloadDocument(BuildContext context, PetDocument doc) async {
    if (_busyDocIds.contains(doc.id)) return;
    setState(() => _busyDocIds.add(doc.id));
    final scaffold = ScaffoldMessenger.of(context);

    try {
      final resolved = await resolveVaultDocument(ref: ref, doc: doc);
      if (resolved == null) {
        if (mounted) {
          scaffold.showSnackBar(
            SnackBar(
              content: Text(
                doc.isLegacyLocalPath
                    ? 'Legacy record only saved a temp device path and cannot be downloaded here.'
                    : 'Unable to retrieve document bytes from vault storage.',
              ),
            ),
          );
        }
        return;
      }

      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save ${doc.categoryLabel}',
        fileName: doc.downloadFileName,
        bytes: resolved.bytes,
      );

      if (savedPath != null && savedPath.isNotEmpty && mounted) {
        scaffold.showSnackBar(
          SnackBar(
            content: Text('Saved "${doc.downloadFileName}".'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'OPEN',
              onPressed: () async {
                final openRes = await OpenFilex.open(
                  savedPath,
                  type: doc.resolvedMimeType,
                );
                if (openRes.type != ResultType.done && mounted) {
                  scaffold.showSnackBar(
                    SnackBar(
                      content: Text(
                        openRes.message.isNotEmpty
                            ? 'Could not open file: ${openRes.message}'
                            : 'No compatible viewer app found.',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffold.showSnackBar(SnackBar(content: Text('Download failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busyDocIds.remove(doc.id));
    }
  }

  Future<void> _shareDocument(BuildContext context, PetDocument doc) async {
    if (_busyDocIds.contains(doc.id)) return;
    setState(() => _busyDocIds.add(doc.id));
    final scaffold = ScaffoldMessenger.of(context);

    try {
      final resolved = await resolveVaultDocument(ref: ref, doc: doc);
      if (resolved == null) {
        if (mounted) {
          scaffold.showSnackBar(
            const SnackBar(
              content: Text('Document file could not be loaded to share.'),
            ),
          );
        }
        return;
      }

      final ok = await ExternalActions.shareFiles(
        [resolved.file.path],
        mimeTypes: [doc.resolvedMimeType],
        text: 'PetConnect AI Vault: ${doc.documentName} (${doc.categoryLabel})',
        subject: doc.documentName,
      );
      if (!ok && mounted) {
        scaffold.showSnackBar(
          const SnackBar(content: Text('Could not open the share sheet.')),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffold.showSnackBar(SnackBar(content: Text('Share failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busyDocIds.remove(doc.id));
    }
  }

  Future<void> _confirmDeleteDocument(
    BuildContext context,
    PetDocument doc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Document'),
        content: Text(
          'Delete "${doc.documentName}" from the vault? This removes both the database record and stored file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    setState(() => _busyDocIds.add(doc.id));
    final scaffold = ScaffoldMessenger.of(context);

    try {
      final useCase = DeletePetDocument(ref.read(storageRepositoryProvider));
      final result = await useCase(
        documentId: doc.id,
        bucketId: doc.bucketId,
        filePath: doc.filePath,
      );
      final failureMsg = result.fold<String?>((f) => f.message, (_) => null);
      if (failureMsg != null) {
        if (mounted) {
          scaffold.showSnackBar(
            SnackBar(content: Text('Delete failed: $failureMsg')),
          );
        }
        return;
      }

      // Remove any local cached copy keyed by this document ID.
      try {
        final tempDir = await getTemporaryDirectory();
        final cached = File(
          '${tempDir.path}/vault_${doc.id}_${doc.downloadFileName}',
        );
        if (cached.existsSync()) await cached.delete();
      } catch (_) {}

      ref.invalidate(petDocumentsProvider(doc.petId));
      if (mounted) {
        scaffold.showSnackBar(
          SnackBar(content: Text('Deleted "${doc.documentName}".')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyDocIds.remove(doc.id));
    }
  }

  void _showUploadDocumentSheet(
    BuildContext context,
    String petName,
    String petId,
  ) {
    final titleController = TextEditingController();
    String docCode = DocumentCategory.vaccination;
    Uint8List? pickedBytes;
    String? pickedFileName;
    int? pickedFileSize;
    String? pickedMime;
    bool isUploading = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final maxBytes = docCode == DocumentCategory.vaccination
              ? 10 * 1024 * 1024
              : 20 * 1024 * 1024;
          final maxMb = maxBytes ~/ (1024 * 1024);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.md,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "Upload to $petName's Vault",
                          style: context.textTheme.titleLarge?.copyWith(
                            fontWeight: AppTypography.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  AppSpacing.vGapXs,
                  Text(
                    'Scan records or pick a PDF/image (max $maxMb MB). Stored in a private RLS-protected bucket.',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: context.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.vGapMd,
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Document Title',
                      hintText: 'e.g. Rabies Vaccine Certificate 2026',
                      prefixIcon: Icon(Icons.title_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  AppSpacing.vGapMd,
                  DropdownButtonFormField<String>(
                    initialValue: docCode,
                    decoration: const InputDecoration(
                      labelText: 'Document Category',
                      border: OutlineInputBorder(),
                    ),
                    items: DocumentCategory.allCodes
                        .map(
                          (code) => DropdownMenuItem(
                            value: code,
                            child: Text(DocumentCategory.labelFor(code)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => docCode = val);
                    },
                  ),
                  AppSpacing.vGapMd,
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Scan Camera'),
                          onPressed: () async {
                            try {
                              final picker = ImagePicker();
                              final photo = await picker.pickImage(
                                source: ImageSource.camera,
                                imageQuality: 85,
                              );
                              if (photo == null) return;
                              final bytes = await photo.readAsBytes();
                              setModalState(() {
                                pickedBytes = bytes;
                                pickedFileName = photo.name;
                                pickedFileSize = bytes.length;
                                pickedMime = 'image/jpeg';
                                if (titleController.text.trim().isEmpty) {
                                  titleController.text =
                                      '${DocumentCategory.labelFor(docCode)} - ${photo.name.split('.').first}';
                                }
                              });
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('Camera unavailable: $e'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ),
                      AppSpacing.hGapSm,
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.file_upload_outlined),
                          label: const Text('Browse PDF/Image'),
                          onPressed: () async {
                            try {
                              final result = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: [
                                  'pdf',
                                  'png',
                                  'jpg',
                                  'jpeg',
                                ],
                                withData: true,
                              );
                              if (result == null || result.files.isEmpty) {
                                return;
                              }
                              final f = result.files.first;
                              Uint8List? bytes = f.bytes;
                              if (bytes == null && f.path != null) {
                                bytes = await File(f.path!).readAsBytes();
                              }
                              if (bytes == null) return;
                              final normalizedMime =
                                  DocumentCategory.normalizeMime(null, f.name);
                              setModalState(() {
                                pickedBytes = bytes;
                                pickedFileName = f.name;
                                pickedFileSize = bytes!.length;
                                pickedMime = normalizedMime;
                                if (titleController.text.trim().isEmpty) {
                                  titleController.text = f.name.replaceAll(
                                    RegExp(r'\.[a-zA-Z0-9]+$'),
                                    '',
                                  );
                                }
                              });
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('File picker failed: $e'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (pickedBytes != null) ...[
                    AppSpacing.vGapMd,
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: context.colorScheme.primaryContainer.withValues(
                          alpha: 0.45,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: context.colorScheme.primary.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: context.colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pickedFileName ?? 'Selected Document',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${((pickedFileSize ?? 0) / 1024).round()} KB • Ready for private upload',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove selected file',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setModalState(() {
                              pickedBytes = null;
                              pickedFileName = null;
                              pickedFileSize = null;
                              pickedMime = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                  AppSpacing.vGapMd,
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: isUploading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: context.colorScheme.onPrimary,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        isUploading ? 'Uploading to Vault...' : 'Save to Vault',
                      ),
                      onPressed: isUploading
                          ? null
                          : () async {
                              if (pickedBytes == null) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please scan or pick a document first.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              if (pickedBytes!.length > maxBytes) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'File exceeds the $maxMb MB bucket limit.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              final title = titleController.text.trim();
                              final docName = title.isNotEmpty
                                  ? title
                                  : (pickedFileName ??
                                        '${DocumentCategory.labelFor(docCode)} ($petName)');

                              setModalState(() => isUploading = true);

                              try {
                                final user = ref
                                    .read(supabaseClientProvider)
                                    .auth
                                    .currentUser;
                                if (user == null) {
                                  throw StateError(
                                    'Please sign in to upload documents.',
                                  );
                                }
                                final normalizedMime =
                                    DocumentCategory.normalizeMime(
                                      pickedMime,
                                      pickedFileName,
                                    );
                                final safeName =
                                    '${DateTime.now().millisecondsSinceEpoch}_${DocumentCategory.safeFileNameWithExtension(pickedFileName ?? docName, normalizedMime)}';

                                final uploadResult = await ref
                                    .read(storageRepositoryProvider)
                                    .uploadPetDocument(
                                      userId: user.id,
                                      petId: petId,
                                      bytes: pickedBytes!,
                                      fileName: safeName,
                                      mimeType: normalizedMime,
                                      documentName: docName,
                                      documentType: docCode,
                                    );
                                final uploadError = uploadResult.fold<String?>(
                                  (failure) => failure.message,
                                  (_) => null,
                                );
                                if (uploadError != null) {
                                  throw Exception(uploadError);
                                }

                                ref.invalidate(petDocumentsProvider(petId));
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Saved "$docName" to $petName\'s vault.',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (ctx.mounted) {
                                  setModalState(() => isUploading = false);
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text('Upload failed: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(titleController.dispose);
  }
}
