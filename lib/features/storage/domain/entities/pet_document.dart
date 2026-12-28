import 'package:equatable/equatable.dart';

/// Canonical vault document categories with normalizers for legacy human-readable
/// strings (`'Vaccination Certificate'`, `'Prescription'`, `'Treatment Plan'`).
abstract final class DocumentCategory {
  static const vaccination = 'VACCINATION_CERT';
  static const labResult = 'LAB_RESULT';
  static const prescription = 'PRESCRIPTION';
  static const insurance = 'INSURANCE_POLICY';
  static const treatmentPlan = 'TREATMENT_PLAN';
  static const medicalReport = 'MEDICAL_REPORT';

  static const allCodes = <String>[
    vaccination,
    labResult,
    prescription,
    insurance,
    treatmentPlan,
    medicalReport,
  ];

  static String normalize(String? raw) {
    final s = (raw ?? '').trim().toUpperCase().replaceAll(RegExp(r'[\s-]+'), '_');
    if (s.contains('VACCIN')) return vaccination;
    if (s.contains('LAB')) return labResult;
    if (s.contains('PRESCRIPT') || s == 'RX') return prescription;
    if (s.contains('INSUR')) return insurance;
    if (s.contains('TREATMENT')) return treatmentPlan;
    if (s.contains('MEDICAL') || s.contains('REPORT')) return medicalReport;
    return medicalReport;
  }

  static String labelFor(String? raw) => switch (normalize(raw)) {
    vaccination => 'Vaccination Certificate',
    labResult => 'Lab Result',
    prescription => 'Prescription',
    insurance => 'Insurance Policy',
    treatmentPlan => 'Treatment Plan',
    _ => 'Medical Report',
  };

  static String bucketFor(String? raw) =>
      normalize(raw) == vaccination
          ? 'vaccination-certificates'
          : 'health-documents';

  static String filterChipFor(String? raw) => switch (normalize(raw)) {
    vaccination => 'Vaccinations',
    labResult => 'Lab Results',
    prescription => 'Prescriptions',
    insurance => 'Insurances',
    treatmentPlan => 'Treatment Plans',
    _ => 'Medical Reports',
  };

  static bool matchesFilterChip(String? docType, String selectedChip) {
    if (selectedChip == 'All') return true;
    return filterChipFor(docType) == selectedChip;
  }

  static String normalizeMime(String? rawMime, String? fileName) {
    final m = (rawMime ?? '').toLowerCase().trim();
    if (m == 'image/jpg') return 'image/jpeg';
    if (m == 'application/pdf' ||
        m == 'image/jpeg' ||
        m == 'image/png' ||
        m == 'image/webp') {
      return m;
    }
    final ext = (fileName ?? '').split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => 'application/pdf',
    };
  }

  static String safeFileNameWithExtension(String documentName, String? mime) {
    var clean = documentName
        .trim()
        .replaceAll(RegExp(r'[^\w\.-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    if (clean.isEmpty) clean = 'document';
    final resolvedMime = normalizeMime(mime, clean);
    final ext = switch (resolvedMime) {
      'application/pdf' => '.pdf',
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/jpeg' => '.jpg',
      _ => '',
    };
    final lower = clean.toLowerCase();
    final hasKnownExt =
        lower.endsWith('.pdf') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
    return hasKnownExt ? clean : '$clean$ext';
  }
}

/// Represents a private health or vaccination document in the private vault.
class PetDocument extends Equatable {
  const PetDocument({
    required this.id,
    required this.petId,
    required this.uploadedBy,
    required this.documentName,
    this.documentType = DocumentCategory.medicalReport,
    required this.filePath,
    this.signedUrl,
    this.fileSize,
    this.mimeType,
    required this.createdAt,
  });

  final String id;
  final String petId;
  final String uploadedBy;
  final String documentName;
  final String documentType;
  final String filePath;
  final String? signedUrl;
  final int? fileSize;
  final String? mimeType;
  final DateTime createdAt;

  String get normalizedCategory => DocumentCategory.normalize(documentType);
  String get categoryLabel => DocumentCategory.labelFor(documentType);
  String get bucketId => DocumentCategory.bucketFor(documentType);
  String get resolvedMimeType => DocumentCategory.normalizeMime(mimeType, documentName);
  String get downloadFileName =>
      DocumentCategory.safeFileNameWithExtension(documentName, resolvedMimeType);
  bool get isImage => resolvedMimeType.startsWith('image/');
  bool get isPdf => resolvedMimeType == 'application/pdf';
  bool get isLegacyLocalPath =>
      filePath.startsWith('/data/') ||
      filePath.startsWith('/storage/') ||
      filePath.startsWith('file:') ||
      RegExp(r'^[A-Za-z]:\\').hasMatch(filePath);

  @override
  List<Object?> get props => [
    id,
    petId,
    uploadedBy,
    documentName,
    documentType,
    filePath,
    signedUrl,
    fileSize,
    mimeType,
    createdAt,
  ];
}
