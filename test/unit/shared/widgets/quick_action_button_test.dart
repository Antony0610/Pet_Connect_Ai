import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/shared/widgets/buttons/quick_action_button.dart';

void main() {
  group('QuickActionButton unified single tile', () {
    testWidgets(
      'renders one unified bordered tile with inset badge and equal row height',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var tapped = false;
        final items = [
          QuickActionItemSpec(
            title: 'Create Post',
            icon: Icons.add_photo_alternate_rounded,
            gradientColors: const [Color(0xFF0F4C3A), Color(0xFF0A372A)],
            onTap: () => tapped = true,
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

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: QuickActionsGridContainer(
                  items: items,
                  crossAxisCount: 4,
                  tabletCrossAxisCount: 4,
                  containerSize: 46,
                  iconSize: 22,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('SOS'), findsOneWidget);

        // All 4 tiles share equal height despite 1-line vs 2-line captions.
        final buttons = find.byType(QuickActionButton);
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (var i = 0; i < 4; i++) tester.getSize(buttons.at(i)).height,
        ];
        expect(heights.toSet().length, 1);

        // Single-tile structure: badge sits inside the tile bounds.
        final sosTileRect = tester.getRect(buttons.at(1));
        final sosBadgeRect = tester.getRect(find.text('SOS'));
        expect(sosBadgeRect.top, greaterThanOrEqualTo(sosTileRect.top));
        expect(sosBadgeRect.right, lessThanOrEqualTo(sosTileRect.right));

        await tester.tap(find.text('Create Post'));
        await tester.pump();
        expect(tapped, isTrue);
      },
    );

    testWidgets(
      'renders cleanly in Vet/Rescue 3-col 1.25 aspect ratio at 360px dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final specs = [
          QuickActionItemSpec(
            title: 'Triage\nQueue',
            icon: Icons.groups_rounded,
            gradientColors: const [Color(0xFF9A6F22), Color(0xFF7A5618)],
            badgeText: 'LIVE',
            onTap: () {},
          ),
          QuickActionItemSpec(
            title: 'Digital\nPrescription',
            icon: Icons.medication_rounded,
            gradientColors: const [Color(0xFF3F4D7A), Color(0xFF2D3859)],
            onTap: () {},
          ),
          QuickActionItemSpec(
            title: 'Practice\nAnalytics',
            icon: Icons.analytics_rounded,
            gradientColors: const [Color(0xFFC2512D), Color(0xFF9A3E20)],
            onTap: () {},
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: specs.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.25,
                  ),
                  itemBuilder: (_, i) => QuickActionButton.fromSpec(
                    specs[i],
                    containerSize: 38,
                    iconSize: 20,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('LIVE'), findsOneWidget);
      },
    );
  });
}
