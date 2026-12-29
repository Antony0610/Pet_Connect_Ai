import 'package:petconnect_ai/core/usecase/usecase.dart';
import 'package:petconnect_ai/core/utils/typedefs.dart';
import 'package:petconnect_ai/features/auth/domain/entities/auth_session.dart';
import 'package:petconnect_ai/features/auth/domain/repositories/auth_repository.dart';

class VerifyRecoveryOtpParams {
  const VerifyRecoveryOtpParams({required this.email, required this.token});

  final String email;
  final String token;
}

/// Verifies a 6-digit password-recovery OTP code and establishes a temporary
/// recovery [AuthSession] so the user can choose a new password in-app.
class VerifyRecoveryOtp
    implements UseCase<AuthSession, VerifyRecoveryOtpParams> {
  const VerifyRecoveryOtp(this._repository);

  final AuthRepository _repository;

  @override
  ResultFuture<AuthSession> call(VerifyRecoveryOtpParams params) =>
      _repository.verifyRecoveryOtp(email: params.email, token: params.token);
}
