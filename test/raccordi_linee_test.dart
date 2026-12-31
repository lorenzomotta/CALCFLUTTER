import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/raccordi_linee.dart';
import 'package:flutter_test/flutter_test.dart';

bool _tocca(List<SegmentoLinea> linee, Offset punto) {
  for (final linea in linee) {
    if ((linea.a - punto).distance < 0.6 || (linea.b - punto).distance < 0.6) {
      return true;
    }
  }
  return false;
}

TrattoLavagna linea(double x1, double y1, double x2, double y2) {
  return TrattoLavagna(
    punti: [
      PuntoLavagna(x: x1 / 200, y: y1 / 200),
      PuntoLavagna(x: x2 / 200, y: y2 / 200),
    ],
  );
}

void main() {
  const area = Size(200, 200);

  test('una linea da sola resta com era', () {
    final linee = lineeRaccordate(
      tratti: [linea(20, 40, 160, 40)],
      area: area,
    );

    expect(linee, hasLength(1));
    expect(linee.single.a.dx, closeTo(20, 0.001));
    expect(linee.single.b.dx, closeTo(160, 0.001));
  });

  test('due linee vicine chiudono l angolo', () {
    final linee = lineeRaccordate(
      tratti: [
        linea(40, 40, 120, 40),
        linea(122, 42, 122, 140),
      ],
      area: area,
    );

    expect(_tocca(linee, const Offset(121, 41)), isTrue);
    expect(linee[0].b, linee[1].a);
  });

  test('una linea a T arriva sull altra', () {
    final linee = lineeRaccordate(
      tratti: [
        linea(40, 80, 160, 80),
        linea(100, 40, 100, 78),
      ],
      area: area,
    );

    expect(linee[1].b.dx, closeTo(100, 0.001));
    expect(linee[1].b.dy, closeTo(80, 0.001));
  });
}
