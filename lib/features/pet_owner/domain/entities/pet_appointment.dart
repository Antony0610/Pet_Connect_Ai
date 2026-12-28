import 'package:equatable/equatable.dart';

/// Domain entity representing a scheduled veterinary appointment for a pet.
class PetAppointment extends Equatable {
  const PetAppointment({
    required this.id,
    required this.petId,
    required this.appointmentDate,
    required this.status,
    this.veterinarianId,
    this.clinicId,
    this.priority = 'routine',
    this.reason,
    this.notes,
    this.vetName,
    this.clinicName,
  });

  final String id;
  final String petId;
  final DateTime appointmentDate;
  final String status;
  final String? veterinarianId;
  final String? clinicId;
  final String priority;
  final String? reason;
  final String? notes;
  final String? vetName;
  final String? clinicName;

  bool get isCancelled => status.toLowerCase() == 'cancelled';
  bool get isCompleted => status.toLowerCase() == 'completed';

  bool isUpcoming(DateTime now) =>
      !isCancelled && !isCompleted && !appointmentDate.isBefore(now);

  @override
  List<Object?> get props => [
        id,
        petId,
        appointmentDate,
        status,
        veterinarianId,
        clinicId,
        priority,
        reason,
        notes,
        vetName,
        clinicName,
      ];
}
