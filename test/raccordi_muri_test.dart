import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/raccordi_muri.dart';
import 'package:flutter_test/flutter_test.dart';

bool _tocca(List<SegmentoContorno> linee, Offset punto) {
  for (final linea in linee) {
    if ((linea.a - punto).distance < 0.6 || (linea.b - punto).distance < 0.6) {
      return true;
    }
  }
  return false;
}

void main() {
  const area = Size(200, 200);

  test('un muro da solo resta un rettangolo chiuso', () {
    final linee = contornoMuri(
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.2, y: 0.5),
            PuntoLavagna(x: 0.8, y: 0.5),
          ],
        ),
      ],
      area: area,
    );

    expect(linee, hasLength(4));
    expect(_tocca(linee, const Offset(40, 91)), isTrue);
    expect(_tocca(linee, const Offset(160, 109)), isTrue);
  });

  test('due muri che si toccano chiudono l angolo esterno', () {
    final linee = contornoMuri(
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.2, y: 0.2),
            PuntoLavagna(x: 0.8, y: 0.2),
          ],
        ),
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.2, y: 0.2),
            PuntoLavagna(x: 0.2, y: 0.8),
          ],
        ),
      ],
      area: area,
    );

    // Giunto a (40, 40), mezzo spessore 9: lo spigolo esterno è (31, 31).
    expect(_tocca(linee, const Offset(31, 31)), isTrue);
    expect(_tocca(linee, const Offset(49, 49)), isTrue);
    // Il taglio dritto sul giunto non deve restare.
    expect(_tocca(linee, const Offset(40, 31)), isFalse);
  });

  TrattoLavagna muro(double x1, double y1, double x2, double y2) {
    return TrattoLavagna(
      tipo: TipoTratto.muroEsterno,
      punti: [
        PuntoLavagna(x: x1 / 200, y: y1 / 200),
        PuntoLavagna(x: x2 / 200, y: y2 / 200),
      ],
    );
  }

  /// Nessuna linea deve passare dentro la zona dove i muri si uniscono.
  void controllaT(List<TrattoLavagna> tratti) {
    final linee = contornoMuri(tratti: tratti, area: area);
    final dentro = const Rect.fromLTRB(91, 31, 109, 49).deflate(0.5);
    for (final linea in linee) {
      for (var i = 0; i <= 200; i++) {
        final punto = Offset.lerp(linea.a, linea.b, i / 200)!;
        expect(dentro.contains(punto), isFalse, reason: 'taglio in $punto');
      }
      // La faccia vicina è aperta dove entra l'altro muro.
      final centro = (linea.a + linea.b) / 2;
      expect(
        (centro.dy - 49).abs() < 0.1 && centro.dx > 92 && centro.dx < 108,
        isFalse,
      );
    }
    expect(_tocca(linee, const Offset(91, 49)), isTrue);
    expect(_tocca(linee, const Offset(109, 49)), isTrue);
    // La faccia lontana resta continua fino al centro.
    expect(
      linee.any(
        (l) =>
            (l.a.dy - 31).abs() < 0.1 &&
            (l.b.dy - 31).abs() < 0.1 &&
            (l.a.dx - 100) * (l.b.dx - 100) <= 0.1,
      ),
      isTrue,
    );
  }

  test('muro a T su un muro intero, senza tagli', () {
    controllaT([muro(20, 40, 180, 40), muro(100, 40, 100, 150)]);
  });

  test('muro a T su un muro già diviso in due, senza tagli', () {
    controllaT([
      muro(20, 40, 100, 40),
      muro(100, 40, 180, 40),
      muro(100, 40, 100, 150),
    ]);
  });

  test('muro a T che si ferma poco prima o poco dopo l asse', () {
    for (final y in [34.0, 46.0, 50.0]) {
      controllaT([
        muro(20, 40, 100, 40),
        muro(100, 40, 180, 40),
        muro(100, y, 100, 150),
      ]);
    }
  });

  test('due muri che si incrociano restano aperti al centro', () {
    final linee = contornoMuri(
      tratti: [muro(20, 100, 180, 100), muro(100, 20, 100, 180)],
      area: area,
    );
    // Quattro bordi divisi in due, più quattro chiusure in fondo.
    expect(linee, hasLength(12));
    expect(_tocca(linee, const Offset(91, 91)), isTrue);
    expect(_tocca(linee, const Offset(109, 109)), isTrue);
  });
}
