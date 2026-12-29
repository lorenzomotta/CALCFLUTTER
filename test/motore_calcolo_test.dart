import 'package:calcolo_flutter/motore_calcolo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calcola l\'esempio con parentesi e virgola', () {
    final risultato = MotoreCalcolo.calcola('(3,2*5,2) + 10');
    expect(risultato.riuscito, isTrue);
    expect(risultato.valore, closeTo(26.64, 0.0001));
  });

  test('rispetta la precedenza delle operazioni', () {
    final risultato = MotoreCalcolo.calcola('2+3*4');
    expect(risultato.valore, 14);
  });

  test('calcola la percentuale su somma', () {
    final risultato = MotoreCalcolo.calcola('200+10%');
    expect(risultato.valore, closeTo(220, 0.0001));
  });

  test('formatta con virgola e decimali', () {
    expect(MotoreCalcolo.formatta(0, 2), '0,00');
    expect(MotoreCalcolo.formatta(1234.5, 2), '1.234,50');
  });

  test('segnala la divisione per zero', () {
    final risultato = MotoreCalcolo.calcola('10/0');
    expect(risultato.riuscito, isFalse);
  });
}
