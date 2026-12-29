import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_colors.dart';
import 'package:petconnect_ai/shared/widgets/buttons/quick_action_button.dart';

double _relativeLuminance(Color color) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  List<QuickActionItemSpec> fourSpecs(VoidCallback onFirstTap) => [
    QuickActionItemSpec(
      title: 'Create Post',
      icon: Icons.add_photo_alternate_rounded,
      gradientColors: const [Color(0xFF0F4C3A), Color(0xFF0A372A)],
      onTap: onFirstTap,
    ),
    QuickActionItemSpec(
      title: 'Lost & Found\nAlerts',
      icon: Icons.campaign_rounded,
      gradientColors: const [Color(0xFFC2512D), Color(0xFF9A3E20)],
      badgeText: 'SOS',
      isDanger: true,
      onTap: () {},
    ),
    QuickActionItemSpec(
      title: 'Adopt Pet',
      icon: Icons.favorite_rounded,
      gradientColors: const [Color(0xFF6D3B5E), Color(0xFF512A45)],
      onTap: () {},
    ),
    QuickActionItemSpec(
      title: 'Events',
      icon: Icons.event_available_rounded,
      gradientColors: const [Color(0xFF3F4D7A), Color(0xFF2D3859)],
      onTap: () {},
    ),
  ];

  group('QuickActionButton responsive grid & unified tile', () {
    testWidgets(
      'uses 2x2 grid for 4 items on 360px phones with equal height & inset badge',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: QuickActionsGridContainer(
                  items: fourSpecs(() => tapped = true),
                  crossAxisCount: 4,
                  tabletCrossAxisCount: 4,
                  containerSize: 46,
                  iconSize: 22,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('SOS'), findsOneWidget);

        final buttons = find.byType(QuickActionButton);
        expect(buttons, findsNWidgets(4));

        // 2x2 layout: first two tiles share top row, last two sit below.
        final rect0 = tester.getRect(buttons.at(0));
        final rect1 = tester.getRect(buttons.at(1));
        final rect2 = tester.getRect(buttons.at(2));
        expect(rect0.top, equals(rect1.top));
        expect(rect2.top, greaterThan(rect0.bottom));
        expect(rect0.width, greaterThanOrEqualTo(96));

        // Equal height across all tiles despite 1-line vs 2-line captions.
        final heights = [
          for (var i = 0; i < 4; i++) tester.getSize(buttons.at(i)).height,
        ];
        expect(heights.toSet().length, 1);

        // Single-tile structure: badge sits inside the tile bounds.
        final sosBadgeRect = tester.getRect(find.text('SOS'));
        expect(sosBadgeRect.top, greaterThanOrEqualTo(rect1.top));
        expect(sosBadgeRect.right, lessThanOrEqualTo(rect1.right));

        await tester.tap(find.text('Create Post'));
        await tester.pump();
        expect(tapped, isTrue);
      },
    );

    testWidgets('uses 4-column single row for 4 items when width >= 680px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(760, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: QuickActionsGridContainer(
                items: fourSpecs(() {}),
                crossAxisCount: 4,
                tabletCrossAxisCount: 4,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final buttons = find.byType(QuickActionButton);
      final tops = [
        for (var i = 0; i < 4; i++) tester.getRect(buttons.at(i)).top,
      ];
      expect(tops.toSet().length, 1);
    });

    testWidgets(
      'keeps 6 items as 3x2 inside a 300px side rail without crushing',
      (tester) async {
        final specs = List.generate(
          6,
          (i) => QuickActionItemSpec(
            title: 'Action $i',
            icon: Icons.pets_rounded,
            gradientColors: const [Color(0xFF0F4C3A)],
            badgeText: i == 0 ? 'LIVE' : null,
            onTap: () {},
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: SizedBox(
                width: 300,
                child: QuickActionsGridContainer(
                  items: specs,
                  crossAxisCount: 3,
                  tabletCrossAxisCount: 6,
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final buttons = find.byType(QuickActionButton);
        expect(buttons, findsNWidgets(6));
        final row0Top = tester.getRect(buttons.at(0)).top;
        final row0EndTop = tester.getRect(buttons.at(2)).top;
        final row1Top = tester.getRect(buttons.at(3)).top;
        expect(row0Top, equals(row0EndTop));
        expect(row1Top, greaterThan(row0Top));
      },
    );
  });

  group('Phase 3 WCAG contrast verification', () {
    const baseAccents = <String, Color>{
      'Pine': Color(0xFF0F4C3A),
      'Slate': Color(0xFF1E4E79),
      'Teal': Color(0xFF165B6B),
      'Plum': Color(0xFF6D3B5E),
      'Indigo': Color(0xFF3F4D7A),
      'Brass': Color(0xFF9A6F22),
      'Terracotta': Color(0xFFC2512D),
      'Sage Iron': Color(0xFF4F5D54),
    };

    test('all 8 mineral QuickActionTone pairs clear WCAG AA in light & dark', () {
      for (final entry in baseAccents.entries) {
        final light = resolveQuickActionTone(entry.value, isDark: false);
        final dark = resolveQuickActionTone(entry.value, isDark: true);

        expect(
          _contrastRatio(light.icon, light.fill),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} light icon/fill contrast below 4.5:1',
        );
        expect(
          _contrastRatio(light.badgeForeground, light.badgeBackground),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} light badge contrast below 4.5:1',
        );
        expect(
          _contrastRatio(dark.icon, dark.fill),
          greaterThanOrEqualTo(6.0),
          reason: '${entry.key} dark icon/fill contrast below 6.0:1',
        );
        expect(
          _contrastRatio(dark.badgeForeground, dark.badgeBackground),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} dark badge contrast below 4.5:1',
        );
      }
    });

    test('all 4 PortalPalette dark accent containers clear WCAG AA+', () {
      for (final portal in AppPortal.values) {
        final palette = PortalPalettes.of(portal);
        final bg = palette.accentContainer(Brightness.dark);
        final fg = palette.onAccentContainer(Brightness.dark);
        expect(
          _contrastRatio(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$portal dark accent container contrast below 4.5:1',
        );
      }
    });

    test('Obsidian Pine dark semantic text & status tokens clear WCAG AA', () {
      const darkSurfaces = <String, Color>{
        'Low': AppColors.darkSurfaceContainerLow,
        'Container': AppColors.darkSurfaceContainer,
        'High': AppColors.darkSurfaceContainerHigh,
      };
      for (final entry in darkSurfaces.entries) {
        expect(
          _contrastRatio(AppColors.darkOnSurface, entry.value),
          greaterThanOrEqualTo(4.5),
          reason: 'darkOnSurface on ${entry.key} below 4.5:1',
        );
        expect(
          _contrastRatio(AppColors.darkPrimary, entry.value),
          greaterThanOrEqualTo(4.5),
          reason: 'darkPrimary on ${entry.key} below 4.5:1',
        );
        expect(
          _contrastRatio(AppColors.darkTertiary, entry.value),
          greaterThanOrEqualTo(4.5),
          reason: 'darkTertiary on ${entry.key} below 4.5:1',
        );
        expect(
          _contrastRatio(AppColors.darkError, entry.value),
          greaterThanOrEqualTo(4.5),
          reason: 'darkError on ${entry.key} below 4.5:1',
        );
      }
    });
  });
}
