import 'dart:convert';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/main.dart';
import 'package:calcolo_flutter/sposta_apertura.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const area = Size(200, 200);

TrattoLavagna muro(double x1, double y1, double x2, double y2) {
  return TrattoLavagna(
    tipo: TipoTratto.muroEsterno,
    punti: [
      PuntoLavagna(x: x1 / 200, y: y1 / 200),
      PuntoLavagna(x: x2 / 200, y: y2 / 200),
    ],
  );
}

AperturaLavagna finestra(double x1, double x2) {
  return AperturaLavagna(
    x1: x1 / 200,
    y1: 0.5,
    x2: x2 / 200,
    y2: 0.5,
    spessore: 18,
    tipo: 'F',
    larghezza: '1,20',
    altezza: '1,50',
    davanzale: '0,90',
  );
}

void main() {
  test('l apertura scorre nel muro, si ferma in fondo e si annulla', () {
    final apertura = finestra(60, 90);
    final scorrimento = SpostamentoApertura.inizia(
      apertura: apertura,
      // Muro diviso in due pezzi in fila: vale come uno solo.
      tratti: [muro(20, 100, 100, 100), muro(100, 100, 180, 100)],
      area: area,
    )!;

    scorrimento.trascina(const Offset(50, 30));
    expect(apertura.x1 * 200, closeTo(110, 0.001));
    expect(apertura.x2 * 200, closeTo(140, 0.001));
    expect(apertura.y1 * 200, closeTo(100, 0.001));

    scorrimento.trascina(const Offset(500, 0));
    expect(apertura.x2 * 200, closeTo(171, 0.001));
    scorrimento.trascina(const Offset(-500, 0));
    expect(apertura.x1 * 200, closeTo(29, 0.001));

    scorrimento.annulla();
    expect(apertura.x1 * 200, closeTo(60, 0.001));
  });

  test('senza muro sotto non si sposta', () {
    expect(
      SpostamentoApertura.inizia(
        apertura: finestra(60, 90),
        tratti: [muro(20, 20, 180, 20)],
        area: area,
      ),
      isNull,
    );
  });

  testWidgets('trascino l etichetta, annullo e apro le proprietà', (
    tester,
  ) async {
    final dati = DatiLavagna(
      tratti: [muro(20, 100, 180, 100)],
      aperture: [finestra(60, 90)],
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

    Future<DatiLavagna> salvati() async {
      final prefs = await SharedPreferences.getInstance();
      return ArchivioLavagne.fromJson(
        jsonDecode(prefs.getString('lavagne_rilievo')!) as Map<String, dynamic>,
      ).schedaAttiva.dati;
    }

    final tela = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
      ),
    );
    Offset sullaTela(double x, double y) =>
        tela.topLeft + Offset(tela.width * x, tela.height * y);
    final etichetta = sullaTela(0.375, 0.5);

    // Anche con Disegna attivo si sposta l'apertura, senza creare linee.
    await tester.timedDragFrom(
      etichetta,
      Offset(tela.width * 0.2, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect((await salvati()).aperture.single.x1, closeTo(0.5, 0.001));
    expect((await salvati()).tratti, hasLength(1));

    await tester.tap(find.byTooltip('Annulla'));
    await tester.pumpAndSettle();
    expect((await salvati()).aperture.single.x1, closeTo(0.3, 0.001));
    expect((await salvati()).tratti, hasLength(1));

    Future<void> clic(int millisecondi) async {
      final gesto = await tester.createGesture();
      await gesto.down(
        etichetta,
        timeStamp: Duration(milliseconds: millisecondi),
      );
      await gesto.up(timeStamp: Duration(milliseconds: millisecondi + 50));
      await tester.pumpAndSettle();
    }

    // Due clic lenti scelgono soltanto; due clic veloci aprono il modale.
    await clic(1000);
    await clic(3000);
    expect(find.byType(AlertDialog), findsNothing);
    await clic(3200);
    expect(find.text('Proprietà di F1'), findsOneWidget);
    expect(find.text('1,20'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '2,40');
    await tester.tap(find.text('PF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    final apertura = (await salvati()).aperture.single;
    expect(apertura.larghezza, '2,40');
    expect(apertura.altezza, '1,50');
    expect(apertura.tipo, 'PF');
  });
}
