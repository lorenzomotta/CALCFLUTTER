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
      tratti: [TrattoLavagna(punti: tratto)],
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
      tratti: [TrattoLavagna(punti: tratto)],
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
      tratti: [TrattoLavagna(punti: tratto)],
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
      tratti: [TrattoLavagna(punti: tratto)],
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

  test('il punto si aggancia allo spigolo vero del muro', () {
    final muro = TrattoLavagna(
      tipo: TipoTratto.muroEsterno,
      punti: [
        PuntoLavagna(x: 0.1, y: 0.5),
        PuntoLavagna(x: 0.9, y: 0.5),
      ],
    );
    // Centro del muro a y=100, mezzo spessore 9: lo spigolo sta a y=91.
    final aggancio = trovaAggancio(
      tocco: const Offset(22, 90),
      tratti: [muro],
      punti: const [],
      area: area,
      sogliaVertice: 28,
      sogliaLinea: 22,
      spigoliDeiMuri: true,
    );

    expect(aggancio, isNotNull);
    expect(aggancio!.tipo, TipoAggancio.vertice);
    expect(aggancio.punto.dy, isNot(closeTo(100, 0.5)));
    expect((aggancio.punto.dy - 91).abs() < 1 || (aggancio.punto.dy - 109).abs() < 1, isTrue);
  });

  test('il punto si aggancia allo spigolo dell apertura, non al centro', () {
    final muro = TrattoLavagna(
      tipo: TipoTratto.muroEsterno,
      punti: [
        PuntoLavagna(x: 0.1, y: 0.5),
        PuntoLavagna(x: 0.9, y: 0.5),
      ],
    );
    final apertura = AperturaLavagna(
      x1: 0.4,
      y1: 0.5,
      x2: 0.6,
      y2: 0.5,
      spessore: 18,
      tipo: 'F',
      larghezza: '1,20',
      altezza: '1,50',
      davanzale: '0,90',
    );
    // Spalla sinistra sul centro: (80, 100). Spigolo vero: (80, 91).
    final aggancio = trovaAggancio(
      tocco: const Offset(80, 92),
      tratti: [muro],
      punti: const [],
      area: area,
      sogliaVertice: 28,
      sogliaLinea: 22,
      aperture: [apertura],
      spigoliDeiMuri: true,
    );

    expect(aggancio, isNotNull);
    expect(aggancio!.tipo, TipoAggancio.vertice);
    expect(aggancio.punto.dx, closeTo(80, 0.5));
    expect(aggancio.punto.dy, closeTo(91, 0.5));
  });

  test('con ORTHO la linea diventa orizzontale o verticale', () {
    final inizio = PuntoLavagna(x: 0.2, y: 0.3);
    final piuLarga = puntoOrtho(
      inizio: inizio,
      fine: PuntoLavagna(x: 0.8, y: 0.4),
      area: area,
    );
    expect(piuLarga.x, closeTo(0.8, 0.001));
    expect(piuLarga.y, closeTo(0.3, 0.001));

    final piuAlta = puntoOrtho(
      inizio: inizio,
      fine: PuntoLavagna(x: 0.25, y: 0.9),
      area: area,
    );
    expect(piuAlta.x, closeTo(0.2, 0.001));
    expect(piuAlta.y, closeTo(0.9, 0.001));
  });

  test('il punto salvato puo uscire dal foglio iniziale', () {
    final punto = puntoDaPixel(const Offset(-40, 260), area);
    expect(punto.x, closeTo(-0.2, 0.001));
    expect(punto.y, closeTo(1.3, 0.001));
  });

  test('lo zoom puo diventare molto piccolo o molto grande', () {
    expect(limitaScala(0.1), closeTo(0.1, 0.001));
    expect(limitaScala(12), closeTo(12, 0.001));
    expect(limitaScala(0.01), scalaMinimaLavagna);
    expect(limitaScala(80), scalaMassimaLavagna);
  });
}
