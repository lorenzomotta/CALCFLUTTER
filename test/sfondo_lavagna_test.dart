import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/geometria_lavagna.dart';
import 'package:calcolo_flutter/importa_sfondo.dart';
import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/magazzino_sfondi.dart';
import 'package:calcolo_flutter/main.dart';
import 'package:calcolo_flutter/pdf_lavagna.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Immagine di prova: fondo azzurro con un quadrato rosso al centro.
Future<Uint8List> creaPng(int larga, int alta) async {
  final registratore = ui.PictureRecorder();
  final canvas = Canvas(registratore);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, larga.toDouble(), alta.toDouble()),
    Paint()..color = const Color(0xFFBBDDFF),
  );
  canvas.drawRect(
    Rect.fromCenter(
      center: Offset(larga / 2, alta / 2),
      width: larga / 4,
      height: larga / 4,
    ),
    Paint()..color = const Color(0xFFFF0000),
  );
  final immagine = await registratore.endRecording().toImage(larga, alta);
  final dati = await immagine.toByteData(format: ui.ImageByteFormat.png);
  immagine.dispose();
  return dati!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => MagazzinoSfondi.memoria = {});
  tearDown(() => MagazzinoSfondi.memoria = null);

  test('riconosce il tipo di file dal contenuto', () async {
    expect(eImmagine(await creaPng(10, 10)), isTrue);
    expect(eImmagine(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), isTrue);
    expect(ePdf(Uint8List.fromList(utf8.encode('%PDF-1.7'))), isTrue);
    expect(eImmagine(Uint8List.fromList(utf8.encode('ciao'))), isFalse);
  });

  test('un immagine enorme si rimpicciolisce senza deformarsi', () async {
    final immagine = await decodificaSfondo(await creaPng(6000, 1500));
    expect(immagine.width, 3000);
    expect(immagine.height, 750);
    immagine.dispose();
  });

  test('lo sfondo si salva e si rilegge, e le lavagne vecchie si aprono', () {
    final dati = DatiLavagna(
      sfondo: SfondoLavagna(
        id: '7',
        x: 0.1,
        y: 0.2,
        larghezza: 0.8,
        altezza: 0.4,
        opacita: 0.3,
      ),
      foglioLargo: 400,
      foglioAlto: 600,
    );
    final riletti = DatiLavagna.fromJson(
      jsonDecode(jsonEncode(dati.toJson())) as Map<String, dynamic>,
    );
    expect(riletti.sfondo!.id, '7');
    expect(riletti.sfondo!.opacita, 0.3);
    expect(foglioLavagna(riletti), const Size(400, 600));
    expect(DatiLavagna.fromJson({}).sfondo, isNull);
  });

  test('il PDF contiene anche lo sfondo', () async {
    final dati = DatiLavagna(
      sfondo: SfondoLavagna(
        id: '1',
        x: 0.02,
        y: 0.3,
        larghezza: 0.96,
        altezza: 0.4,
      ),
      foglioLargo: 400,
      foglioAlto: 600,
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [PuntoLavagna(x: 0.1, y: 0.4), PuntoLavagna(x: 0.9, y: 0.4)],
        ),
      ],
    );
    const area = Size(400, 600);
    final senza = await creaPdfLavagna(nome: 'Casa', dati: dati, area: area);
    final con = await creaPdfLavagna(
      nome: 'Casa',
      dati: dati,
      area: area,
      immagineSfondo: await creaPng(800, 500),
    );
    expect(con.length, greaterThan(senza.length));
    final file = File('build/prova-sfondo.pdf');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(con);
  });

  testWidgets('importo lo sfondo, faccio zoom e tutto resta allineato', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final png = (await tester.runAsync(() => creaPng(800, 400)))!;
    final sceltaVera = scegliFileSfondo;
    scegliFileSfondo = () async => png;
    addTearDown(() => scegliFileSfondo = sceltaVera);

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    PittoreLavagna pittore() =>
        tester.widget<CustomPaint>(tela).painter! as PittoreLavagna;

    Future<void> aspettaImmagine() async {
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (pittore().immagineSfondo != null) break;
      }
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip('Sfondo'));
    await aspettaImmagine();
    expect(pittore().immagineSfondo, isNotNull);
    final foglio = pittore().foglio!;
    final posto = rettangoloSfondo(pittore().sfondo!, foglio);
    expect(posto.width / posto.height, closeTo(2, 0.001));

    // Punto messo al centro esatto dell'immagine.
    Offset sulloSchermo(double x, double y) =>
        Offset(x * foglio.width, y * foglio.height) * pittore().scala +
        pittore().spostamento;
    final centroFoglio = Offset(
      posto.center.dx / foglio.width,
      posto.center.dy / foglio.height,
    );
    await tester.tap(find.byTooltip('Punto'));
    await tester.pumpAndSettle();
    // Dopo Punto il testo di aiuto può spostare la tela: si ricalcola l'origine.
    final origine = tester.getTopLeft(tela);
    await tester.tapAt(
      origine + sulloSchermo(centroFoglio.dx, centroFoglio.dy),
    );
    await tester.pumpAndSettle();

    void controllaAllineamento() {
      final punto = pittore().punti.single;
      final sfondo = rettangoloSfondo(pittore().sfondo!, pittore().foglio!);
      expect(punto.x * foglio.width, closeTo(sfondo.center.dx, 0.01));
      expect(punto.y * foglio.height, closeTo(sfondo.center.dy, 0.01));
    }

    controllaAllineamento();
    final scalaPrima = pittore().scala;
    await tester.tap(find.byTooltip('Ingrandisci'));
    await tester.pumpAndSettle();
    expect(pittore().scala, greaterThan(scalaPrima));
    controllaAllineamento();

    // Schermo ruotato: il foglio non cambia, quindi la pianta non si deforma.
    tester.view.physicalSize = const Size(1800, 2700);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(pittore().foglio, foglio);
    controllaAllineamento();

    // Chiudo e riapro: lo sfondo torna.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await aspettaImmagine();
    expect(pittore().immagineSfondo, isNotNull);
    controllaAllineamento();

    // Tolgo lo sfondo: il punto resta e il file viene eliminato.
    await tester.tap(find.byTooltip('Sfondo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Togli sfondo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sì'));
    await tester.pumpAndSettle();
    expect(pittore().sfondo, isNull);
    expect(pittore().punti, hasLength(1));
    expect(MagazzinoSfondi.memoria, isEmpty);
  });

  testWidgets('un file sbagliato mostra un avviso', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sceltaVera = scegliFileSfondo;
    scegliFileSfondo = () async => Uint8List.fromList(utf8.encode('ciao'));
    addTearDown(() => scegliFileSfondo = sceltaVera);

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sfondo'));
    await tester.pumpAndSettle();
    expect(find.text('Scegli un file JPG, PNG o PDF.'), findsOneWidget);
  });
}
