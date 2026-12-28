import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_appointment.dart';

/// Data model (DTO) mapping Supabase `appointments` rows to [PetAppointment].
class PetAppointmentModel extends PetAppointment {
  const PetAppointmentModel({
    required super.id,
    required super.petId,
    required super.appointmentDate,
    required super.status,
    super.veterinarianId,
    super.clinicId,
    super.priority,
    super.reason,
    super.notes,
    super.vetName,
    super.clinicName,
  });

  factory PetAppointmentModel.fromJson(Map<String, dynamic> json) {
    final profileMap = json['profiles'] is Map<String, dynamic>
        ? json['profiles'] as Map<String, dynamic>
        : null;
    final clinicMap = json['vet_clinics'] is Map<String, dynamic>
        ? json['vet_clinics'] as Map<String, dynamic>
        : null;

    final rawDate = json['appointment_date'] as String?;
    final parsedDate =
        rawDate != null ? DateTime.tryParse(rawDate)?.toLocal() : null;

    return PetAppointmentModel(
      id: json['id'] as String? ?? '',
      petId: json['pet_id'] as String? ?? '',
      appointmentDate: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0),
      status: json['status'] as String? ?? 'waiting',
      veterinarianId: json['veterinarian_id'] as String?,
      clinicId: json['clinic_id'] as String?,
      priority: json['priority'] as String? ?? 'routine',
      reason: json['reason'] as String?,
      notes: json['notes'] as String?,
      vetName: (profileMap?['full_name'] as String?)?.trim(),
      clinicName: (clinicMap?['name'] as String?)?.trim(),
    );
  }
}
