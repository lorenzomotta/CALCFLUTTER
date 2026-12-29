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
}
