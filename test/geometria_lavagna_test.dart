import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/geometria_lavagna.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const area = Size(200, 200);

  test('una linea dritta si spezza in due pezzi', () {
    final tratto = [
      PuntoLavagna(x: 0.1, y: 0.5),
      PuntoLavagna(x: 0.9, y: 0.5),
    ];
    final colpo = lineaPiuVicina(
      tratti: [tratto],
      tocco: const Offset(100, 100),
      area: area,
      soglia: 10,
    );

    expect(colpo, isNotNull);
    final pezzi = spezzaTratto(
      tratto: tratto,
      colpo: colpo!,
      area: area,
      margine: 12,
    );

    expect(pezzi, isNotNull);
    expect(pezzi!.length, 2);
    expect(pezzi[0].last.x, closeTo(0.5, 0.001));
    expect(pezzi[1].first.x, closeTo(0.5, 0.001));
    expect(pezzi[0].first.x, closeTo(0.1, 0.001));
    expect(pezzi[1].last.x, closeTo(0.9, 0.001));
  });

  test('un tocco vicino alla fine non spezza la linea', () {
    final tratto = [
      PuntoLavagna(x: 0.1, y: 0.5),
      PuntoLavagna(x: 0.9, y: 0.5),
    ];
    final colpo = lineaPiuVicina(
      tratti: [tratto],
      tocco: const Offset(24, 100),
      area: area,
      soglia: 10,
    );

    expect(colpo, isNotNull);
    final pezzi = spezzaTratto(
      tratto: tratto,
      colpo: colpo!,
      area: area,
      margine: 12,
    );
    expect(pezzi, isNull);
  });

  test('il vertice vince sulla linea vicina', () {
    final tratto = [
      PuntoLavagna(x: 0.1, y: 0.5),
      PuntoLavagna(x: 0.9, y: 0.5),
    ];
    final aggancio = trovaAggancio(
      tocco: const Offset(28, 108),
      tratti: [tratto],
      punti: const [],
      area: area,
      sogliaVertice: 28,
      sogliaLinea: 22,
    );

    expect(aggancio, isNotNull);
    expect(aggancio!.tipo, TipoAggancio.vertice);
    expect(aggancio.punto.dx, closeTo(20, 0.001));
    expect(aggancio.punto.dy, closeTo(100, 0.001));
  });

  test('a meta linea l aggancio cade sulla linea', () {
    final tratto = [
      PuntoLavagna(x: 0.1, y: 0.5),
      PuntoLavagna(x: 0.9, y: 0.5),
    ];
    final aggancio = trovaAggancio(
      tocco: const Offset(100, 112),
      tratti: [tratto],
      punti: const [],
      area: area,
      sogliaVertice: 28,
      sogliaLinea: 22,
    );

    expect(aggancio, isNotNull);
    expect(aggancio!.tipo, TipoAggancio.linea);
    expect(aggancio.punto.dx, closeTo(100, 0.001));
    expect(aggancio.punto.dy, closeTo(100, 0.001));
  });
}
