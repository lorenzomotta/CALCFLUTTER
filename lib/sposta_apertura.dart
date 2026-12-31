import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';

/// Fa scorrere un'apertura lungo il suo muro, senza farla uscire.
class SpostamentoApertura {
  SpostamentoApertura._({
    required this.apertura,
    required this.area,
    required this.asse,
    required this.minimo,
    required this.massimo,
  }) : _x1 = apertura.x1,
       _y1 = apertura.y1,
       _x2 = apertura.x2,
       _y2 = apertura.y2;

  /// Restituisce null se sotto l'apertura non c'è più un muro.
  static SpostamentoApertura? inizia({
    required AperturaLavagna apertura,
    required List<TrattoLavagna> tratti,
    required Size area,
  }) {
    final a = Offset(apertura.x1 * area.width, apertura.y1 * area.height);
    final b = Offset(apertura.x2 * area.width, apertura.y2 * area.height);
    final lunghezza = (b - a).distance;
    if (lunghezza == 0) return null;
    final asse = (b - a) / lunghezza;

    // Tutti i pezzi di muro sulla stessa retta dell'apertura.
    final pezzi = <({double da, double a, TipoTratto tipo})>[];
    for (final tratto in tratti) {
      if (tratto.tipo == TipoTratto.linea) continue;
      for (var i = 0; i < tratto.punti.length - 1; i++) {
        final p = puntoInPixel(tratto.punti[i], area) - a;
        final q = puntoInPixel(tratto.punti[i + 1], area) - a;
        if (_fuoriAsse(p, asse) > 1.5 || _fuoriAsse(q, asse) > 1.5) continue;
        final tp = p.dx * asse.dx + p.dy * asse.dy;
        final tq = q.dx * asse.dx + q.dy * asse.dy;
        pezzi.add((
          da: math.min(tp, tq),
          a: math.max(tp, tq),
          tipo: tratto.tipo,
        ));
      }
    }

    final centro = lunghezza / 2;
    final sotto = pezzi.where((p) => p.da <= centro && p.a >= centro).toList();
    if (sotto.isEmpty) return null;
    var da = sotto.first.da;
    var fino = sotto.first.a;

    // Un muro diviso in più pezzi in fila vale come un muro solo.
    var cresciuto = true;
    while (cresciuto) {
      cresciuto = false;
      for (final pezzo in pezzi) {
        if (pezzo.tipo != sotto.first.tipo) continue;
        if (pezzo.da > fino + 3 || pezzo.a < da - 3) continue;
        if (pezzo.da < da) {
          da = pezzo.da;
          cresciuto = true;
        }
        if (pezzo.a > fino) {
          fino = pezzo.a;
          cresciuto = true;
        }
      }
    }

    // In fondo si lascia mezzo spessore, per non finire dentro l'angolo.
    final bordo = apertura.spessore / 2;
    return SpostamentoApertura._(
      apertura: apertura,
      area: area,
      asse: asse,
      minimo: math.min(0, da + bordo),
      massimo: math.max(0, fino - bordo - lunghezza),
    );
  }

  final AperturaLavagna apertura;
  final Size area;

  /// Direzione del muro.
  final Offset asse;

  /// Di quanto può scorrere indietro e avanti.
  final double minimo;
  final double massimo;

  final double _x1;
  final double _y1;
  final double _x2;
  final double _y2;

  static double _fuoriAsse(Offset punto, Offset asse) =>
      (punto.dx * asse.dy - punto.dy * asse.dx).abs();

  /// [delta] è quanto si è mosso il dito dall'inizio del trascinamento.
  void trascina(Offset delta) {
    final lungo = (delta.dx * asse.dx + delta.dy * asse.dy).clamp(
      minimo,
      massimo,
    );
    final passo = asse * lungo;
    apertura
      ..x1 = _x1 + passo.dx / area.width
      ..y1 = _y1 + passo.dy / area.height
      ..x2 = _x2 + passo.dx / area.width
      ..y2 = _y2 + passo.dy / area.height;
  }

  /// Rimette l'apertura dov'era prima.
  void annulla() {
    apertura
      ..x1 = _x1
      ..y1 = _y1
      ..x2 = _x2
      ..y2 = _y2;
  }
}
