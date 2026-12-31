import 'dart:io';
import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/pdf_lavagna.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('il PDF della lavagna è un foglio A4 con disegno e misure', () async {
    final dati = DatiLavagna(
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.15, y: 0.20),
            PuntoLavagna(x: 0.80, y: 0.25),
          ],
        ),
        TrattoLavagna(
          tipo: TipoTratto.muroInterno,
          punti: [
            PuntoLavagna(x: 0.20, y: 0.70),
            PuntoLavagna(x: 0.75, y: 0.65),
          ],
        ),
      ],
      punti: [
        PuntoNumerato(numero: 1, x: 0.15, y: 0.20),
        PuntoNumerato(numero: 2, x: 0.80, y: 0.25),
        PuntoNumerato(numero: 3, x: 0.45, y: 0.68),
      ],
      misure: [
        MisuraLavagna(punto: '1', altroPunto: '2', distanza: '4,20'),
        MisuraLavagna(punto: '2', altroPunto: '3', distanza: '3,10'),
      ],
      testi: [
        TestoLavagna(testo: 'Cucina', x: 0.30, y: 0.40),
      ],
      aperture: [
        AperturaLavagna(
          x1: 0.35,
          y1: 0.22,
          x2: 0.50,
          y2: 0.23,
          spessore: 18,
          tipo: 'F',
          larghezza: '1,20',
          altezza: '1,50',
          davanzale: '0,90',
        ),
      ],
    );

    final bytes = await creaPdfLavagna(
      nome: 'Cucina',
      dati: dati,
      area: const Size(400, 700),
    );
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
    expect(nomeFilePdf('Cucina'), 'Cucina.pdf');
    expect(raggioPuntoPdf(500), 9);
    expect(raggioPuntoPdf(160), lessThan(raggioPuntoPdf(500)));
    expect(raggioPuntoPdf(80), 4.5);

    final file = File('build/prova-lavagna.pdf');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  });
}
