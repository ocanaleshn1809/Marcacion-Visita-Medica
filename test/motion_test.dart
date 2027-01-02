import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mercurius/core/theme/app_motion.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/core/widgets/common.dart';

void main() {
  Future<void> openDialog(WidgetTester tester, {bool still = false}) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(title: Text('Ventana')),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pump();
  }

  double opacity(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.byType(AlertDialog),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  testWidgets('las ventanas entran en 200 ms y salen en 150 ms', (
    tester,
  ) async {
    await openDialog(tester);
    expect(opacity(tester), 0);
    await tester.pump(AppMotion.dialogIn);
    expect(opacity(tester), 1);

    // Tocar fuera la cierra, como antes.
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(opacity(tester), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Ventana'), findsNothing);
  });

  testWidgets('sin animaciones en el teléfono, todo aparece quieto', (
    tester,
  ) async {
    await openDialog(tester, still: true);
    expect(find.text('Ventana'), findsOneWidget);
    expect(
      ModalRoute.of(tester.element(find.text('Ventana')))!.animation!.value,
      1,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(child: VisitListSkeleton()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
