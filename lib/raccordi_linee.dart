import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';

/// Due estremità più vicine di così contano come lo stesso punto.
const double _tolleranza = 3;

/// Un pezzo di linea, già allungato o accorciato verso le vicine.
class SegmentoLinea {
  const SegmentoLinea({
    required this.a,
    required this.b,
    required this.evidenziato,
  });

  final Offset a;
  final Offset b;
  final bool evidenziato;
}

class _Segmento {
  _Segmento({
    required this.inizio,
    required this.fine,
    required this.evidenziato,
  });

  Offset inizio;
  Offset fine;
  final bool evidenziato;

  double get lunghezza => (fine - inizio).distance;

  Offset get direzione {
    final d = fine - inizio;
    final lunga = d.distance;
    if (lunga == 0) return Offset.zero;
    return d / lunga;
  }

  Offset estremo(bool dallInizio) => dallInizio ? inizio : fine;

  void metti(bool dallInizio, Offset punto) {
    if (dallInizio) {
      inizio = punto;
    } else {
      fine = punto;
    }
  }

  /// Direzione che esce dalla linea in quella estremità.
  Offset versoFuori(bool dallInizio) => dallInizio ? -direzione : direzione;
}

class _Capo {
  const _Capo({required this.linea, required this.inizio});

  final int linea;
  final bool inizio;
}

/// Linee raccordate: se due tratti si toccano o quasi, l'angolo si chiude.
/// Cambia solo il disegno, non i dati salvati.
List<SegmentoLinea> lineeRaccordate({
  required List<TrattoLavagna> tratti,
  required Size area,
  int? evidenziato,
  Set<int> evidenziati = const {},
  List<PuntoLavagna>? inCorso,
  TipoTratto tipoInCorso = TipoTratto.linea,
  double portataMinima = 0,
}) {
  final segmenti = <({Offset inizio, Offset fine, bool evidenziato})>[];

  void aggiungi(TrattoLavagna tratto, bool acceso) {
    if (tratto.tipo != TipoTratto.linea || tratto.punti.length < 2) return;
    for (var i = 0; i < tratto.punti.length - 1; i++) {
      final a = Offset(
        tratto.punti[i].x * area.width,
        tratto.punti[i].y * area.height,
      );
      final b = Offset(
        tratto.punti[i + 1].x * area.width,
        tratto.punti[i + 1].y * area.height,
      );
      if ((b - a).distance < 0.5) continue;
      segmenti.add((inizio: a, fine: b, evidenziato: acceso));
    }
  }

  for (var i = 0; i < tratti.length; i++) {
    aggiungi(tratti[i], i == evidenziato || evidenziati.contains(i));
  }
  if (inCorso != null && tipoInCorso == TipoTratto.linea) {
    aggiungi(TrattoLavagna(punti: inCorso, tipo: TipoTratto.linea), false);
  }

  return raccordaSegmentiLinea(segmenti, portataMinima: portataMinima);
}

/// Stesso raccordo, ma con punti già pronti.
/// Serve al PDF, dove le coordinate non sono quelle dello schermo.
List<SegmentoLinea> raccordaSegmentiLinea(
  List<({Offset inizio, Offset fine, bool evidenziato})> originali, {
  double portataMinima = 0,
}) {
  final linee = [
    for (final segmento in originali)
      _Segmento(
        inizio: segmento.inizio,
        fine: segmento.fine,
        evidenziato: segmento.evidenziato,
      ),
  ];
  final portata = math.max(_tolleranza, portataMinima);

  _unisciPunteVicine(linee, portata);
  _accostaAgliIncroci(linee, portata);

  return [
    for (final linea in linee)
      SegmentoLinea(
        a: linea.inizio,
        b: linea.fine,
        evidenziato: linea.evidenziato,
      ),
  ];
}

/// Le punte quasi nello stesso posto diventano un solo punto.
void _unisciPunteVicine(List<_Segmento> linee, double portata) {
  final capi = <_Capo>[
    for (var i = 0; i < linee.length; i++) ...[
      _Capo(linea: i, inizio: true),
      _Capo(linea: i, inizio: false),
    ],
  ];
  final usato = List<bool>.filled(capi.length, false);

  Offset puntoDi(_Capo capo) => linee[capo.linea].estremo(capo.inizio);

  for (var i = 0; i < capi.length; i++) {
    if (usato[i]) continue;
    usato[i] = true;
    final gruppo = [capi[i]];
    for (var j = i + 1; j < capi.length; j++) {
      if (usato[j]) continue;
      if ((puntoDi(capi[j]) - puntoDi(capi[i])).distance > portata) continue;
      gruppo.add(capi[j]);
      usato[j] = true;
    }
    if (gruppo.length < 2) continue;

    var x = 0.0;
    var y = 0.0;
    for (final capo in gruppo) {
      final punto = puntoDi(capo);
      x += punto.dx;
      y += punto.dy;
    }
    final unione = Offset(x / gruppo.length, y / gruppo.length);
    for (final capo in gruppo) {
      linee[capo.linea].metti(capo.inizio, unione);
    }
  }
}

/// Se una punta arriva vicino a un'altra linea, si ferma sull'incrocio.
void _accostaAgliIncroci(List<_Segmento> linee, double portata) {
  for (var i = 0; i < linee.length; i++) {
    for (final inizio in const [true, false]) {
      final linea = linee[i];
      final punto = linea.estremo(inizio);
      if (_puntaGiaUnita(linee, i, punto, portata)) continue;

      final altroCapo = linea.estremo(!inizio);
      final fuori = linea.versoFuori(inizio);
      var migliore = double.infinity;
      Offset? scelto;

      for (var j = 0; j < linee.length; j++) {
        if (j == i) continue;
        final ospite = linee[j];
        if (_croce(linea.direzione, ospite.direzione).abs() < 0.2) continue;
        final incrocio = _interseca(
          punto,
          linea.direzione,
          ospite.inizio,
          ospite.direzione,
        );
        if (incrocio == null) continue;

        final distanza = (incrocio - punto).distance;
        if (distanza >= migliore || distanza > portata) continue;

        final lungoOspite = _scalare(incrocio - ospite.inizio, ospite.direzione);
        if (lungoOspite < -portata ||
            lungoOspite > ospite.lunghezza + portata) {
          continue;
        }
        // La linea non deve sparire o girarsi dall'altra parte.
        if (_scalare(incrocio - altroCapo, fuori) < 1) continue;

        migliore = distanza;
        scelto = incrocio;
      }

      if (scelto != null) linea.metti(inizio, scelto);
    }
  }
}

bool _puntaGiaUnita(
  List<_Segmento> linee,
  int indice,
  Offset punto,
  double portata,
) {
  for (var j = 0; j < linee.length; j++) {
    if (j == indice) continue;
    if ((linee[j].inizio - punto).distance <= portata) return true;
    if ((linee[j].fine - punto).distance <= portata) return true;
  }
  return false;
}

double _scalare(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

double _croce(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

Offset? _interseca(Offset p, Offset d, Offset q, Offset e) {
  final den = _croce(d, e);
  if (den.abs() < 1e-9) return null;
  final t = _croce(q - p, e) / den;
  return p + d * t;
}
