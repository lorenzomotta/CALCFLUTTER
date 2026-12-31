import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/raccordi_muri.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lo spessore vero si salva e si rilegge', () {
    final muro = TrattoLavagna(
      tipo: TipoTratto.muroEsterno,
      spessoreMetri: 0.30,
      punti: [
        PuntoLavagna(x: 0.1, y: 0.2),
        PuntoLavagna(x: 0.4, y: 0.2),
      ],
    );

    final riletto = TrattoLavagna.fromJson(muro.toJson());
    expect(riletto.tipo, TipoTratto.muroEsterno);
    expect(riletto.spessoreMetri, closeTo(0.30, 0.0001));
  });

  test('un muro salvato prima, senza spessore, si apre lo stesso', () {
    final riletto = TrattoLavagna.fromJson({
      'tipo': 'muroInterno',
      'punti': [
        {'x': 0.1, 'y': 0.2},
        {'x': 0.4, 'y': 0.2},
      ],
    });
    expect(riletto.tipo, TipoTratto.muroInterno);
    expect(riletto.spessoreMetri, isNull);
  });

  test('una linea non salva lo spessore', () {
    final linea = TrattoLavagna(
      punti: [
        PuntoLavagna(x: 0.1, y: 0.2),
        PuntoLavagna(x: 0.4, y: 0.2),
      ],
    );
    expect(linea.toJson().containsKey('spessoreMetri'), isFalse);
  });

  test('lo spessore si legge con la virgola o con il punto', () {
    expect(leggiSpessoreMetri('0,30'), closeTo(0.30, 0.0001));
    expect(leggiSpessoreMetri('0.25'), closeTo(0.25, 0.0001));
    expect(leggiSpessoreMetri(''), isNull);
    expect(leggiSpessoreMetri('0'), isNull);
    expect(testoSpessoreMetri(0.3), '0,30');
    expect(spessoreMetriPredefinito(TipoTratto.muroEsterno), 0.30);
    expect(spessoreMetriPredefinito(TipoTratto.muroInterno), 0.10);
  });

  test('si possono accendere più muri insieme', () {
    final linee = contornoMuri(
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.2, y: 0.3),
            PuntoLavagna(x: 0.8, y: 0.3),
          ],
        ),
        TrattoLavagna(
          tipo: TipoTratto.muroInterno,
          punti: [
            PuntoLavagna(x: 0.2, y: 0.7),
            PuntoLavagna(x: 0.8, y: 0.7),
          ],
        ),
      ],
      area: const Size(200, 200),
      evidenziati: {0, 1},
    );

    expect(linee.where((pezzo) => pezzo.evidenziato), isNotEmpty);
    expect(linee.where((pezzo) => !pezzo.evidenziato), isEmpty);
  });
}
