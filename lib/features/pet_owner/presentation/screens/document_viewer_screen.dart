import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/storage/domain/entities/pet_document.dart';
import 'package:printing/printing.dart';

/// Resolves a [PetDocument] to cached bytes + local file keyed by `doc.id` so
/// duplicate titles never collide and files always carry a proper MIME extension.
Future<({File file, Uint8List bytes})?> resolveVaultDocument({
  required WidgetRef ref,
  required PetDocument doc,
}) async {
  // 1. Existing local file (only works on creating device for legacy rows).
  if (doc.filePath.isNotEmpty) {
    final local = File(doc.filePath);
    if (local.existsSync() && local.lengthSync() > 0) {
      return (file: local, bytes: await local.readAsBytes());
    }
  }

  // Legacy local path that isn't present on this device cannot be fetched from Storage.
  if (doc.isLegacyLocalPath) return null;

  final tempDir = await getTemporaryDirectory();
  final cached = File('${tempDir.path}/vault_${doc.id}_${doc.downloadFileName}');

  // 2. Cache hit.
  if (cached.existsSync() && cached.lengthSync() > 0) {
    return (file: cached, bytes: await cached.readAsBytes());
  }

  // 3. Signed URL download.
  if (doc.signedUrl != null && doc.signedUrl!.isNotEmpty) {
    try {
      final dio = Dio();
      await dio.download(doc.signedUrl!, cached.path);
      if (cached.existsSync() && cached.lengthSync() > 0) {
        return (file: cached, bytes: await cached.readAsBytes());
      }
    } catch (_) {}
  }

  // 4. Direct authenticated download from the correct private bucket.
  try {
    final client = ref.read(supabaseClientProvider);
    final bytes = await client.storage.from(doc.bucketId).download(doc.filePath);
    if (bytes.isNotEmpty) {
      await cached.writeAsBytes(bytes, flush: true);
      return (file: cached, bytes: bytes);
    }
  } catch (_) {}

  return null;
}

/// Full-screen in-app document viewer supporting real multi-page PDF preview
/// (via `printing`'s [PdfPreview]) and pinch-zoomable images, plus SAF Save,
/// native Share, and Open Externally.
class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({
    required this.document,
    this.onDelete,
    super.key,
  });

  final PetDocument document;
  final VoidCallback? onDelete;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  bool _loading = true;
  bool _busy = false;
  File? _resolvedFile;
  Uint8List? _bytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resolved = await resolveVaultDocument(ref: ref, doc: widget.document);
    if (!mounted) return;
    if (resolved == null) {
      setState(() {
        _loading = false;
        _error = widget.document.isLegacyLocalPath
            ? 'This older record only saved a temporary device path instead of uploading to the vault. You can delete this stale entry or ask your clinic to re-issue it.'
            : 'Unable to retrieve this document from storage. Check your connection and retry.';
      });
      return;
    }
    setState(() {
      _loading = false;
      _resolvedFile = resolved.file;
      _bytes = resolved.bytes;
    });
  }

  Future<void> _saveToDevice() async {
    if (_busy || _bytes == null) return;
    setState(() => _busy = true);
    try {
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save ${widget.document.categoryLabel}',
        fileName: widget.document.downloadFileName,
        bytes: _bytes!,
      );
      if (!mounted) return;
      if (savedPath != null && savedPath.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "${widget.document.downloadFileName}".'),
            action: SnackBarAction(
              label: 'OPEN',
              onPressed: () => OpenFilex.open(
                savedPath,
                type: widget.document.resolvedMimeType,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareFile() async {
    if (_busy || _resolvedFile == null) return;
    setState(() => _busy = true);
    try {
      final ok = await ExternalActions.shareFiles(
        [_resolvedFile!.path],
        mimeTypes: [widget.document.resolvedMimeType],
        text:
            'PetConnect AI Vault: ${widget.document.documentName} (${widget.document.categoryLabel})',
        subject: widget.document.documentName,
      );
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open the share sheet.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openExternally() async {
    if (_resolvedFile == null) return;
    final res = await OpenFilex.open(
      _resolvedFile!.path,
      type: widget.document.resolvedMimeType,
    );
    if (res.type != ResultType.done && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message.isNotEmpty
                ? 'Could not open externally: ${res.message}'
                : 'No compatible viewer app found on this device.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final doc = widget.document;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              doc.documentName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: AppTypography.bold,
              ),
            ),
            Text(
              doc.categoryLabel,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
          ],
        ),
        actions: [
          if (_bytes != null) ...[
            IconButton(
              icon: const Icon(Icons.file_download_outlined),
              tooltip: 'Save to Device',
              onPressed: _busy ? null : _saveToDevice,
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share',
              onPressed: _busy ? null : _shareFile,
            ),
            IconButton(
              icon: const Icon(Icons.open_in_new_rounded),
              tooltip: 'Open Externally',
              onPressed: _openExternally,
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      doc.isLegacyLocalPath
                          ? Icons.cloud_off_outlined
                          : Icons.error_outline_rounded,
                      size: 48,
                      color: doc.isLegacyLocalPath
                          ? scheme.tertiary
                          : scheme.error,
                    ),
                    AppSpacing.vGapMd,
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.vGapLg,
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: [
                        if (!doc.isLegacyLocalPath)
                          FilledButton.icon(
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry'),
                            onPressed: _load,
                          ),
                        if (widget.onDelete != null)
                          OutlinedButton.icon(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: scheme.error,
                            ),
                            label: Text(
                              'Delete Entry',
                              style: TextStyle(color: scheme.error),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onDelete!();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : doc.isImage
          ? InteractiveViewer(
              minScale: 0.75,
              maxScale: 5.0,
              child: Center(
                child: Image.memory(
                  _bytes!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Text(
                    'Unable to decode image preview.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            )
          : PdfPreview(
              build: (_) async => _bytes!,
              pdfFileName: doc.downloadFileName,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              allowPrinting: true,
              allowSharing: true,
              loadingWidget: const Center(child: CircularProgressIndicator()),
              onError: (_, __) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Could not render PDF inline.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    AppSpacing.vGapMd,
                    FilledButton.icon(
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Open Externally'),
                      onPressed: _openExternally,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
