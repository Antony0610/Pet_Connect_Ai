import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/error/failures.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/features/auth/domain/entities/auth_session.dart';
import 'package:petconnect_ai/features/auth/domain/repositories/auth_repository.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/session_service.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:petconnect_ai/router/route_paths.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockSessionService extends Mock implements SessionService {}

void main() {
  late _MockAuthRepository mockRepo;
  late _MockSessionService mockSessionService;

  setUp(() {
    mockRepo = _MockAuthRepository();
    mockSessionService = _MockSessionService();
    when(() => mockSessionService.signOutAndReset()).thenAnswer((_) async {});
  });

  Widget buildApp({bool startAtNewPassword = false}) {
    final router = GoRouter(
      initialLocation: startAtNewPassword
          ? RoutePaths.resetPassword
          : RoutePaths.forgotPassword,
      routes: [
        GoRoute(
          path: RoutePaths.login,
          builder: (_, __) => const Scaffold(body: Text('Login Screen')),
        ),
        GoRoute(
          path: RoutePaths.forgotPassword,
          builder: (_, __) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: RoutePaths.resetPassword,
          builder: (_, __) =>
              const ForgotPasswordScreen(startAtNewPassword: true),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockRepo),
        sessionServiceProvider.overrideWithValue(mockSessionService),
      ],
      child: MaterialApp.router(
        theme: PortalTheme.dark(AppPortal.petOwner),
        routerConfig: router,
      ),
    );
  }

  group('ForgotPasswordScreen 3-step recovery flow', () {
    testWidgets(
      'Back button returns cleanly to Login when stack cannot pop (context.go)',
      (tester) async {
        await tester.pumpWidget(buildApp());
        expect(find.text('Reset your password'), findsOneWidget);

        await tester.tap(find.byTooltip('Back to Sign In'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Login Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'completes email -> 6-digit OTP -> new password and signs out cleanly',
      (tester) async {
        when(
          () => mockRepo.resetPasswordForEmail(email: 'owner@example.com'),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => mockRepo.verifyRecoveryOtp(
            email: 'owner@example.com',
            token: '123456',
          ),
        ).thenAnswer(
          (_) async => const Right(
            AuthSession(
              userId: 'user-1',
              email: 'owner@example.com',
            ),
          ),
        );
        when(
          () => mockRepo.updatePassword(newPassword: 'StrongPassword1!'),
        ).thenAnswer((_) async => const Right(null));

        await tester.pumpWidget(buildApp());

        // Step 1: Enter email and send 6-digit code.
        await tester.enterText(
          find.byType(TextField).first,
          'owner@example.com',
        );
        await tester.tap(find.text('Send 6-Digit Reset Code'));
        await tester.pumpAndSettle();

        expect(find.text('Enter the 6-digit code'), findsOneWidget);

        // Step 2: Paste full 6-digit OTP into first box and verify.
        await tester.enterText(find.byType(TextField).first, '123456');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verify Code'));
        await tester.pumpAndSettle();

        expect(find.text('Create a new password'), findsOneWidget);

        // Step 3: Mismatch shows inline error, matching strong password submits.
        final passwordFields = find.byType(TextField);
        await tester.enterText(passwordFields.at(0), 'StrongPassword1!');
        await tester.enterText(passwordFields.at(1), 'Mismatch1!');
        await tester.pumpAndSettle();
        expect(find.text('Passwords do not match.'), findsOneWidget);

        await tester.enterText(passwordFields.at(1), 'StrongPassword1!');
        await tester.pumpAndSettle();
        expect(find.text('Strong'), findsOneWidget);

        await tester.tap(find.text('Save New Password'));
        await tester.pumpAndSettle();

        verify(() => mockSessionService.signOutAndReset()).called(1);
        expect(find.text('Login Screen'), findsOneWidget);
      },
    );

    testWidgets('shows friendly rate-limit error on email request', (
      tester,
    ) async {
      when(
        () => mockRepo.resetPasswordForEmail(email: 'owner@example.com'),
      ).thenAnswer(
        (_) async => const Left(
          ServerFailure('email rate limit exceeded'),
        ),
      );

      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.byType(TextField).first,
        'owner@example.com',
      );
      await tester.tap(find.text('Send 6-Digit Reset Code'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Too many requests right now. Please wait a minute before trying again.',
        ),
        findsOneWidget,
      );
    });
  });
}
