import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/pdf_lavagna.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nel PDF i comandi di disegno sono compressi: qui si riaprono come testo.
String _comandiDisegno(Uint8List pdf) {
  final testo = latin1.decode(pdf);
  final comandi = StringBuffer();
  for (final inizio in RegExp(r'stream\r?\n').allMatches(testo)) {
    if (inizio.start >= 3 &&
        testo.substring(inizio.start - 3, inizio.start) == 'end') {
      continue;
    }
    final fine = testo.indexOf('endstream', inizio.end);
    if (fine < 0) continue;
    try {
      final aperto = zlib.decode(pdf.sublist(inizio.end, fine));
      comandi.writeln(latin1.decode(aperto));
    } on FormatException {
      // Non è un blocco compresso: qui non serve.
    }
  }
  return comandi.toString();
}

/// Lunghezze dei due lati di una linea a L, misurate dentro il PDF.
Future<(double, double)> _latiNelPdf(DatiLavagna dati, Size area) async {
  final pdf = await creaPdfLavagna(nome: 'Prova', dati: dati, area: area);
  const n = r'(-?[\d.]+)';
  final linea = RegExp(
    '$n\\s+$n\\s+m\\s+$n\\s+$n\\s+l\\s+$n\\s+$n\\s+l\\s+S',
  ).allMatches(_comandiDisegno(pdf)).single;
  final v = [for (var i = 1; i <= 6; i++) double.parse(linea.group(i)!)];
  double distanza(int a, int b) =>
      math.sqrt(math.pow(v[b] - v[a], 2) + math.pow(v[b + 1] - v[a + 1], 2));
  return (distanza(0, 2), distanza(2, 4));
}

/// Linea a L: i due lati sono lunghi [lato] pixel sullo schermo.
DatiLavagna _elle(Size area, double lato) {
  PuntoLavagna punto(double x, double y) =>
      PuntoLavagna(x: x / area.width, y: y / area.height);
  return DatiLavagna(
    tratti: [
      TrattoLavagna(
        punti: [punto(40, 40), punto(40 + lato, 40), punto(40 + lato, 40 + lato)],
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('senza sfondo due lati uguali restano uguali nel PDF', () async {
    for (final area in const [Size(400, 800), Size(900, 500)]) {
      final (largo, alto) = await _latiNelPdf(_elle(area, 200), area);
      expect(largo, greaterThan(50));
      expect(alto / largo, closeTo(1, 0.01), reason: 'schermo $area');
    }
  });

  test('il foglio fisso vale più della misura dello schermo', () async {
    const foglio = Size(400, 800);
    final dati = _elle(foglio, 200)
      ..foglioLargo = foglio.width
      ..foglioAlto = foglio.height;
    final (largo, alto) = await _latiNelPdf(dati, const Size(900, 500));
    expect(alto / largo, closeTo(1, 0.01));
  });
}
