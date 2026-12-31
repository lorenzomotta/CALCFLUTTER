import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';

/// Un'apertura del muro che si sta modificando.
class _AperturaSulMuro {
  _AperturaSulMuro(this.apertura, this.distanza1, this.distanza2)
    : x1 = apertura.x1,
      y1 = apertura.y1,
      x2 = apertura.x2,
      y2 = apertura.y2;

  final AperturaLavagna apertura;

  /// Distanze dal vertice che resta fermo.
  final double distanza1;
  final double distanza2;

  /// Posizione di prima, per poter annullare.
  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

/// Spostamento di un vertice: un'estremità segue il dito, l'altra resta ferma.
class ModificaVertice {
  ModificaVertice._({
    required this.tratto,
    required this.primo,
    required this.area,
    required this.fermo,
    required this.direzione,
    required this.lunghezzaMinima,
    required this._aperture,
  }) : _xPrima = _verticeDi(tratto, primo).x,
       _yPrima = _verticeDi(tratto, primo).y;

  /// Restituisce null se il tratto è troppo corto per avere una direzione.
  static ModificaVertice? inizia({
    required TrattoLavagna tratto,
    required bool primo,
    required List<AperturaLavagna> aperture,
    required Size area,
  }) {
    if (tratto.punti.length < 2) return null;
    final mobile = puntoInPixel(_verticeDi(tratto, primo), area);
    final fermo = puntoInPixel(
      primo ? tratto.punti[1] : tratto.punti[tratto.punti.length - 2],
      area,
    );
    final lunghezza = (mobile - fermo).distance;
    if (lunghezza == 0) return null;

    final sulMuro = <_AperturaSulMuro>[];
    var minima = 8.0;
    if (tratto.tipo != TipoTratto.linea) {
      for (final apertura in aperture) {
        final a = Offset(apertura.x1 * area.width, apertura.y1 * area.height);
        final b = Offset(apertura.x2 * area.width, apertura.y2 * area.height);
        if (proiettaSuSegmento(a, fermo, mobile).distanza > 1.5) continue;
        if (proiettaSuSegmento(b, fermo, mobile).distanza > 1.5) continue;
        final voce = _AperturaSulMuro(
          apertura,
          (a - fermo).distance,
          (b - fermo).distance,
        );
        sulMuro.add(voce);
        minima = math.max(minima, math.max(voce.distanza1, voce.distanza2));
      }
    }

    return ModificaVertice._(
      tratto: tratto,
      primo: primo,
      area: area,
      fermo: fermo,
      direzione: (mobile - fermo) / lunghezza,
      lunghezzaMinima: minima,
      aperture: sulMuro,
    );
  }

  final TrattoLavagna tratto;

  /// Vero se si muove il primo punto del tratto, falso se si muove l'ultimo.
  final bool primo;
  final Size area;
  final Offset fermo;
  final Offset direzione;

  /// Il muro non può diventare più corto delle sue aperture.
  final double lunghezzaMinima;
  final List<_AperturaSulMuro> _aperture;
  final double _xPrima;
  final double _yPrima;

  static PuntoLavagna _verticeDi(TrattoLavagna tratto, bool primo) =>
      primo ? tratto.punti.first : tratto.punti.last;

  /// Calcola dove va il vertice, con la calamita verso gli altri tratti.
  /// Con [mantieniDirezione] il muro si allunga o si accorcia senza girare.
  ({Offset punto, bool agganciato}) proponi({
    required Offset dito,
    required bool mantieniDirezione,
    required bool aggancia,
    required List<TrattoLavagna> tratti,
    required List<PuntoNumerato> punti,
    required double sogliaVertice,
    required double sogliaLinea,
  }) {
    // Il muro non deve agganciarsi a se stesso.
    final altri = tratti.where((voce) => !identical(voce, tratto)).toList();

    var base = dito;
    if (mantieniDirezione) {
      final delta = dito - fermo;
      final lungo = delta.dx * direzione.dx + delta.dy * direzione.dy;
      base = fermo + direzione * math.max(lungo, lunghezzaMinima);
    }

    Offset? magnete;
    if (aggancia) {
      final vicino = trovaAggancio(
        tocco: base,
        tratti: altri,
        punti: punti,
        area: area,
        sogliaVertice: sogliaVertice,
        sogliaLinea: sogliaLinea,
      );
      if (!mantieniDirezione) {
        magnete = vicino?.punto;
      } else {
        if (vicino != null &&
            vicino.tipo == TipoAggancio.vertice &&
            _distanzaDallAsse(vicino.punto) < 0.8) {
          magnete = vicino.punto;
        }
        magnete ??= incrocioSullAsse(
          origine: fermo,
          fine: base,
          tratti: altri,
          area: area,
          soglia: sogliaLinea,
        );
      }
    }

    if (magnete != null && _valido(magnete, mantieniDirezione)) {
      return (punto: magnete, agganciato: true);
    }
    return (punto: _nonTroppoCorto(base), agganciato: false);
  }

  double _distanzaDallAsse(Offset punto) {
    final delta = punto - fermo;
    return (delta.dx * direzione.dy - delta.dy * direzione.dx).abs();
  }

  bool _valido(Offset punto, bool mantieniDirezione) {
    final delta = punto - fermo;
    final lungo = mantieniDirezione
        ? delta.dx * direzione.dx + delta.dy * direzione.dy
        : delta.distance;
    return lungo >= lunghezzaMinima - 0.001;
  }

  Offset _nonTroppoCorto(Offset punto) {
    final delta = punto - fermo;
    final lungo = delta.distance;
    if (lungo >= lunghezzaMinima) return punto;
    final verso = lungo < 0.001 ? direzione : delta / lungo;
    return fermo + verso * lunghezzaMinima;
  }

  /// Sposta il vertice. Le aperture restano alla stessa distanza
  /// dall'estremità ferma, quindi seguono il muro se questo gira.
  void sposta(Offset punto) {
    final vertice = _verticeDi(tratto, primo);
    vertice.x = punto.dx / area.width;
    vertice.y = punto.dy / area.height;

    final delta = punto - fermo;
    if (delta.distance == 0) return;
    final verso = delta / delta.distance;
    for (final voce in _aperture) {
      final a = fermo + verso * voce.distanza1;
      final b = fermo + verso * voce.distanza2;
      voce.apertura
        ..x1 = a.dx / area.width
        ..y1 = a.dy / area.height
        ..x2 = b.dx / area.width
        ..y2 = b.dy / area.height;
    }
  }

  /// Rimette vertice e aperture dove erano prima.
  void annulla() {
    final vertice = _verticeDi(tratto, primo);
    vertice.x = _xPrima;
    vertice.y = _yPrima;
    for (final voce in _aperture) {
      voce.apertura
        ..x1 = voce.x1
        ..y1 = voce.y1
        ..x2 = voce.x2
        ..y2 = voce.y2;
    }
  }
}
