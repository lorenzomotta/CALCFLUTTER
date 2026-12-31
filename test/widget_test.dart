import 'dart:convert';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/dxf_lavagna.dart';
import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/main.dart';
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

/// Punti di un tratto salvato. Le lavagne vecchie erano solo un elenco.
List puntiTrattoSalvato(dynamic tratto) {
  if (tratto is List) return tratto;
  return (tratto as Map<String, dynamic>)['punti'] as List;
}

String tipoTrattoSalvato(dynamic tratto) {
  if (tratto is List) return 'linea';
  return (tratto as Map<String, dynamic>)['tipo'] as String? ?? 'linea';
}

Future<void> apriSchedaMisure(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('scheda-misure')));
  await tester.pumpAndSettle();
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
    expect(find.text('RILIEVO'), findsOneWidget);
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
    expect(find.text('RILIEVO'), findsOneWidget);
    expect(find.text('Decimali:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la lavagna salva una riga di misura', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    expect(find.text('Lavagna 1'), findsOneWidget);
    expect(find.byTooltip('Disegna'), findsOneWidget);
    expect(find.byTooltip('Punto'), findsOneWidget);
    expect(find.byTooltip('PDF'), findsOneWidget);
    expect(find.byTooltip('DXF'), findsOneWidget);
    expect(find.byTooltip('Salva file'), findsOneWidget);
    expect(find.byTooltip('Apri file'), findsOneWidget);
    expect(find.text('Disegno'), findsOneWidget);

    await apriSchedaMisure(tester);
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
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await apriSchedaMisure(tester);
    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('riaprendo la lavagna i dati restano', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();

    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await apriSchedaMisure(tester);
    await tester.tap(find.text('Riga'));
    await tester.pumpAndSettle();

    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), '1');
    await tester.enterText(campi.at(1), '2');
    await tester.enterText(campi.at(2), '4,20');
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await apriSchedaMisure(tester);

    expect(find.text('4,20'), findsOneWidget);
  });

  testWidgets('si possono aggiungere linee e punti anche dopo', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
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

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(140, 180));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Disegna'));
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

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(
      telaRiaperta.topLeft +
          Offset(telaRiaperta.width * 0.75, telaRiaperta.height * 0.7),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 2);
    expect(puntiTrattoSalvato((salvato['tratti'] as List).first).length, 2);
    expect((salvato['punti'] as List).length, 3);

    final punti = salvato['punti'] as List;
    final primo = punti[0] as Map<String, dynamic>;
    final secondo = punti[1] as Map<String, dynamic>;
    expect(primo['x'], isNot(secondo['x']));
    expect(primo['y'], isNot(secondo['y']));
  });

  testWidgets('tenendo premuto un punto lo si trascina', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    final dove = area.topLeft + const Offset(80, 90);

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(dove);
    await tester.pumpAndSettle();

    Future<Map> primoPunto() async {
      final prefs = await SharedPreferences.getInstance();
      return (lavagnaSalvata(prefs)['punti'] as List).first as Map;
    }

    final prima = await primoPunto();
    final xPrima = (prima['x'] as num).toDouble();
    final yPrima = (prima['y'] as num).toDouble();

    final gesto = await tester.startGesture(dove);
    await tester.pump(const Duration(milliseconds: 500));
    await gesto.moveBy(const Offset(90, 40));
    await tester.pump();
    await gesto.up();
    await tester.pumpAndSettle();

    final dopo = await primoPunto();
    expect((dopo['x'] as num).toDouble(), isNot(closeTo(xPrima, 0.02)));
    expect((dopo['y'] as num).toDouble(), isNot(closeTo(yPrima, 0.02)));

    await tester.tap(find.byTooltip('Annulla'));
    await tester.pumpAndSettle();
    final annullato = await primoPunto();
    expect((annullato['x'] as num).toDouble(), closeTo(xPrima, 0.001));
    expect((annullato['y'] as num).toDouble(), closeTo(yPrima, 0.001));

    await tester.tapAt(dove);
    await tester.pumpAndSettle();
    expect(find.text('Numero del punto'), findsOneWidget);
  });

  testWidgets('toccando due punti si compila la riga e si chiede la distanza', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(160, 180));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Misura'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(160, 180));
    await tester.pumpAndSettle();

    expect(find.text('Distanza tra 1 e 2'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4,20');
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    final misure = salvato['misure'] as List;
    expect(misure.length, 1);
    expect((misure.first as Map<String, dynamic>)['punto'], '1');
    expect((misure.first as Map<String, dynamic>)['altroPunto'], '2');
    expect((misure.first as Map<String, dynamic>)['distanza'], '4,20');

    // Se ritocchi gli stessi due punti, deve riproporre la misura già scritta.
    await tester.tap(find.byTooltip('Misura'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(160, 180));
    await tester.pumpAndSettle();

    expect(find.text('Distanza tra 1 e 2'), findsOneWidget);
    expect(find.widgetWithText(TextField, '4,20'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Annulla'));
    await tester.pumpAndSettle();

    // Vale anche toccando prima il punto 2 e poi il punto 1.
    // La tela può essersi spostata: si ricalcola dove sono i punti.
    final telaOra = tester.getRect(tela);
    final puntiOra = lavagnaSalvata(await SharedPreferences.getInstance())['punti'] as List;
    Offset dovePunto(int indice) {
      final punto = puntiOra[indice] as Map<String, dynamic>;
      return telaOra.topLeft +
          Offset(
            (punto['x'] as num).toDouble() * telaOra.width,
            (punto['y'] as num).toDouble() * telaOra.height,
          );
    }

    await tester.tapAt(dovePunto(1));
    await tester.pumpAndSettle();
    await tester.tapAt(dovePunto(0));
    await tester.pumpAndSettle();

    expect(find.text('Distanza tra 2 e 1'), findsOneWidget);
    expect(find.widgetWithText(TextField, '4,20'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4,50');
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();

    final dopoModifica = lavagnaSalvata(await SharedPreferences.getInstance());
    final misureDopo = dopoModifica['misure'] as List;
    expect(misureDopo.length, 1);
    expect((misureDopo.first as Map<String, dynamic>)['punto'], '1');
    expect((misureDopo.first as Map<String, dynamic>)['altroPunto'], '2');
    expect((misureDopo.first as Map<String, dynamic>)['distanza'], '4,50');

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(220, 60));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Verifica'));
    await tester.pumpAndSettle();
    await tester.tapAt(area.topLeft + const Offset(40, 40));
    await tester.pumpAndSettle();

    final pittore =
        tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittore.puntoSelezionato, 1);
    expect(pittore.puntiCollegati, contains(2));
    expect(pittore.puntiCollegati, isNot(contains(3)));
    expect(find.text('Misure dal punto 1'), findsOneWidget);
    expect(find.text('1 → 2: 4,50 m'), findsOneWidget);

    await apriSchedaMisure(tester);
    expect(find.text('4,50'), findsOneWidget);
  });

  testWidgets('una linea si seziona, si cancella e la vista si ingrandisce', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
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
    expect(puntiTrattoSalvato((salvato['tratti'] as List).first).length, 2);

    await tester.tap(find.byTooltip('Seziona'));
    await tester.pumpAndSettle();
    await tester.tapAt(inizio + const Offset(80, 0));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 2);

    await tester.tap(find.byTooltip('Cancella'));
    await tester.pumpAndSettle();
    await tester.tapAt(inizio + const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(find.text('Vuoi cancellare questo tratto?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sì'));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    expect((salvato['tratti'] as List).length, 1);

    await tester.tap(find.byTooltip('Ingrandisci'));
    await tester.pumpAndSettle();
    final pittore = tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittore.scala, greaterThan(1));

    await tester.tap(find.byTooltip('Sposta'));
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

  testWidgets('dopo lo zoom si puo disegnare anche fuori dal primo foglio', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );

    // Prima lo zoom si fermava a 0,4. Ora deve poter scendere ancora.
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('Rimpicciolisci'));
      await tester.pumpAndSettle();
    }
    final pittore = tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;
    expect(pittore.scala, lessThan(0.4));

    final area = tester.getRect(tela);
    await tester.timedDragFrom(
      area.topLeft + const Offset(24, 10),
      const Offset(70, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    final punti = puntiTrattoSalvato((salvato['tratti'] as List).first);
    final primo = punti.first as Map<String, dynamic>;
    expect((primo['y'] as num).toDouble(), lessThan(0));
  });

  testWidgets('una linea nuova si aggancia al vertice e alla linea', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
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
    final prima = puntiTrattoSalvato((salvato['tratti'] as List).first);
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
    final seconda = puntiTrattoSalvato((salvato['tratti'] as List)[1]);
    final inizioSeconda = seconda.first as Map<String, dynamic>;
    expect(inizioSeconda['x'], closeTo(finePrima['x'] as num, 0.001));
    expect(inizioSeconda['y'], closeTo(finePrima['y'] as num, 0.001));

    // Con ORTHO la linea sale dritta e si ferma sulla prima linea.
    final centroPrima = inizio + const Offset(70, 0);
    await tester.timedDragFrom(
      centroPrima + const Offset(0, 120),
      const Offset(0, -112),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato =
        lavagnaSalvata(prefs);
    final tratti = salvato['tratti'] as List;
    // La prima linea si spezza nel punto di contatto.
    expect(tratti.length, greaterThanOrEqualTo(4));
    final terza = puntiTrattoSalvato(tratti.last);
    final fineTerza = terza.last as Map<String, dynamic>;
    final yLinea = (prima.first as Map<String, dynamic>)['y'] as num;
    expect(fineTerza['y'], closeTo(yLinea, 0.01));
  });

  testWidgets('ogni lavagna tiene i suoi punti e le sue misure', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await apriSchedaMisure(tester);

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
    await apriSchedaMisure(tester);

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
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await apriSchedaMisure(tester);

    expect(find.text('Lavagna 1'), findsOneWidget);
    expect(find.text('4,20'), findsOneWidget);
  });

  testWidgets('ORTHO è acceso e la linea resta in asse', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('ORTHO'), findsOneWidget);
    expect(
      find.textContaining('ORTHO attivo'),
      findsOneWidget,
    );

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    await tester.timedDragFrom(
      area.topLeft + const Offset(40, 40),
      const Offset(120, 40),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    var prefs = await SharedPreferences.getInstance();
    var salvato = lavagnaSalvata(prefs);
    var tratto = puntiTrattoSalvato((salvato['tratti'] as List).first);
    var inizio = tratto.first as Map<String, dynamic>;
    var fine = tratto.last as Map<String, dynamic>;
    expect(fine['y'], closeTo(inizio['y'] as num, 0.001));
    expect(fine['x'], isNot(closeTo(inizio['x'] as num, 0.001)));

    await tester.tap(find.byTooltip('ORTHO'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(40, 120),
      const Offset(90, 50),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    salvato = lavagnaSalvata(prefs);
    tratto = puntiTrattoSalvato((salvato['tratti'] as List).last);
    inizio = tratto.first as Map<String, dynamic>;
    fine = tratto.last as Map<String, dynamic>;
    expect(fine['x'], isNot(closeTo(inizio['x'] as num, 0.01)));
    expect(fine['y'], isNot(closeTo(inizio['y'] as num, 0.01)));
  });

  test('una lavagna salvata prima, senza testi, si apre lo stesso', () {
    final dati = DatiLavagna.fromJson({
      'tratti': [
        [
          {'x': 0.1, 'y': 0.2},
          {'x': 0.4, 'y': 0.2},
        ],
      ],
    });
    expect(dati.testi, isEmpty);
  });

  test('una linea salvata prima resta una linea', () {
    final dati = DatiLavagna.fromJson({
      'tratti': [
        [
          {'x': 0.1, 'y': 0.2},
          {'x': 0.4, 'y': 0.2},
        ],
      ],
    });
    expect(dati.tratti.single.tipo, TipoTratto.linea);
    expect(dati.tratti.single.punti.length, 2);
  });

  testWidgets('si può scrivere lo spessore di uno o più muri', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 40),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Muro interno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 90),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Disegna'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 140),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Spessore'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tocca uno o più muri. Tocca di nuovo per toglierli.'),
      findsOneWidget,
    );
    expect(find.text('Scrivi spessore'), findsOneWidget);

    // Dopo Spessore il pulsante occupa spazio: si ricalcola la tela.
    final areaSpessore = tester.getRect(tela);

    await tester.tapAt(areaSpessore.topLeft + const Offset(100, 140));
    await tester.pumpAndSettle();
    expect(find.text('Tocca un muro, non una linea.'), findsOneWidget);
    await tester.tapAt(areaSpessore.topLeft + const Offset(100, 40));
    await tester.pumpAndSettle();
    await tester.tapAt(areaSpessore.topLeft + const Offset(100, 90));
    await tester.pumpAndSettle();
    expect(find.text('2 muri scelti. Premi Scrivi spessore.'), findsOneWidget);

    await tester.tap(find.text('Scrivi spessore'));
    await tester.pumpAndSettle();
    expect(find.text('Spessore di 2 muri'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0,30');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final tratti = lavagnaSalvata(prefs)['tratti'] as List;
    expect((tratti[0] as Map)['spessoreMetri'], closeTo(0.30, 0.0001));
    expect((tratti[1] as Map)['spessoreMetri'], closeTo(0.30, 0.0001));
    expect((tratti[2] as Map).containsKey('spessoreMetri'), isFalse);
  });

  testWidgets('il punto si aggancia allo spigolo del muro', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(40, 60),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    final prefsMuro = await SharedPreferences.getInstance();
    final muro = puntiTrattoSalvato(
      (lavagnaSalvata(prefsMuro)['tratti'] as List).first,
    );
    final spigolo = muro.first as Map<String, dynamic>;

    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    final areaPunto = tester.getRect(tela);
    // Il dito è vicino allo spigolo, non proprio sopra.
    await tester.tapAt(areaPunto.topLeft + const Offset(50, 70));
    await tester.pumpAndSettle();

    var prefs = await SharedPreferences.getInstance();
    var punto = (lavagnaSalvata(prefs)['punti'] as List).single as Map;
    // Lo spigolo vero non sta sul centro del muro.
    expect(punto['y'], isNot(closeTo(spigolo['y'] as num, 0.005)));
    final dx = ((punto['x'] as num) - (spigolo['x'] as num)).abs();
    final dy = ((punto['y'] as num) - (spigolo['y'] as num)).abs();
    expect(dx, lessThan(0.05));
    expect(dy, lessThan(0.08));

    await tester.tap(find.byTooltip('OSNAP'));
    await tester.pumpAndSettle();
    await tester.tapAt(areaPunto.topLeft + const Offset(170, 70));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    punto = (lavagnaSalvata(prefs)['punti'] as List).last as Map;
    final fine = muro.last as Map<String, dynamic>;
    expect(punto['x'], isNot(closeTo(fine['x'] as num, 0.01)));
  });

  testWidgets('si possono mettere due punti vicini', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    final area = tester.getRect(tela);

    await tester.tapAt(area.topLeft + const Offset(80, 90));
    await tester.pumpAndSettle();
    // Vicino al primo punto, ma non sopra il cerchio: deve nascere il punto 2.
    await tester.tapAt(area.topLeft + const Offset(104, 90));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final punti = lavagnaSalvata(prefs)['punti'] as List;
    expect(punti.length, 2);
    expect(find.text('Numero del punto'), findsNothing);

    // Toccando proprio il primo cerchio si può ancora cambiare il punto.
    await tester.tapAt(area.topLeft + const Offset(80, 90));
    await tester.pumpAndSettle();
    expect(find.text('Numero del punto'), findsOneWidget);
  });

  testWidgets('il DXF chiede almeno una misura', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 40),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('DXF'));
    await tester.pumpAndSettle();
    expect(
      find.text('Per il DXF serve almeno una misura tra due punti.'),
      findsOneWidget,
    );
  });

  testWidgets('senza diagonali il DXF chiede se i muri sono in ortogonale', (
    tester,
  ) async {
    final dati = DatiLavagna(
      foglioLargo: 400,
      foglioAlto: 400,
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.20, y: 0.20),
            PuntoLavagna(x: 0.60, y: 0.20),
          ],
        ),
      ],
      punti: [
        PuntoNumerato(numero: 1, x: 0.20, y: 0.20),
        PuntoNumerato(numero: 2, x: 0.60, y: 0.20),
      ],
      misure: [
        MisuraLavagna(punto: '1', altroPunto: '2', distanza: '4,20'),
      ],
    );
    final archivio = ArchivioLavagne(
      attiva: '1',
      lavagne: [SchedaLavagna(id: '1', nome: 'Lavagna 1', dati: dati)],
    );
    SharedPreferences.setMockInitialValues({
      'lavagne_rilievo': jsonEncode(archivio.toJson()),
    });

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final condividiVero = condividiDxf;
    addTearDown(() => condividiDxf = condividiVero);
    condividiDxf = (nome, contenuto) async {};

    await tester.tap(find.byTooltip('DXF'));
    await tester.pumpAndSettle();

    expect(find.text('Muri in ortogonale'), findsOneWidget);
    expect(
      find.text(
        'Non ci sono diagonali. Considero tutti i muri in ortogonale, cioè solo orizzontali e verticali?',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
  });

  testWidgets('si possono disegnare muro esterno e muro interno', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 40),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Muro interno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 90),
      const Offset(140, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final tratti = lavagnaSalvata(prefs)['tratti'] as List;
    expect(tratti.length, 2);
    expect(tipoTrattoSalvato(tratti[0]), 'muroEsterno');
    expect(tipoTrattoSalvato(tratti[1]), 'muroInterno');
  });

  testWidgets('OSNAP si può spegnere e la linea non si aggancia', (tester) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('OSNAP'), findsOneWidget);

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

    await tester.tap(find.byTooltip('OSNAP'));
    await tester.pumpAndSettle();
    expect(find.textContaining('OSNAP spento'), findsOneWidget);

    await tester.timedDragFrom(
      inizio + const Offset(152, 10),
      const Offset(0, 90),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final salvato = lavagnaSalvata(prefs);
    final prima = puntiTrattoSalvato((salvato['tratti'] as List).first);
    final finePrima = prima.last as Map<String, dynamic>;
    final seconda = puntiTrattoSalvato((salvato['tratti'] as List)[1]);
    final inizioSeconda = seconda.first as Map<String, dynamic>;
    expect(inizioSeconda['x'], isNot(closeTo(finePrima['x'] as num, 0.001)));
  });

  testWidgets('il testo libero si scrive, si modifica e si sposta', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    final dove = area.topLeft + const Offset(36, 48);

    await tester.tap(find.byTooltip('Testo'));
    await tester.pumpAndSettle();
    await tester.tapAt(dove);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Cucina');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    var prefs = await SharedPreferences.getInstance();
    var testi = lavagnaSalvata(prefs)['testi'] as List;
    expect(testi, hasLength(1));
    expect((testi.first as Map)['testo'], 'Cucina');
    final xPrima = (testi.first as Map)['x'] as num;
    final yPrima = (testi.first as Map)['y'] as num;

    await tester.tapAt(dove + const Offset(8, 8));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sala');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    testi = lavagnaSalvata(prefs)['testi'] as List;
    expect((testi.first as Map)['testo'], 'Sala');

    await tester.timedDragFrom(
      dove + const Offset(8, 8),
      const Offset(50, 40),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    prefs = await SharedPreferences.getInstance();
    testi = lavagnaSalvata(prefs)['testi'] as List;
    expect((testi.first as Map)['x'], isNot(closeTo(xPrima, 0.001)));
    expect((testi.first as Map)['y'], isNot(closeTo(yPrima, 0.001)));
  });

  testWidgets('sul telefono i comandi stanno nel pulsante menu', (tester) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Comandi'), findsOneWidget);
    expect(find.byTooltip('Disegno'), findsOneWidget);
    expect(find.byTooltip('Misure'), findsOneWidget);
    expect(find.byTooltip('Disegna'), findsNothing);
    expect(find.text('Disegno'), findsNothing);
    expect(find.text('Disegna'), findsOneWidget);

    await tester.tap(find.byTooltip('Comandi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Punto'));
    await tester.pumpAndSettle();

    expect(find.text('Punto'), findsOneWidget);
    expect(
      find.text(
        'Tocca per mettere un punto. Vicino a uno spigolo del muro o dell\'apertura si aggancia. Tocca il cerchio per cambiarlo. Tieni premuto e trascina per spostarlo.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Misure'));
    await tester.pumpAndSettle();
    expect(find.text('Misure'), findsWidgets);
    await tester.tap(find.byTooltip('Disegno'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Comandi'), findsOneWidget);
  });

  testWidgets('due tocchi sul muro creano un\'apertura con la sigla', (
    tester,
  ) async {
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);

    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      area.topLeft + const Offset(30, 40),
      const Offset(160, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Apertura'));
    await tester.pumpAndSettle();
    expect(find.text('Tocca il muro in un punto, poi nell\'altro.'), findsOneWidget);

    await tester.tapAt(area.topLeft + const Offset(60, 40));
    await tester.pumpAndSettle();
    expect(
      find.text('Ora tocca il secondo punto sullo stesso muro.'),
      findsOneWidget,
    );

    await tester.tapAt(area.topLeft + const Offset(130, 40));
    await tester.pumpAndSettle();

    expect(find.text('Apertura nel muro'), findsOneWidget);
    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), '1,20');
    await tester.enterText(campi.at(1), '1,50');
    await tester.enterText(campi.at(2), '0,90');
    await tester.tap(find.text('P'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final aperture = lavagnaSalvata(prefs)['aperture'] as List;
    expect(aperture, hasLength(1));
    expect((aperture.first as Map)['tipo'], 'P');
    expect((aperture.first as Map)['larghezza'], '1,20');
    expect((aperture.first as Map)['altezza'], '1,50');
    expect((aperture.first as Map)['davanzale'], '0,90');

    await apriSchedaMisure(tester);
    expect(find.text('Aperture'), findsOneWidget);
    expect(find.text('P1'), findsOneWidget);
    expect(find.text('1,20'), findsOneWidget);
    expect(find.text('1,50'), findsOneWidget);
    expect(find.text('0,90'), findsOneWidget);
  });

  test('una lavagna vecchia senza aperture si legge lo stesso', () {
    final dati = DatiLavagna.fromJson({
      'tratti': [],
      'punti': [],
      'misure': [],
    });
    expect(dati.aperture, isEmpty);
    expect(
      siglaApertura([
        AperturaLavagna(
          x1: 0,
          y1: 0,
          x2: 1,
          y2: 0,
          spessore: 10,
          tipo: 'F',
          larghezza: '',
          altezza: '',
          davanzale: '',
        ),
        AperturaLavagna(
          x1: 0,
          y1: 0,
          x2: 1,
          y2: 0,
          spessore: 10,
          tipo: 'P',
          larghezza: '',
          altezza: '',
          davanzale: '',
        ),
        AperturaLavagna(
          x1: 0,
          y1: 0,
          x2: 1,
          y2: 0,
          spessore: 10,
          tipo: 'F',
          larghezza: '',
          altezza: '',
          davanzale: '',
        ),
      ], 2),
      'F2',
    );
  });
}
