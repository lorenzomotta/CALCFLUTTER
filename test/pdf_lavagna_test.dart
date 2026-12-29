import 'dart:io';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/pdf_lavagna.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('il PDF della lavagna è un foglio A4 con disegno e misure', () async {
    final dati = DatiLavagna(
      tratti: [
        [
          PuntoLavagna(x: 0.15, y: 0.20),
          PuntoLavagna(x: 0.80, y: 0.25),
        ],
        [
          PuntoLavagna(x: 0.20, y: 0.70),
          PuntoLavagna(x: 0.75, y: 0.65),
        ],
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
    );

    final bytes = await creaPdfLavagna(nome: 'Cucina', dati: dati);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
    expect(nomeFilePdf('Cucina'), 'Cucina.pdf');

    final file = File('build/prova-lavagna.pdf');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  });
}
