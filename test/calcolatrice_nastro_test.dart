import 'package:calcolo_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  TextEditingController casella(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!;

  Future<void> premi(WidgetTester tester, String tasti) async {
    for (final tasto in tasti.split(' ')) {
      await tester.tap(find.text(tasto).last);
      await tester.pumpAndSettle();
    }
  }

  Future<void> apri(WidgetTester tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mostra nastro'));
    await tester.pumpAndSettle();
  }

  testWidgets('dal nastro torna l espressione e si può continuare', (
    tester,
  ) async {
    await apri(tester);
    await premi(tester, '9 − 4 =');
    expect(casella(tester).text, '5,00');

    await tester.tap(find.text('9−4  =  5,00'));
    await tester.pumpAndSettle();
    expect(casella(tester).text, '9−4');

    // La cifra nuova si aggiunge, non cancella tutto.
    await premi(tester, '2 =');
    expect(find.text('9−42  =  -33,00'), findsOneWidget);
  });

  testWidgets('i tasti scrivono e cancellano dove sta il cursore', (
    tester,
  ) async {
    await apri(tester);
    await premi(tester, '9 − 4 =');
    await tester.tap(find.text('9−4  =  5,00'));
    await tester.pumpAndSettle();

    casella(tester).selection = const TextSelection.collapsed(offset: 1);
    await premi(tester, '1');
    expect(casella(tester).text, '91−4');
    await premi(tester, 'Annulla Annulla 8');
    expect(casella(tester).text, '8−4');
  });

  testWidgets('scrivendo a mano il segno meno non sparisce', (tester) async {
    await apri(tester);
    await tester.enterText(find.byType(TextField), '10−3');
    await tester.pumpAndSettle();
    expect(casella(tester).text, '10−3');
  });

  testWidgets('anche le righe IVA tornano come espressione', (tester) async {
    await apri(tester);
    await tester.enterText(find.byType(TextField), '40+60');
    await premi(tester, 'IVA');
    await tester.tap(find.textContaining('+IVA 22%'));
    await tester.pumpAndSettle();
    expect(casella(tester).text, '(40+60)+22%');
    await premi(tester, '=');
    expect(casella(tester).text, '122,00');
  });

  testWidgets('lo scorporo IVA torna come divisione', (tester) async {
    SharedPreferences.setMockInitialValues({'ivaAggiungi': false});
    await apri(tester);
    await tester.enterText(find.byType(TextField), '122');
    await premi(tester, 'IVA');
    await tester.tap(find.textContaining('scorporo IVA'));
    await tester.pumpAndSettle();
    expect(casella(tester).text, '122÷1,22');
    await premi(tester, '=');
    expect(casella(tester).text, '100,00');
  });

  testWidgets('i comandi in alto stanno su una riga anche su schermi stretti', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final riga = tester.getCenter(find.byTooltip('Mostra nastro')).dy;
    for (final testo in ['RAI', 'RILIEVO', 'Decimali:']) {
      expect(tester.getCenter(find.text(testo)).dy, closeTo(riga, 4));
    }

    await tester.tap(find.byTooltip('Mostra nastro'));
    await tester.pumpAndSettle();
    expect(find.text('Nastro'), findsOneWidget);
    await tester.tap(find.byTooltip('Nascondi nastro'));
    await tester.pumpAndSettle();
    expect(find.text('Nastro'), findsNothing);
  });
}
