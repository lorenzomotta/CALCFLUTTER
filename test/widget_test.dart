import 'dart:convert';

import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Legge la lavagna aperta adesso, dentro l'elenco salvato.
Map<String, dynamic> lavagnaSalvata(SharedPreferences prefs) {
  final archivio =
      jsonDecode(prefs.getString('lavagne_rilievo')!) as Map<String, dynamic>;
  final attiva = archivio['attiva'];
  for (final voce in archivio['lavagne'] as List) {
    final scheda = voce as Map<String, dynamic>;
    if (scheda['id'] == attiva) {
      return scheda['dati'] as Map<String, dynamic>;
    }
  }
  throw StateError('Lavagna attiva mancante');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('mostra i tasti principali della calcolatrice', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    expect(find.text('Azzera'), findsOneWidget);
    expect(find.text('Annulla'), findsOneWidget);
    expect(find.text('IVA'), findsOneWidget);
    expect(find.text('Lavagna'), findsOneWidget);
    expect(find.text('0,00'), findsOneWidget);
  });

  testWidgets('calcola l\'espressione scritta nella casella', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '(3,2*5,2) + 10');
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();

    expect(find.text('26,64'), findsWidgets);
  });

  testWidgets('il pulsante RAI apre la schermata di calcolo', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    expect(find.text('Esempio: (3,2*5,2) + 10 e premi invio'), findsNothing);
    await tester.tap(find.text('RAI'));
    await tester.pumpAndSettle();

    expect(find.text('Calcolo RAI'), findsOneWidget);
    expect(find.text('LOCALE 1'), findsOneWidget);
    expect(find.text('Apertura 1'), findsOneWidget);
    expect(find.text('L'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(find.text('IMP'), findsOneWidget);
    expect(find.text('SP'), findsOneWidget);
  });

  testWidgets('con la tastiera aperta il campo L resta visibile', (
    tester,
  ) async {
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RAI'));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).at(2));
    await tester.pumpAndSettle();

    expect(find.text('L'), findsOneWidget);
    expect(find.text('+'), findsNothing);

    final campoL = tester.getRect(find.byType(TextField).at(2));
    final altezzaSchermo =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(campoL.bottom, lessThanOrEqualTo(altezzaSchermo - 280));
    expect(campoL.top, greaterThan(0));
  });

  testWidgets('il calcolo RAI aggiorna area e rapporto', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RAI'));
    await tester.pumpAndSettle();

    final campi = find.byType(TextField);
    await tester.enterText(campi.at(1), '12');
    await tester.enterText(campi.at(2), '1,20');
    await tester.enterText(campi.at(3), '1,50');
    await tester.pumpAndSettle();

    expect(find.text('12,00'), findsWidgets);
    expect(find.text('1,08'), findsWidgets);
    expect(find.text('11,11'), findsOneWidget);
    expect(find.text('NON VERIFICATO'), findsOneWidget);
  });

  testWidgets('i campi misura usano la tastiera numerica e si riaprono', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RAI'));
    await tester.pumpAndSettle();

    final campoL = find.byType(TextField).at(2);
    final campo = tester.widget<TextField>(campoL);
    expect(
      campo.keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );

    await tester.tap(campoL);
    await tester.pumpAndSettle();
    await tester.enterText(campoL, '1,20');
    await tester.pumpAndSettle();

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(campoL);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('i pulsanti in alto restano visibili sul telefono', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    expect(find.text('RAI'), findsOneWidget);
    expect(find.text('Lavagna'), findsOneWidget);
    expect(find.text('Decimali:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la lavagna salva una riga di misura', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    expect(find.text('Lavagna 1'), findsOneWidget);
    expect(find.text('Disegna'), findsOneWidget);
    expect(find.text('Punto'), findsWidgets);
    expect(find.text('PDF'), findsOneWidget);

    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();

    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), '1');
    await tester.enterText(campi.at(1), '2');
    await tester.enterText(campi.at(2), '4,20');
    await tester.pumpAndSettle();

    expect(find.text('4,20'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('lavagne_rilievo'), contains('4,20'));
  });

  testWidgets('toccando la casella punto compare la tastiera', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('riaprendo la lavagna i dati restano', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();

    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), '1');
    await tester.enterText(campi.at(1), '2');
    await tester.enterText(campi.at(2), '4,20');
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    expect(find.text('4,20'), findsOneWidget);
  });

  testWidgets('si possono aggiungere linee e punti anche dopo', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.dragFrom(
      area.topLeft + const Offset(30, 30),
      const Offset(90, 50),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(140, 180));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Disegna'));
    await tester.pumpAndSettle();
    final telaRiaperta = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
      ),
    );
    await tester.dragFrom(
      telaRiaperta.topLeft + const Offset(50, 90),
      const Offset(70, 40),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(
      telaRiaperta.topLeft +
          Offset(telaRiaperta.width * 0.75, telaRiaperta.height * 0.7),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 2);
    expect(((salvato['tratti'] as List).first as List).length, 2);
    expect((salvato['punti'] as List).length, 3);

    final punti = salvato['punti'] as List;
    final primo = punti[0] as Map<String, dynamic>;
    final secondo = punti[1] as Map<String, dynamic>;
    expect(primo['x'], isNot(secondo['x']));
    expect(primo['y'], isNot(secondo['y']));
  });

  testWidgets('toccando due punti si compila la riga e si chiede la distanza', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.widgetWithText(FilledButton, 'Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(160, 180));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Misura'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(160, 180));
    await tester.pumpAndSettle();

    expect(find.text('Distanza tra 1 e 2'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4,20');
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();

    expect(find.text('1'), findsWidgets);
    expect(find.text('2'), findsWidgets);
    expect(find.text('4,20'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    final misure = salvato['misure'] as List;
    expect(misure.length, 1);
    expect((misure.first as Map<String, dynamic>)['punto'], '1');
    expect((misure.first as Map<String, dynamic>)['altroPunto'], '2');
    expect((misure.first as Map<String, dynamic>)['distanza'], '4,20');

    await tester.tap(find.widgetWithText(FilledButton, 'Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(220, 60));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Verifica'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();

    final pittore =
        tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittore.puntoSelezionato, 1);
    expect(pittore.puntiCollegati, contains(2));
    expect(pittore.puntiCollegati, isNot(contains(3)));
  });

  testWidgets('una linea si seziona, si cancella e la vista si ingrandisce', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    final inizio = area.topLeft + const Offset(40, 50);
    await tester.timedDragFrom(
      inizio,
      const Offset(160, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    var prefs = await SharedPreferences.getInstance();
    var salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 1);
    expect(((salvato['tratti'] as List).first as List).length, 2);

    await tester.tap(find.widgetWithText(FilledButton, 'Seziona'));
    await tester.pumpAndSettle();
    await tester.tapAt(inizio + const Offset(80, 0));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 2);

    await tester.tap(find.widgetWithText(FilledButton, 'Cancella'));
    await tester.pumpAndSettle();
    await tester.tapAt(inizio + const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(find.text('Vuoi cancellare questa linea?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sì'));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 1);

    await tester.tap(find.widgetWithText(OutlinedButton, '+'));
    await tester.pumpAndSettle();
    final pittore = tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittore.scala, greaterThan(1));

    await tester.tap(find.widgetWithText(FilledButton, 'Sposta'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.center,
      const Offset(30, 20),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    final pittoreSpostato =
        tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittoreSpostato.spostamento, isNot(Offset.zero));
  });

  testWidgets('una linea nuova si aggancia al vertice e alla linea', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    final inizio = area.topLeft + const Offset(40, 60);
    await tester.timedDragFrom(
      inizio,
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    var prefs = await SharedPreferences.getInstance();
    var salvato =
        lavagnaSalvata(prefs);
    final prima = (salvato['tratti'] as List).first as List;
    final finePrima = prima.last as Map<String, dynamic>;

    // Parte un poco a destra del vertice: deve agganciarsi lo stesso.
    await tester.timedDragFrom(
      inizio + const Offset(152, 10),
      const Offset(0, 90),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 2);
    final seconda = (salvato['tratti'] as List)[1] as List;
    final inizioSeconda = seconda.first as Map<String, dynamic>;
    expect(inizioSeconda['x'], closeTo(finePrima['x'] as num, 0.001));
    expect(inizioSeconda['y'], closeTo(finePrima['y'] as num, 0.001));

    // Arriva vicino al centro della prima linea: deve fermarsi sulla linea.
    final centroPrima = inizio + const Offset(70, 0);
    await tester.timedDragFrom(
      area.topLeft + const Offset(40, 180),
      centroPrima - (area.topLeft + const Offset(40, 180)) + const Offset(0, 8),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    final tratti = salvato['tratti'] as List;
    // La prima linea si spezza nel punto di contatto.
    expect(tratti.length, greaterThanOrEqualTo(4));
    final terza = tratti.last as List;
    final fineTerza = terza.last as Map<String, dynamic>;
    final yLinea = (prima.first as Map<String, dynamic>)['y'] as num;
    expect(fineTerza['y'], closeTo(yLinea, 0.01));
  });

  testWidgets('ogni lavagna tiene i suoi punti e le sue misure', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();
    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), '1');
    await tester.enterText(campi.at(1), '2');
    await tester.enterText(campi.at(2), '4,20');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Nuova lavagna'));
    await tester.pumpAndSettle();
    expect(find.text('Lavagna 2'), findsOneWidget);
    expect(find.text('4,20'), findsNothing);

    await tester.tap(find.text('Lavagna 2'));
    await tester.pumpAndSettle();
    expect(find.text('Le tue lavagne'), findsOneWidget);
    await tester.tap(find.text('Lavagna 1'));
    await tester.pumpAndSettle();

    expect(find.text('Lavagna 1'), findsOneWidget);
    expect(find.text('4,20'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final archivio =
        jsonDecode(prefs.getString('lavagne_rilievo')!) as Map<String, dynamic>;
    expect((archivio['lavagne'] as List).length, 2);
  });

  testWidgets('la lavagna di prima si riapre come Lavagna 1', (tester) async {
    SharedPreferences.setMockInitialValues({
      'lavagna_rilievo': jsonEncode({
        'tratti': [],
        'punti': [],
        'misure': [
          {'punto': '1', 'altroPunto': '2', 'distanza': '4,20'},
        ],
      }),
    });

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lavagna'));
    await tester.pumpAndSettle();

    expect(find.text('Lavagna 1'), findsOneWidget);
    expect(find.text('4,20'), findsOneWidget);
  });
}
