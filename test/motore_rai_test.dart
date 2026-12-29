import 'package:calcolo_flutter/motore_rai.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calcola area finestrata senza davanzale e senza sporgenza', () {
    final risultato = MotoreRai.calcolaApertura(
      larghezza: '1,20',
      altezza: '1,50',
      hdavanzale: '0',
      imposta: '0,20',
      sporgenza: '0',
    );

    expect(risultato.htot, closeTo(1.70, 0.0001));
    expect(risultato.l2, closeTo(0.60, 0.0001));
    expect(risultato.terzo, closeTo(0, 0.0001));
    expect(risultato.intero, closeTo(0.90, 0.0001));
    expect(risultato.area, closeTo(1.08, 0.0001));
  });

  test('il rapporto non verificato se supera quello richiesto', () {
    expect(MotoreRai.rapportoVerificato(8.01, 8), isFalse);
    expect(MotoreRai.rapportoVerificato(8.00, 8), isTrue);
    expect(MotoreRai.calcolaRapporto(16, 2), 8);
  });
}
