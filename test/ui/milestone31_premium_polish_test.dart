import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/group_one_artwork.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_premium_components.dart';
import 'package:smart_app_lock/ui/widgets/app_icon.dart';

void main() {
  testWidgets('selection uses supplied package icon and a neutral fallback',
      (tester) async {
    // An anonymous pixel is used only as injected test data, not an app logo.
    final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/a2kAAAAASUVORK5CYII=');
    const withIcon = 'com.whatsapp';
    const withoutIcon = 'com.x8bit.bitwarden';
    final container = AppContainer.inMemory(
      apps: const <AppEntry>[
        AppEntry(packageName: withIcon, label: 'WhatsApp'),
        AppEntry(packageName: withoutIcon, label: 'Bitwarden'),
      ],
      appIcons: <String, Uint8List>{withIcon: bytes},
    );
    await tester.pumpWidget(AppScope(
      container: container,
      child:
          MaterialApp(home: Scaffold(body: OnboardingAppsStep(onDone: () {}))),
    ));
    await tester.pumpAndSettle();
    final firstRow = find.byKey(const Key('onboarding_app_com.whatsapp'));
    final secondRow =
        find.byKey(const Key('onboarding_app_com.x8bit.bitwarden'));
    final image = tester.widget<Image>(
        find.descendant(of: firstRow, matching: find.byType(Image)));
    expect((image.image as MemoryImage).bytes, orderedEquals(bytes));
    expect(find.descendant(of: secondRow, matching: find.byType(Image)),
        findsNothing);
    expect(
        find.descendant(
            of: secondRow, matching: find.byIcon(Icons.grid_view_rounded)),
        findsOneWidget);
    expect(
        tester
            .widget<AppIcon>(
                find.descendant(of: firstRow, matching: find.byType(AppIcon)))
            .packageName,
        withIcon);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('artwork represents all four distinct outcomes without semantics',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: SingleChildScrollView(
              child: Column(children: <Widget>[
        ProtectionResultArtwork(state: ProtectionArtworkState.checking),
        ProtectionResultArtwork(state: ProtectionArtworkState.incomplete),
        ProtectionResultArtwork(state: ProtectionArtworkState.unknown),
        ProtectionResultArtwork(state: ProtectionArtworkState.active),
      ]))),
    ));
    expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
    expect(find.byIcon(Icons.question_mark_rounded), findsOneWidget);
    final results = tester
        .widgetList<PinResultArtwork>(find.byType(PinResultArtwork))
        .toList();
    expect(results.length, 2);
    expect(results.map((a) => a.success), orderedEquals(<bool>[false, true]));
    expect(
        find.ancestor(
            of: find.byType(PinResultArtwork),
            matching: find.byType(ExcludeSemantics)),
        findsWidgets);
    for (final icon in <IconData>[
      Icons.more_horiz_rounded,
      Icons.question_mark_rounded,
    ]) {
      expect(
        find.ancestor(
            of: find.byIcon(icon), matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
    }
    expect(tester.takeException(), isNull);
  });
}
