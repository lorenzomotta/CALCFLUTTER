import 'dart:convert';
import 'dart:typed_data';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/file_rilievo.dart';
import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/magazzino_sfondi.dart';
import 'package:calcolo_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sceltaVera = scegliFileRilievo;
  final condividiVero = condividiRilievo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MagazzinoSfondi.memoria = {};
  });

  tearDown(() {
    MagazzinoSfondi.memoria = null;
    scegliFileRilievo = sceltaVera;
    condividiRilievo = condividiVero;
  });

  test('il rilievo si scrive e si rilegge dal file', () {
    final dati = DatiLavagna(
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          spessoreMetri: 0.30,
          punti: [
            PuntoLavagna(x: 0.1, y: 0.2),
            PuntoLavagna(x: 0.5, y: 0.2),
          ],
        ),
      ],
      punti: [PuntoNumerato(numero: 1, x: 0.1, y: 0.2)],
      misure: [MisuraLavagna(punto: '1', altroPunto: '2', distanza: '4,20')],
    );
    final sfondo = Uint8List.fromList([1, 2, 3, 4]);
    final testo = creaFileRilievo(
      nome: 'Cucina',
      dati: dati,
      sfondoBytes: sfondo,
    );
    final riletto = leggiFileRilievo(testo);

    expect(riletto.nome, 'Cucina');
    expect(riletto.dati.tratti.single.tipo, TipoTratto.muroEsterno);
    expect(riletto.dati.tratti.single.spessoreMetri, closeTo(0.30, 0.0001));
    expect(riletto.dati.misure.single.distanza, '4,20');
    expect(riletto.sfondoBytes, sfondo);
    expect(nomeFileRilievo('Cucina'), 'Cucina.rilievo');
    expect(nomeFileRilievo('A/B'), 'A B.rilievo');
  });

  test('un file che non è un rilievo viene rifiutato', () {
    expect(
      () => leggiFileRilievo('{"ciao": true}'),
      throwsA(
        isA<ErroreRilievo>().having(
          (errore) => errore.messaggio,
          'messaggio',
          'Questo file non è un rilievo.',
        ),
      ),
    );
  });

  testWidgets('apri file mette il rilievo in una lavagna nuova', (tester) async {
    final testo = creaFileRilievo(
      nome: 'Cantiere',
      dati: DatiLavagna(
        punti: [PuntoNumerato(numero: 7, x: 0.3, y: 0.4)],
        misure: [MisuraLavagna(punto: '7', altroPunto: '8', distanza: '2,50')],
      ),
    );
    scegliFileRilievo = () async => Uint8List.fromList(utf8.encode(testo));

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Apri file'));
    await tester.pumpAndSettle();

    expect(find.text('Cantiere'), findsOneWidget);
    expect(find.text('Rilievo aperto: Cantiere'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scheda-misure')));
    await tester.pumpAndSettle();
    expect(find.text('2,50'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final archivio =
        jsonDecode(prefs.getString('lavagne_rilievo')!) as Map<String, dynamic>;
    expect((archivio['lavagne'] as List).length, 2);
  });

  testWidgets('salva file prepara il rilievo della lavagna aperta', (
    tester,
  ) async {
    String? nomeSalvato;
    String? contenutoSalvato;
    condividiRilievo = (nome, contenuto) async {
      nomeSalvato = nome;
      contenutoSalvato = contenuto;
    };

    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final area = tester.getRect(tela);
    await tester.timedDragFrom(
      area.topLeft + const Offset(40, 40),
      const Offset(80, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Salva file'));
    await tester.pumpAndSettle();

    expect(nomeSalvato, 'Lavagna 1.rilievo');
    final riletto = leggiFileRilievo(contenutoSalvato!);
    expect(riletto.nome, 'Lavagna 1');
    expect(riletto.dati.tratti, isNotEmpty);
  });
}
