import 'package:petconnect_ai/core/usecase/usecase.dart';
import 'package:petconnect_ai/core/utils/typedefs.dart';
import 'package:petconnect_ai/features/auth/domain/repositories/auth_repository.dart';

/// Updates the currently authenticated (or recovery) user's password.
class UpdatePassword implements UseCase<void, String> {
  const UpdatePassword(this._repository);

  final AuthRepository _repository;

  @override
  ResultVoid call(String newPassword) =>
      _repository.updatePassword(newPassword: newPassword);
}
