import 'dart:ui';

import 'dati_lavagna.dart';

/// Punto della lavagna trasformato in pixel dentro il riquadro.
Offset puntoInPixel(PuntoLavagna punto, Size area) {
  return Offset(punto.x * area.width, punto.y * area.height);
}

/// Risultato della ricerca del punto più vicino su un segmento.
class ProiezioneSegmento {
  const ProiezioneSegmento({
    required this.t,
    required this.punto,
    required this.distanza,
  });

  /// 0 è l'inizio del segmento, 1 è la fine.
  final double t;
  final Offset punto;
  final double distanza;
}

/// Trova il punto del segmento AB più vicino a P.
ProiezioneSegmento proiettaSuSegmento(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lunghezza2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lunghezza2 == 0) {
    return ProiezioneSegmento(t: 0, punto: a, distanza: (p - a).distance);
  }

  var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lunghezza2;
  t = t.clamp(0.0, 1.0);
  final punto = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return ProiezioneSegmento(
    t: t,
    punto: punto,
    distanza: (p - punto).distance,
  );
}

/// Linea trovata sotto il dito, con il punto esatto del taglio.
class ColpoLinea {
  const ColpoLinea({
    required this.indiceTratto,
    required this.indiceSegmento,
    required this.punto,
    required this.distanza,
  });

  final int indiceTratto;
  final int indiceSegmento;
  final Offset punto;
  final double distanza;
}

/// Cerca la linea più vicina al tocco.
ColpoLinea? lineaPiuVicina({
  required List<TrattoLavagna> tratti,
  required Offset tocco,
  required Size area,
  required double soglia,
}) {
  ColpoLinea? migliore;

  for (var indiceTratto = 0; indiceTratto < tratti.length; indiceTratto++) {
    final tratto = tratti[indiceTratto];
    if (tratto.punti.length < 2) continue;
    // Sul muro si può toccare anche il bordo, non solo il centro.
    // Il bordo segue lo zoom, quindi la metà spessore non si divide per la scala.
    final sogliaTratto = soglia + spessoreTratto(tratto.tipo) / 2;

    for (var i = 0; i < tratto.punti.length - 1; i++) {
      final proiezione = proiettaSuSegmento(
        tocco,
        puntoInPixel(tratto.punti[i], area),
        puntoInPixel(tratto.punti[i + 1], area),
      );
      if (proiezione.distanza > sogliaTratto) continue;
      if (migliore == null || proiezione.distanza < migliore.distanza) {
        migliore = ColpoLinea(
          indiceTratto: indiceTratto,
          indiceSegmento: i,
          punto: proiezione.punto,
          distanza: proiezione.distanza,
        );
      }
    }
  }

  return migliore;
}

/// Divide una linea in due pezzi nel punto toccato.
/// Restituisce null se il tocco è troppo vicino a un'estremità.
List<List<PuntoLavagna>>? spezzaTratto({
  required List<PuntoLavagna> tratto,
  required ColpoLinea colpo,
  required Size area,
  required double margine,
}) {
  if (tratto.length < 2) return null;

  final inizio = puntoInPixel(tratto.first, area);
  final fine = puntoInPixel(tratto.last, area);
  if ((colpo.punto - inizio).distance < margine) return null;
  if ((colpo.punto - fine).distance < margine) return null;

  final taglio = PuntoLavagna(
    x: colpo.punto.dx / area.width,
    y: colpo.punto.dy / area.height,
  );
  final taglioCopia = PuntoLavagna(x: taglio.x, y: taglio.y);

  final prima = <PuntoLavagna>[
    ...tratto.take(colpo.indiceSegmento + 1),
    taglio,
  ];
  final dopo = <PuntoLavagna>[
    taglioCopia,
    ...tratto.skip(colpo.indiceSegmento + 1),
  ];

  if (_lunghezza(prima, area) < margine || _lunghezza(dopo, area) < margine) {
    return null;
  }
  return [prima, dopo];
}

double _lunghezza(List<PuntoLavagna> tratto, Size area) {
  var totale = 0.0;
  for (var i = 0; i < tratto.length - 1; i++) {
    totale +=
        (puntoInPixel(tratto[i + 1], area) - puntoInPixel(tratto[i], area))
            .distance;
  }
  return totale;
}

/// Tiene lo zoom dentro limiti comodi.
double limitaScala(double scala) => scala.clamp(0.4, 6.0);

/// Evita che la lavagna esca tutta dallo schermo.
Offset limitaSpostamento({
  required Offset spostamento,
  required double scala,
  required Size area,
}) {
  const margine = 40.0;
  final larghezza = area.width * scala;
  final altezza = area.height * scala;
  return Offset(
    spostamento.dx.clamp(margine - larghezza, area.width - margine),
    spostamento.dy.clamp(margine - altezza, area.height - margine),
  );
}

/// Zoom centrato su un punto dello schermo, per esempio il centro o le dita.
Offset spostamentoDopoZoom({
  required Offset focale,
  required Offset spostamento,
  required double scalaPrima,
  required double scalaDopo,
}) {
  final tela = (focale - spostamento) / scalaPrima;
  return focale - tela * scalaDopo;
}

/// Tipo di calamita: prima il vertice, poi il punto sulla linea.
enum TipoAggancio { vertice, linea }

/// Punto a cui si aggancia l'inizio o la fine di una linea.
class AggancioLavagna {
  const AggancioLavagna({required this.punto, required this.tipo});

  final Offset punto;
  final TipoAggancio tipo;
}

/// Cerca il vertice o la linea più vicini al dito.
/// Il vertice vince, anche se il dito è vicino pure alla linea.
AggancioLavagna? trovaAggancio({
  required Offset tocco,
  required List<TrattoLavagna> tratti,
  required List<PuntoNumerato> punti,
  required Size area,
  required double sogliaVertice,
  required double sogliaLinea,
}) {
  Offset? vertice;
  var distanzaVertice = sogliaVertice;

  void consideraVertice(Offset candidato) {
    final distanza = (candidato - tocco).distance;
    if (distanza <= distanzaVertice) {
      distanzaVertice = distanza;
      vertice = candidato;
    }
  }

  for (final tratto in tratti) {
    for (final punto in tratto.punti) {
      consideraVertice(puntoInPixel(punto, area));
    }
  }
  for (final punto in punti) {
    consideraVertice(Offset(punto.x * area.width, punto.y * area.height));
  }

  if (vertice != null) {
    return AggancioLavagna(punto: vertice!, tipo: TipoAggancio.vertice);
  }

  final linea = lineaPiuVicina(
    tratti: tratti,
    tocco: tocco,
    area: area,
    soglia: sogliaLinea,
  );
  if (linea == null) return null;
  return AggancioLavagna(punto: linea.punto, tipo: TipoAggancio.linea);
}

/// Con ORTHO la linea resta orizzontale o verticale.
/// Vince la direzione in cui il dito si è spostato di più sullo schermo.
PuntoLavagna puntoOrtho({
  required PuntoLavagna inizio,
  required PuntoLavagna fine,
  required Size area,
}) {
  final a = puntoInPixel(inizio, area);
  final b = puntoInPixel(fine, area);
  if ((b.dx - a.dx).abs() >= (b.dy - a.dy).abs()) {
    return PuntoLavagna(x: fine.x, y: inizio.y);
  }
  return PuntoLavagna(x: inizio.x, y: fine.y);
}

/// Due punti sono in ortho se hanno la stessa x oppure la stessa y.
bool sonoOrtho(PuntoLavagna a, PuntoLavagna b, Size area) {
  final pa = puntoInPixel(a, area);
  final pb = puntoInPixel(b, area);
  return (pa.dx - pb.dx).abs() < 0.8 || (pa.dy - pb.dy).abs() < 0.8;
}

/// Trasforma un punto in pixel nel formato salvato della lavagna.
PuntoLavagna puntoDaPixel(Offset punto, Size area) {
  return PuntoLavagna(
    x: (punto.dx / area.width).clamp(0.0, 1.0),
    y: (punto.dy / area.height).clamp(0.0, 1.0),
  );
}
