import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:unidrive_v1/components/button/primary_button.dart';

void main() {
  setUp(() {
    // Evita que o google_fonts tente baixar fontes durante os testes.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('PrimaryButton mostra o rótulo e responde ao clique',
      (WidgetTester tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrimaryButton(
            label: 'Entrar',
            onPressed: () => taps++,
          ),
        ),
      ),
    );

    expect(find.text('Entrar'), findsOneWidget);

    await tester.tap(find.byType(PrimaryButton));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('PrimaryButton desabilitado não dispara o clique',
      (WidgetTester tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrimaryButton(label: 'Entrar', onPressed: null),
        ),
      ),
    );

    await tester.tap(find.byType(PrimaryButton));
    await tester.pump();

    expect(taps, 0);
  });
}
