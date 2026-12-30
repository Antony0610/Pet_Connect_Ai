import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/utils/qr_generator_helper.dart';

void main() {
  group('QrCodeHelper & PetQrCodeView Tests', () {
    test('buildEmergencyUrl generates clean ID-only path without PII', () {
      final url = QrCodeHelper.buildEmergencyUrl(
        'pet-123-abc',
        baseUrl: 'https://petconnectai.vercel.app/',
      );
      expect(url, 'https://petconnectai.vercel.app/emergency/pet-123-abc');
      expect(url.contains('phone='), isFalse);
      expect(url.contains('verify.html'), isFalse);
    });

    test('buildVaccineVerificationUrl generates canonical verify path', () {
      final url = QrCodeHelper.buildVaccineVerificationUrl(
        'vax-uuid-001',
        baseUrl: 'https://petconnectai.vercel.app',
      );
      expect(url, 'https://petconnectai.vercel.app/verify/vaccine/vax-uuid-001');
    });

    test('buildAdoptionUrl generates ID-only adoption path without phone/story', () {
      final url = QrCodeHelper.buildAdoptionUrl(
        'listing-999',
        baseUrl: 'https://petconnectai.vercel.app',
      );
      expect(url, 'https://petconnectai.vercel.app/adopt/listing-999');
      expect(url.contains('?'), isFalse);
    });

    test('formatPetEmergencyPayload includes supplied emergency details', () {
      final payload = QrCodeHelper.formatPetEmergencyPayload(
        petName: 'Harly',
        species: 'Dog',
        breed: 'German Shepherd',
        microchipId: 'MC-42',
        medicalAlert: 'Chicken allergy',
        profileUrl: 'https://petconnectai.vercel.app/emergency/pet-123',
      );
      expect(payload, contains('Harly'));
      expect(payload, contains('Microchip: MC-42'));
      expect(payload, contains('Medical Alert: Chicken allergy'));
      expect(
        payload,
        contains('https://petconnectai.vercel.app/emergency/pet-123'),
      );
    });

    testWidgets('PetQrCodeView renders ISO QR widget cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: PetQrCodeView(
                data: 'https://petconnectai.vercel.app/emergency/pet-123',
                size: 160,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(PetQrCodeView), findsOneWidget);
    });
  });
}
