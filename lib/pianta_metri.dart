import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';
import 'raccordi_muri.dart';

/// Un muro già messo in metri, con lo spessore vero.
class MuroMetri {
  const MuroMetri({
    required this.punti,
    required this.spessore,
    required this.tipo,
  });

  final List<Offset> punti;
  final double spessore;
  final TipoTratto tipo;
}

/// Una linea già messa in metri.
class LineaMetri {
  const LineaMetri({required this.punti});

  final List<Offset> punti;
}

/// Un'apertura già messa in metri.
class AperturaMetri {
  const AperturaMetri({
    required this.inizio,
    required this.fine,
    required this.spessore,
    required this.sigla,
  });

  final Offset inizio;
  final Offset fine;
  final double spessore;
  final String sigla;
}

/// Un testo già messo in metri.
class TestoMetri {
  const TestoMetri({required this.testo, required this.punto});

  final String testo;
  final Offset punto;
}

/// Una misura da scrivere vicino ai due punti.
class MisuraMetri {
  const MisuraMetri({
    required this.inizio,
    required this.fine,
    required this.testo,
  });

  final Offset inizio;
  final Offset fine;
  final String testo;
}

/// Pianta in metri, pronta per il DXF.
/// L'asse Y va in su, come nei programmi CAD.
class PiantaMetri {
  const PiantaMetri({
    required this.punti,
    required this.muri,
    required this.linee,
    required this.aperture,
    required this.testi,
    required this.misure,
    required this.avvisi,
  });

  final Map<int, Offset> punti;
  final List<MuroMetri> muri;
  final List<LineaMetri> linee;
  final List<AperturaMetri> aperture;
  final List<TestoMetri> testi;
  final List<MisuraMetri> misure;
  final List<String> avvisi;
}

/// Risultato della ricostruzione: o la pianta, o il motivo per cui non si può fare.
class EsitoPianta {
  const EsitoPianta.ok(this.pianta) : errore = null;
  const EsitoPianta.errore(this.errore) : pianta = null;

  final PiantaMetri? pianta;
  final String? errore;
}

class _Vincolo {
  const _Vincolo({required this.a, required this.b, required this.metri});

  final int a;
  final int b;
  final double metri;
}

/// Un pezzo di muro sullo schizzo, in pixel.
class _MuroPixel {
  _MuroPixel({
    required this.tratto,
    required this.inizio,
    required this.fine,
    required this.spessoreMetri,
    required this.spessoreSchizzo,
    required this.tipo,
  });

  final int tratto;
  Offset inizio;
  Offset fine;
  final double spessoreMetri;
  final double spessoreSchizzo;
  final TipoTratto tipo;

  Offset get centro => Offset((inizio.dx + fine.dx) / 2, (inizio.dy + fine.dy) / 2);

  double get lunghezza => (fine - inizio).distance;
}

/// Dice se nella tabella c'è almeno una misura in diagonale.
/// Una diagonale non segue i muri: attraversa la stanza.
bool ciSonoDiagonali({
  required DatiLavagna dati,
  required Size area,
}) {
  final foglio = foglioLavagna(dati) ?? (area.isEmpty ? const Size(1, 1) : area);
  final schizzo = _puntiSchizzo(dati, foglio);
  final muri = _muriPixel(dati, foglio);
  if (muri.isEmpty) return false;

  for (final vincolo in _vincoli(dati, schizzo)) {
    if (!_misuraSegueMuri(schizzo[vincolo.a]!, schizzo[vincolo.b]!, muri)) {
      return true;
    }
  }
  return false;
}

/// Ricostruisce la pianta in metri.
/// Lo schizzo dice la forma. Le misure dicono le lunghezze vere,
/// da vertice interno a vertice interno.
/// [tuttiOrtogonali] mette tutti i muri solo orizzontali o verticali.
EsitoPianta ricostruisciPianta({
  required DatiLavagna dati,
  required Size area,
  bool tuttiOrtogonali = false,
}) {
  if (dati.tratti.isEmpty && dati.punti.isEmpty) {
    return const EsitoPianta.errore('Non c\'è niente da esportare.');
  }

  final foglio = foglioLavagna(dati) ?? (area.isEmpty ? const Size(1, 1) : area);
  final schizzo = _puntiSchizzo(dati, foglio);
  final vincoli = _vincoli(dati, schizzo);

  if (vincoli.isEmpty) {
    return const EsitoPianta.errore(
      'Per il DXF serve almeno una misura tra due punti.',
    );
  }

  final muriPixel = _muriPixel(dati, foglio);
  final diagonali = <int>{};
  for (final vincolo in vincoli) {
    if (muriPixel.isEmpty) break;
    if (!_misuraSegueMuri(schizzo[vincolo.a]!, schizzo[vincolo.b]!, muriPixel)) {
      diagonali.add(vincolo.a);
      diagonali.add(vincolo.b);
    }
  }

  // Senza diagonali si può confermare l'ortogonale su tutti i muri.
  // Se qualche diagonale c'è, restano dritti i muri i cui punti non ne hanno.
  final muriOrtogonali = <int>{
    for (var i = 0; i < muriPixel.length; i++)
      if (tuttiOrtogonali ||
          (diagonali.isNotEmpty &&
              !_muroHaPuntiConDiagonale(muriPixel[i], schizzo, diagonali)))
        i,
  };
  if (muriOrtogonali.isNotEmpty) {
    _rendiOrtogonali(muriPixel, muriOrtogonali);
  }

  final centroide = _centroide(schizzo);
  final verticiDisegno = _verticiDisegno(
    dati: dati,
    muri: muriPixel,
    foglio: foglio,
  );
  final interni = <int, Offset>{
    for (final voce in schizzo.entries)
      voce.key: _puntoInterno(
        voce.value,
        muriPixel,
        centroide,
        verticiDisegno,
      ),
  };

  final scala = _scalaMedia(interni, vincoli);
  if (scala == null) {
    return const EsitoPianta.errore(
      'Le misure non bastano per mettere il disegno in metri.',
    );
  }

  // Prima si passa dallo schizzo ai metri, con Y in su come nel CAD.
  final guida = <int, Offset>{
    for (final voce in interni.entries)
      voce.key: _inCad(voce.value, scala),
  };

  final avvisi = <String>[];
  final punti = _posizionaPunti(guida, vincoli, avvisi);
  _sistemaMisure(punti, vincoli);
  // Dopo le misure i muri in ortogonale devono tornare dritti.
  if (muriOrtogonali.isNotEmpty) {
    _allineaOrtogonali(
      punti: punti,
      guida: guida,
      vincoli: vincoli,
      schizzo: schizzo,
      muri: muriPixel,
      quali: muriOrtogonali,
    );
  }

  // I gruppi di misure staccati, e i punti senza misura, tornano sui muri già ricostruiti.
  _agganciaGruppiAiMuri(
    punti: punti,
    schizzo: schizzo,
    muri: muriPixel,
    vincoli: vincoli,
    scala: scala,
  );
  // I due punti ai lati di un muro interno restano distanti quanto lo spessore vero.
  _separaPuntiDelGiunto(
    punti: punti,
    schizzo: schizzo,
    muri: muriPixel,
    vincoli: vincoli,
  );

  // Dai vertici interni si torna al centro del muro, con lo spessore vero.
  // Il punto numerato resta sullo spigolo, non sul centro.
  final centri = <int, Offset>{
    for (final voce in schizzo.entries)
      voce.key: _centroDalVertice(
        punto: punti[voce.key] ?? guida[voce.key]!,
        schizzoPunto: interni[voce.key]!,
        muri: muriPixel,
        centroide: centroide,
      ),
  };
  Offset mappaCentro(Offset schizzoPixel) {
    return _mappaPunto(
      punto: _inCad(schizzoPixel, scala),
      guida: {
        for (final voce in schizzo.entries) voce.key: _inCad(voce.value, scala),
      },
      punti: centri,
      soglia: 12 * scala,
    );
  }

  Offset mappaLavagna(double x, double y) {
    return mappaCentro(Offset(x * foglio.width, y * foglio.height));
  }

  final muri = <MuroMetri>[];
  final linee = <LineaMetri>[];
  final muriDritti = <bool>[];
  final muriOrizzontali = <bool>[];
  final estremiSchizzo = <List<Offset>>[];
  for (var indiceTratto = 0; indiceTratto < dati.tratti.length; indiceTratto++) {
    final tratto = dati.tratti[indiceTratto];
    if (tratto.punti.length < 2) continue;
    if (tratto.tipo == TipoTratto.linea) {
      linee.add(
        LineaMetri(
          punti: [
            for (final punto in tratto.punti) mappaLavagna(punto.x, punto.y),
          ],
        ),
      );
      continue;
    }

    final pezzi = [
      for (final muro in muriPixel)
        if (muro.tratto == indiceTratto) muro,
    ];
    if (pezzi.isEmpty) continue;
    final vertici = <Offset>[
      pezzi.first.inizio,
      for (final pezzo in pezzi) pezzo.fine,
    ];
    final dritto = pezzi.every(
      (pezzo) => muriOrtogonali.contains(muriPixel.indexOf(pezzo)),
    );
    final orizzontale = _muroOrizzontale(pezzi.first);
    muri.add(
      MuroMetri(
        punti: [
          for (var i = 0; i < vertici.length; i++)
            _centroDelVertice(
              vertice: vertici[i],
              muro: pezzi[i == 0 ? 0 : i - 1],
              schizzo: schizzo,
              centri: centri,
              mappaCentro: mappaCentro,
            ),
        ],
        tipo: tratto.tipo,
        spessore: pezzi.first.spessoreMetri,
      ),
    );
    muriDritti.add(dritto);
    muriOrizzontali.add(orizzontale);
    estremiSchizzo.add([vertici.first, vertici.last]);
    if (dritto) {
      _raddrizzaMuro(muri.last, orizzontale: orizzontale);
    }
  }

  _unisciMuriVicini(
    muri: muri,
    estremiSchizzo: estremiSchizzo,
    orizzontali: muriOrizzontali,
  );
  _allineaCateneMuri(
    muri: muri,
    estremiSchizzo: estremiSchizzo,
    orizzontali: muriOrizzontali,
  );
  _unisciMuriVicini(
    muri: muri,
    estremiSchizzo: estremiSchizzo,
    orizzontali: muriOrizzontali,
  );

  final aperture = <AperturaMetri>[];
  for (var i = 0; i < dati.aperture.length; i++) {
    final apertura = dati.aperture[i];
    var inizio = mappaLavagna(apertura.x1, apertura.y1);
    var fine = mappaLavagna(apertura.x2, apertura.y2);
    final muro = _muroPiuVicino(muri, inizio, fine);
    final largo = leggiSpessoreMetri(apertura.larghezza);
    if (largo != null && (fine - inizio).distance > 0.001) {
      final centro = Offset(
        (inizio.dx + fine.dx) / 2,
        (inizio.dy + fine.dy) / 2,
      );
      final verso = (fine - inizio) / (fine - inizio).distance;
      inizio = centro - verso * (largo / 2);
      fine = centro + verso * (largo / 2);
    }
    // L'apertura sta dentro il muro, sul suo asse.
    if (muro != null) {
      final posata = _posaAperturaSulMuro(
        inizio: inizio,
        fine: fine,
        muro: muro,
      );
      inizio = posata.inizio;
      fine = posata.fine;
    }
    aperture.add(
      AperturaMetri(
        inizio: inizio,
        fine: fine,
        spessore: muro?.spessore ?? 0.10,
        sigla: siglaApertura(dati.aperture, i),
      ),
    );
  }

  return EsitoPianta.ok(
    PiantaMetri(
      punti: punti,
      muri: muri,
      linee: linee,
      aperture: aperture,
      testi: [
        for (final testo in dati.testi)
          TestoMetri(
            testo: testo.testo,
            punto: mappaLavagna(testo.x, testo.y),
          ),
      ],
      misure: [
        for (final vincolo in vincoli)
          if (punti[vincolo.a] != null && punti[vincolo.b] != null)
            MisuraMetri(
              inizio: punti[vincolo.a]!,
              fine: punti[vincolo.b]!,
              testo: testoSpessoreMetri(vincolo.metri),
            ),
      ],
      avvisi: avvisi,
    ),
  );
}

Map<int, Offset> _puntiSchizzo(DatiLavagna dati, Size foglio) {
  return <int, Offset>{
    for (final punto in dati.punti)
      punto.numero: Offset(punto.x * foglio.width, punto.y * foglio.height),
  };
}

List<_Vincolo> _vincoli(DatiLavagna dati, Map<int, Offset> schizzo) {
  final vincoli = <_Vincolo>[];
  for (final misura in dati.misure) {
    final a = int.tryParse(misura.punto.trim());
    final b = int.tryParse(misura.altroPunto.trim());
    final metri = leggiSpessoreMetri(misura.distanza);
    if (a == null || b == null || metri == null) continue;
    if (!schizzo.containsKey(a) || !schizzo.containsKey(b) || a == b) continue;
    vincoli.add(_Vincolo(a: a, b: b, metri: metri));
  }
  return vincoli;
}

List<_MuroPixel> _muriPixel(DatiLavagna dati, Size foglio) {
  final muri = <_MuroPixel>[];
  for (var indice = 0; indice < dati.tratti.length; indice++) {
    final tratto = dati.tratti[indice];
    if (tratto.tipo == TipoTratto.linea || tratto.punti.length < 2) continue;
    final spessore = tratto.spessoreMetri ?? spessoreMetriPredefinito(tratto.tipo);
    for (var i = 0; i < tratto.punti.length - 1; i++) {
      muri.add(
        _MuroPixel(
          tratto: indice,
          inizio: Offset(
            tratto.punti[i].x * foglio.width,
            tratto.punti[i].y * foglio.height,
          ),
          fine: Offset(
            tratto.punti[i + 1].x * foglio.width,
            tratto.punti[i + 1].y * foglio.height,
          ),
          spessoreMetri: spessore,
          spessoreSchizzo: spessoreTratto(tratto.tipo),
          tipo: tratto.tipo,
        ),
      );
    }
  }
  return muri;
}

Offset _inCad(Offset pixel, double scala) {
  return Offset(pixel.dx * scala, -pixel.dy * scala);
}

Offset _centroide(Map<int, Offset> punti) {
  if (punti.isEmpty) return Offset.zero;
  var x = 0.0;
  var y = 0.0;
  for (final punto in punti.values) {
    x += punto.dx;
    y += punto.dy;
  }
  return Offset(x / punti.length, y / punti.length);
}

/// Quanto lontano dal muro un punto conta ancora come "sul muro".
/// I punti del rilievo spesso non stanno proprio sul centro.
double _sogliaVicinoMuro(_MuroPixel muro) {
  return math.max(48.0, muro.spessoreSchizzo * 2.5);
}

/// La misura segue i muri se ogni pezzo resta vicino a un muro.
bool _misuraSegueMuri(Offset a, Offset b, List<_MuroPixel> muri) {
  const passi = 10;
  for (var i = 0; i <= passi; i++) {
    final t = i / passi;
    final punto = Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);
    var vicino = false;
    for (final muro in muri) {
      if (proiettaSuSegmento(punto, muro.inizio, muro.fine).distanza <=
          _sogliaVicinoMuro(muro)) {
        vicino = true;
        break;
      }
    }
    if (!vicino) return false;
  }
  return true;
}

bool _muroHaPuntiConDiagonale(
  _MuroPixel muro,
  Map<int, Offset> punti,
  Set<int> diagonali,
) {
  for (final numero in diagonali) {
    final punto = punti[numero];
    if (punto == null) continue;
    if (proiettaSuSegmento(punto, muro.inizio, muro.fine).distanza <=
        _sogliaVicinoMuro(muro)) {
      return true;
    }
  }
  return false;
}

/// Mette orizzontali o verticali i muri scelti, e tiene uniti gli angoli.
void _rendiOrtogonali(
  List<_MuroPixel> muri,
  Set<int> quali,
) {
  final gruppi = _gruppiEstremi(muri);
  for (var giro = 0; giro < 10; giro++) {
    for (final i in quali) {
      final muro = muri[i];
      final delta = muro.fine - muro.inizio;
      if (delta.dx.abs() >= delta.dy.abs()) {
        final y = (muro.inizio.dy + muro.fine.dy) / 2;
        muro.inizio = Offset(muro.inizio.dx, y);
        muro.fine = Offset(muro.fine.dx, y);
      } else {
        final x = (muro.inizio.dx + muro.fine.dx) / 2;
        muro.inizio = Offset(x, muro.inizio.dy);
        muro.fine = Offset(x, muro.fine.dy);
      }
    }
    for (final gruppo in gruppi) {
      var x = 0.0;
      var y = 0.0;
      for (final estremo in gruppo) {
        final punto = estremo.inizio ? muri[estremo.muro].inizio : muri[estremo.muro].fine;
        x += punto.dx;
        y += punto.dy;
      }
      final medio = Offset(x / gruppo.length, y / gruppo.length);
      for (final estremo in gruppo) {
        if (estremo.inizio) {
          muri[estremo.muro].inizio = medio;
        } else {
          muri[estremo.muro].fine = medio;
        }
      }
    }
  }

}

class _EstremoMuro {
  const _EstremoMuro({required this.muro, required this.inizio});

  final int muro;
  final bool inizio;
}

List<List<_EstremoMuro>> _gruppiEstremi(List<_MuroPixel> muri) {
  final estremi = <_EstremoMuro>[
    for (var i = 0; i < muri.length; i++) ...[
      _EstremoMuro(muro: i, inizio: true),
      _EstremoMuro(muro: i, inizio: false),
    ],
  ];
  Offset puntoDi(_EstremoMuro estremo) =>
      estremo.inizio ? muri[estremo.muro].inizio : muri[estremo.muro].fine;

  final usato = List<bool>.filled(estremi.length, false);
  final gruppi = <List<_EstremoMuro>>[];
  for (var i = 0; i < estremi.length; i++) {
    if (usato[i]) continue;
    usato[i] = true;
    final gruppo = [estremi[i]];
    for (var j = i + 1; j < estremi.length; j++) {
      if (usato[j]) continue;
      if ((puntoDi(estremi[j]) - puntoDi(estremi[i])).distance <= 8) {
        gruppo.add(estremi[j]);
        usato[j] = true;
      }
    }
    gruppi.add(gruppo);
  }
  return gruppi;
}

/// Vertici veri del disegno: spigoli dei muri e angoli delle aperture.
List<Offset> _verticiDisegno({
  required DatiLavagna dati,
  required List<_MuroPixel> muri,
  required Size foglio,
}) {
  if (foglio.width <= 0 || foglio.height <= 0) return const [];

  final tratti = <TrattoLavagna>[
    for (final muro in muri)
      TrattoLavagna(
        tipo: muro.tipo,
        punti: [
          PuntoLavagna(
            x: muro.inizio.dx / foglio.width,
            y: muro.inizio.dy / foglio.height,
          ),
          PuntoLavagna(
            x: muro.fine.dx / foglio.width,
            y: muro.fine.dy / foglio.height,
          ),
        ],
      ),
  ];
  final visti = <String>{};
  final vertici = <Offset>[];
  void aggiungi(Offset punto) {
    final chiave =
        '${punto.dx.toStringAsFixed(1)}:${punto.dy.toStringAsFixed(1)}';
    if (visti.add(chiave)) vertici.add(punto);
  }

  for (final pezzo in contornoMuri(tratti: tratti, area: foglio)) {
    aggiungi(pezzo.a);
    aggiungi(pezzo.b);
  }
  for (final apertura in dati.aperture) {
    final inizio = Offset(apertura.x1 * foglio.width, apertura.y1 * foglio.height);
    final fine = Offset(apertura.x2 * foglio.width, apertura.y2 * foglio.height);
    final direzione = fine - inizio;
    final lunghezza = direzione.distance;
    if (lunghezza == 0) continue;
    final normale =
        Offset(-direzione.dy, direzione.dx) / lunghezza * (apertura.spessore / 2);
    aggiungi(inizio + normale);
    aggiungi(fine + normale);
    aggiungi(fine - normale);
    aggiungi(inizio - normale);
  }
  return vertici;
}

Offset? _verticeDisegnoVicino(Offset punto, List<Offset> vertici) {
  Offset? migliore;
  var distanza = 2.5;
  for (final vertice in vertici) {
    final d = (vertice - punto).distance;
    if (d < distanza) {
      distanza = d;
      migliore = vertice;
    }
  }
  return migliore;
}

/// Porta il punto sullo spigolo interno, oppure sulla faccia interna del muro.
Offset _puntoInterno(
  Offset punto,
  List<_MuroPixel> muri,
  Offset centroide,
  List<Offset> verticiDisegno,
) {
  if (muri.isEmpty) return punto;

  // Se il punto è già sullo spigolo vero, resta lì.
  final sulDisegno = _verticeDisegnoVicino(punto, verticiDisegno);
  if (sulDisegno != null) return sulDisegno;

  // Vicino a un incrocio lo spigolo giusto è l'angolo interno, non un solo muro.
  final angoloVicino = _angoloInternoVicino(punto, muri, centroide);
  if (angoloVicino != null) return angoloVicino;

  _MuroPixel? vicino;
  var distanza = double.infinity;
  Offset? angolo;
  var distanzaAngolo = 2.0;
  for (final muro in muri) {
    for (final estremo in [muro.inizio, muro.fine]) {
      final d = (estremo - punto).distance;
      if (d < distanzaAngolo) {
        distanzaAngolo = d;
        angolo = estremo;
      }
    }
    final sopra = proiettaSuSegmento(punto, muro.inizio, muro.fine);
    if (sopra.distanza < distanza) {
      distanza = sopra.distanza;
      vicino = muro;
    }
  }

  if (angolo != null) {
    return _angoloInterno(angolo, muri, centroide, punto) ?? punto;
  }
  if (vicino == null || distanza > math.max(22.0, vicino.spessoreSchizzo)) {
    return punto;
  }
  final sopra = proiettaSuSegmento(punto, vicino.inizio, vicino.fine);
  final interno = _normaleVersoIlPunto(vicino, punto, centroide);
  return sopra.punto + interno * (vicino.spessoreSchizzo / 2);
}

Offset? _angoloInterno(
  Offset angolo,
  List<_MuroPixel> muri,
  Offset centroide,
  Offset punto,
) {
  final vicini = [
    for (final muro in muri)
      if ((muro.inizio - angolo).distance <= 8 || (muro.fine - angolo).distance <= 8)
        muro,
  ];
  if (vicini.isEmpty) return null;

  if (vicini.length == 1) {
    final muro = vicini.first;
    final interno = _normaleVersoIlPunto(muro, punto, centroide);
    return angolo + interno * (muro.spessoreSchizzo / 2);
  }

  // Due o più muri: lo spigolo interno è l'incrocio delle facce interne.
  Offset? migliore;
  var distanzaMigliore = double.infinity;
  for (var i = 0; i < vicini.length; i++) {
    for (var j = i + 1; j < vicini.length; j++) {
      final a = vicini[i];
      final b = vicini[j];
      final na = _normaleVersoIlPunto(a, punto, centroide);
      final nb = _normaleVersoIlPunto(b, punto, centroide);
      final da = a.fine - a.inizio;
      final db = b.fine - b.inizio;
      if (da.distance < 0.001 || db.distance < 0.001) continue;
      final incrocio = _intersecaRette(
        angolo + na * (a.spessoreSchizzo / 2),
        da,
        angolo + nb * (b.spessoreSchizzo / 2),
        db,
      );
      if (incrocio == null) continue;
      final distanza = (incrocio - punto).distance;
      if (distanza < distanzaMigliore) {
        distanzaMigliore = distanza;
        migliore = incrocio;
      }
    }
  }
  return migliore;
}

Offset _normaleInterna(_MuroPixel muro, Offset centroide) {
  final delta = muro.fine - muro.inizio;
  final lunga = delta.distance;
  if (lunga < 0.001) return const Offset(0, 1);
  final sinistra = Offset(-delta.dy / lunga, delta.dx / lunga);
  final versoCentro = centroide - muro.centro;
  if (versoCentro.dx * sinistra.dx + versoCentro.dy * sinistra.dy >= 0) {
    return sinistra;
  }
  return -sinistra;
}

/// Se il punto è già da un lato del muro, tiene quel lato.
Offset _normaleVersoIlPunto(_MuroPixel muro, Offset punto, Offset centroide) {
  final sopra = proiettaSuSegmento(punto, muro.inizio, muro.fine);
  final lato = punto - sopra.punto;
  if (lato.distance > 2) return lato / lato.distance;
  return _normaleInterna(muro, centroide);
}

Offset? _intersecaRette(Offset p1, Offset d1, Offset p2, Offset d2) {
  final croce = d1.dx * d2.dy - d1.dy * d2.dx;
  if (croce.abs() < 0.000001) return null;
  final q = p2 - p1;
  final t = (q.dx * d2.dy - q.dy * d2.dx) / croce;
  return p1 + d1 * t;
}

/// Se il punto è vicino a un incrocio, torna lo spigolo interno.
Offset? _angoloInternoVicino(
  Offset punto,
  List<_MuroPixel> muri,
  Offset centroide,
) {
  Offset? migliore;
  var distanzaMigliore = 28.0;
  for (final muro in muri) {
    for (final estremo in [muro.inizio, muro.fine]) {
      final vicini = [
        for (final altro in muri)
          if ((altro.inizio - estremo).distance <= 8 ||
              (altro.fine - estremo).distance <= 8)
            altro,
      ];
      if (vicini.length < 2) continue;
      if ((estremo - punto).distance > 28) continue;
      final angolo = _angoloInterno(estremo, muri, centroide, punto);
      if (angolo == null) continue;
      final distanza = (angolo - punto).distance;
      if (distanza < distanzaMigliore) {
        distanzaMigliore = distanza;
        migliore = angolo;
      }
    }
  }
  return migliore;
}

/// Dal punto sul vertice ricava il centro del muro, con lo spessore vero.
Offset _centroDalVertice({
  required Offset punto,
  required Offset schizzoPunto,
  required List<_MuroPixel> muri,
  required Offset centroide,
}) {
  if (muri.isEmpty) return punto;

  _MuroPixel? orizzontale;
  _MuroPixel? verticale;
  var distanzaOrizzontale = double.infinity;
  var distanzaVerticale = double.infinity;
  for (final muro in muri) {
    final distanza = proiettaSuSegmento(
      schizzoPunto,
      muro.inizio,
      muro.fine,
    ).distanza;
    if (distanza > _sogliaVicinoMuro(muro)) continue;
    if (_muroOrizzontale(muro)) {
      if (distanza < distanzaOrizzontale) {
        distanzaOrizzontale = distanza;
        orizzontale = muro;
      }
    } else if (distanza < distanzaVerticale) {
      distanzaVerticale = distanza;
      verticale = muro;
    }
  }

  var x = punto.dx;
  var y = punto.dy;
  if (orizzontale != null) {
    final sotto = (schizzoPunto.dy - orizzontale.centro.dy).abs() <= 2
        ? centroide.dy >= orizzontale.centro.dy
        : schizzoPunto.dy > orizzontale.centro.dy;
    // Nel CAD la Y va in su: sotto nello schizzo vuol dire Y più piccola.
    y = punto.dy + (sotto ? orizzontale.spessoreMetri / 2 : -orizzontale.spessoreMetri / 2);
  }
  if (verticale != null) {
    final destra = (schizzoPunto.dx - verticale.centro.dx).abs() <= 2
        ? centroide.dx >= verticale.centro.dx
        : schizzoPunto.dx > verticale.centro.dx;
    x = punto.dx + (destra ? -verticale.spessoreMetri / 2 : verticale.spessoreMetri / 2);
  }
  return Offset(x, y);
}

/// Mette l'apertura sull'asse del muro, lunga come la misura.
({Offset inizio, Offset fine}) _posaAperturaSulMuro({
  required Offset inizio,
  required Offset fine,
  required MuroMetri muro,
}) {
  final centro = Offset(
    (inizio.dx + fine.dx) / 2,
    (inizio.dy + fine.dy) / 2,
  );
  Offset? sulMuro;
  Offset? verso;
  var distanzaMigliore = double.infinity;
  for (var i = 0; i < muro.punti.length - 1; i++) {
    final a = muro.punti[i];
    final b = muro.punti[i + 1];
    final sopra = proiettaSuSegmento(centro, a, b);
    if (sopra.distanza < distanzaMigliore && (b - a).distance > 0.001) {
      distanzaMigliore = sopra.distanza;
      sulMuro = sopra.punto;
      verso = (b - a) / (b - a).distance;
    }
  }
  if (sulMuro == null || verso == null) {
    return (inizio: inizio, fine: fine);
  }
  final meta = (fine - inizio).distance / 2;
  return (inizio: sulMuro - verso * meta, fine: sulMuro + verso * meta);
}

Offset _centroDelVertice({
  required Offset vertice,
  required _MuroPixel muro,
  required Map<int, Offset> schizzo,
  required Map<int, Offset> centri,
  required Offset Function(Offset) mappaCentro,
}) {
  int? vicino;
  var distanza = 16.0;
  for (final voce in schizzo.entries) {
    final sulMuro = proiettaSuSegmento(voce.value, muro.inizio, muro.fine);
    if (sulMuro.distanza > _sogliaVicinoMuro(muro)) continue;
    final d = (voce.value - vertice).distance;
    if (d <= distanza) {
      distanza = d;
      vicino = voce.key;
    }
  }
  if (vicino != null && centri[vicino] != null) return centri[vicino]!;
  return mappaCentro(vertice);
}

/// Scala media: quanti metri vale un pezzo dello schizzo.
double? _scalaMedia(Map<int, Offset> schizzo, List<_Vincolo> vincoli) {
  final scale = <double>[];
  for (final vincolo in vincoli) {
    final distanza = (schizzo[vincolo.b]! - schizzo[vincolo.a]!).distance;
    if (distanza < 1) continue;
    scale.add(vincolo.metri / distanza);
  }
  if (scale.isEmpty) return null;
  scale.sort();
  return scale[scale.length ~/ 2];
}

/// Mette i punti numerati usando le misure e la direzione dello schizzo.
Map<int, Offset> _posizionaPunti(
  Map<int, Offset> guida,
  List<_Vincolo> vincoli,
  List<String> avvisi,
) {
  final vicini = <int, List<_Vincolo>>{};
  for (final vincolo in vincoli) {
    vicini.putIfAbsent(vincolo.a, () => []).add(vincolo);
    vicini.putIfAbsent(vincolo.b, () => []).add(vincolo);
  }

  final punti = <int, Offset>{};
  final primo = vincoli.first;
  punti[primo.a] = guida[primo.a]!;
  punti[primo.b] = _puntoLungo(
    da: punti[primo.a]!,
    verso: _versoAsse(guida[primo.b]! - guida[primo.a]!),
    metri: primo.metri,
  );

  var avanzato = true;
  while (avanzato) {
    avanzato = false;
    for (final numero in guida.keys) {
      if (punti.containsKey(numero)) continue;
      final legati = [
        for (final vincolo in vicini[numero] ?? const <_Vincolo>[])
          if (punti.containsKey(vincolo.a == numero ? vincolo.b : vincolo.a))
            vincolo,
      ];
      if (legati.isEmpty) continue;

      if (legati.length == 1) {
        final vincolo = legati.first;
        final altro = vincolo.a == numero ? vincolo.b : vincolo.a;
        punti[numero] = _puntoLungo(
          da: punti[altro]!,
          verso: _versoAsse(guida[numero]! - guida[altro]!),
          metri: vincolo.metri,
        );
      } else {
        punti[numero] = _incrocioMisure(
          numero: numero,
          legati: legati,
          punti: punti,
          guida: guida,
          avvisi: avvisi,
        );
      }
      avanzato = true;
    }
  }

  // I punti senza misure restano dove li mette lo schizzo, già in scala.
  for (final voce in guida.entries) {
    punti.putIfAbsent(voce.key, () => voce.value);
  }
  return punti;
}

Offset _puntoLungo({
  required Offset da,
  required Offset verso,
  required double metri,
}) {
  final lunghezza = verso.distance;
  if (lunghezza < 0.000001) return da + Offset(metri, 0);
  return da + verso / lunghezza * metri;
}

/// Se la direzione è quasi orizzontale o verticale, la raddrizza.
Offset _versoAsse(Offset verso) {
  if (verso.dx.abs() >= verso.dy.abs() * 4) return Offset(verso.dx, 0);
  if (verso.dy.abs() >= verso.dx.abs() * 4) return Offset(0, verso.dy);
  return verso;
}

bool _muroOrizzontale(_MuroPixel muro) {
  return (muro.fine - muro.inizio).dx.abs() >= (muro.fine - muro.inizio).dy.abs();
}

/// Dice se i due punti stanno sullo stesso muro in ortogonale.
bool _misuraSuMuroDritto({
  required Offset a,
  required Offset b,
  required List<_MuroPixel> muri,
  required Set<int> quali,
}) {
  for (final i in quali) {
    final muro = muri[i];
    final soglia = _sogliaVicinoMuro(muro);
    if (proiettaSuSegmento(a, muro.inizio, muro.fine).distanza <= soglia &&
        proiettaSuSegmento(b, muro.inizio, muro.fine).distanza <= soglia) {
      return true;
    }
  }
  return false;
}

/// Rimette in squadra i punti dei muri orizzontali o verticali.
void _allineaOrtogonali({
  required Map<int, Offset> punti,
  required Map<int, Offset> guida,
  required List<_Vincolo> vincoli,
  required Map<int, Offset> schizzo,
  required List<_MuroPixel> muri,
  required Set<int> quali,
}) {
  for (var giro = 0; giro < 16; giro++) {
    for (final vincolo in vincoli) {
      final aSchizzo = schizzo[vincolo.a];
      final bSchizzo = schizzo[vincolo.b];
      final a = punti[vincolo.a];
      final b = punti[vincolo.b];
      if (aSchizzo == null || bSchizzo == null || a == null || b == null) {
        continue;
      }
      if (!_misuraSuMuroDritto(
        a: aSchizzo,
        b: bSchizzo,
        muri: muri,
        quali: quali,
      )) {
        continue;
      }

      final verso = guida[vincolo.b]! - guida[vincolo.a]!;
      if (verso.dx.abs() >= verso.dy.abs()) {
        final y = (a.dy + b.dy) / 2;
        final segno = b.dx >= a.dx ? 1.0 : -1.0;
        final mezzo = (a.dx + b.dx) / 2;
        punti[vincolo.a] = Offset(mezzo - segno * vincolo.metri / 2, y);
        punti[vincolo.b] = Offset(mezzo + segno * vincolo.metri / 2, y);
      } else {
        final x = (a.dx + b.dx) / 2;
        final segno = b.dy >= a.dy ? 1.0 : -1.0;
        final mezzo = (a.dy + b.dy) / 2;
        punti[vincolo.a] = Offset(x, mezzo - segno * vincolo.metri / 2);
        punti[vincolo.b] = Offset(x, mezzo + segno * vincolo.metri / 2);
      }
    }
  }

  // I punti senza misura restano sul muro dritto, vicino a dove stavano.
  for (final voce in schizzo.entries) {
    final attuale = punti[voce.key];
    if (attuale == null) continue;
    final haMisura = vincoli.any(
      (vincolo) => vincolo.a == voce.key || vincolo.b == voce.key,
    );
    if (haMisura) continue;

    for (final i in quali) {
      final muro = muri[i];
      if (proiettaSuSegmento(voce.value, muro.inizio, muro.fine).distanza >
          _sogliaVicinoMuro(muro)) {
        continue;
      }
      int? vicino;
      var distanza = double.infinity;
      for (final altro in schizzo.entries) {
        if (altro.key == voce.key || punti[altro.key] == null) continue;
        if (proiettaSuSegmento(altro.value, muro.inizio, muro.fine).distanza >
            _sogliaVicinoMuro(muro)) {
          continue;
        }
        final d = (altro.value - voce.value).distance;
        if (d < distanza) {
          distanza = d;
          vicino = altro.key;
        }
      }
      if (vicino == null) continue;
      final riferimento = punti[vicino]!;
      if (_muroOrizzontale(muro)) {
        punti[voce.key] = Offset(attuale.dx, riferimento.dy);
      } else {
        punti[voce.key] = Offset(riferimento.dx, attuale.dy);
      }
      break;
    }
  }
}

/// Tiene il muro orizzontale o verticale, come era nello schizzo.
void _raddrizzaMuro(MuroMetri muro, {required bool orizzontale}) {
  for (var giro = 0; giro < 4; giro++) {
    for (var i = 0; i < muro.punti.length - 1; i++) {
      final a = muro.punti[i];
      final b = muro.punti[i + 1];
      if (orizzontale) {
        final y = (a.dy + b.dy) / 2;
        muro.punti[i] = Offset(a.dx, y);
        muro.punti[i + 1] = Offset(b.dx, y);
      } else {
        final x = (a.dx + b.dx) / 2;
        muro.punti[i] = Offset(x, a.dy);
        muro.punti[i + 1] = Offset(x, b.dy);
      }
    }
  }
}

/// Se due muri si toccano nello schizzo, si toccano anche nel DXF.
void _unisciMuriVicini({
  required List<MuroMetri> muri,
  required List<List<Offset>> estremiSchizzo,
  required List<bool> orizzontali,
}) {
  final estremi = <({int muro, int indice})>[];
  for (var i = 0; i < muri.length; i++) {
    estremi.add((muro: i, indice: 0));
    estremi.add((muro: i, indice: muri[i].punti.length - 1));
  }

  final usato = List<bool>.filled(estremi.length, false);
  for (var i = 0; i < estremi.length; i++) {
    if (usato[i]) continue;
    final gruppo = [estremi[i]];
    usato[i] = true;
    final origine = estremiSchizzo[estremi[i].muro][estremi[i].indice == 0 ? 0 : 1];
    for (var j = i + 1; j < estremi.length; j++) {
      if (usato[j]) continue;
      final altro = estremiSchizzo[estremi[j].muro][
        estremi[j].indice == 0 ? 0 : 1
      ];
      if ((altro - origine).distance > 8) continue;
      gruppo.add(estremi[j]);
      usato[j] = true;
    }
    if (gruppo.length < 2) continue;

    final haOrizzontali = gruppo.any((estremo) => orizzontali[estremo.muro]);
    final haVerticali = gruppo.any((estremo) => !orizzontali[estremo.muro]);
    var x = 0.0;
    var y = 0.0;
    var quantiX = 0;
    var quantiY = 0;
    for (final estremo in gruppo) {
      final punto = muri[estremo.muro].punti[estremo.indice];
      final orizzontale = orizzontali[estremo.muro];
      if (!orizzontale || !haOrizzontali || !haVerticali) {
        x += punto.dx;
        quantiX++;
      }
      if (orizzontale || !haOrizzontali || !haVerticali) {
        y += punto.dy;
        quantiY++;
      }
    }
    final medioX = x / quantiX;
    final medioY = y / quantiY;

    for (final estremo in gruppo) {
      final punto = muri[estremo.muro].punti[estremo.indice];
      final orizzontale = orizzontali[estremo.muro];
      if (haOrizzontali && haVerticali) {
        muri[estremo.muro].punti[estremo.indice] = Offset(medioX, medioY);
      } else if (orizzontale) {
        muri[estremo.muro].punti[estremo.indice] = Offset(punto.dx, medioY);
      } else {
        muri[estremo.muro].punti[estremo.indice] = Offset(medioX, punto.dy);
      }
    }
  }
}

/// Posizione del punto lungo il segmento, anche un poco fuori dagli estremi.
double _tSulSegmento(Offset punto, Offset a, Offset b) {
  final ab = b - a;
  final lunghezza2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lunghezza2 == 0) return 0;
  return ((punto.dx - a.dx) * ab.dx + (punto.dy - a.dy) * ab.dy) / lunghezza2;
}

/// Dove sta un punto sullo schizzo, lungo il muro già misurato.
Offset? _puntoSulMuroRicostruito({
  required Offset schizzoPunto,
  required Map<int, Offset> schizzo,
  required Map<int, Offset> punti,
  required List<_MuroPixel> muri,
  required Set<int> riferimentiAmmessi,
  required double scala,
}) {
  // Il punto vicino più prossimo dice se il muro è orizzontale o verticale.
  Offset? vicino;
  var distanzaVicina = double.infinity;
  for (final altro in schizzo.values) {
    final distanza = (altro - schizzoPunto).distance;
    if (distanza < 0.5 || distanza >= distanzaVicina) continue;
    distanzaVicina = distanza;
    vicino = altro;
  }
  final versoVicino = vicino == null ? null : vicino - schizzoPunto;
  final vicinoOrizzontale = versoVicino == null
      ? null
      : versoVicino.dx.abs() >= versoVicino.dy.abs();

  _MuroPixel? muroScelto;
  var sceltoConcorde = false;
  var sceltoDentro = false;
  var erroreFacciaScelto = double.infinity;
  var distanzaScelta = double.infinity;
  var puntiSulMuro = 0;
  for (final muro in muri) {
    final sopra = proiettaSuSegmento(schizzoPunto, muro.inizio, muro.fine);
    if (sopra.distanza > _sogliaVicinoMuro(muro)) continue;
    final quanti = schizzo.entries.where((altro) {
      if (!riferimentiAmmessi.contains(altro.key)) return false;
      return proiettaSuSegmento(altro.value, muro.inizio, muro.fine).distanza <=
          _sogliaVicinoMuro(muro);
    }).length;
    if (quanti == 0) continue;

    final concorde = vicinoOrizzontale == null ||
        _muroOrizzontale(muro) == vicinoOrizzontale;
    final erroreFaccia = (sopra.distanza - muro.spessoreSchizzo / 2).abs();
    final lungo = _tSulSegmento(schizzoPunto, muro.inizio, muro.fine);
    // Un punto appena oltre l'angolo appartiene al muro successivo.
    final dentro = lungo >= -0.002 && lungo <= 1.002;
    final facciaMigliore = erroreFaccia < erroreFacciaScelto - 1;
    final stessaFaccia = (erroreFaccia - erroreFacciaScelto).abs() <= 1;
    final piuVicino = sopra.distanza < distanzaScelta - 0.5;
    final stessaDistanza = (sopra.distanza - distanzaScelta).abs() <= 0.5;
    final meglio = muroScelto == null ||
        (concorde && !sceltoConcorde) ||
        (concorde == sceltoConcorde && facciaMigliore) ||
        (concorde == sceltoConcorde && stessaFaccia && dentro && !sceltoDentro) ||
        (concorde == sceltoConcorde &&
            stessaFaccia &&
            dentro == sceltoDentro &&
            piuVicino) ||
        (concorde == sceltoConcorde &&
            stessaFaccia &&
            dentro == sceltoDentro &&
            stessaDistanza &&
            quanti > puntiSulMuro);
    if (!meglio) continue;
    muroScelto = muro;
    sceltoConcorde = concorde;
    sceltoDentro = dentro;
    erroreFacciaScelto = erroreFaccia;
    distanzaScelta = sopra.distanza;
    puntiSulMuro = quanti;
  }
  if (muroScelto == null || puntiSulMuro == 0) return null;

  // Non si taglia t a 0 o 1: due punti vicini all'angolo devono restare distinti.
  final t = _tSulSegmento(
    schizzoPunto,
    muroScelto.inizio,
    muroScelto.fine,
  );
  final riferimenti = <({double t, Offset cad})>[];
  for (final altro in schizzo.entries) {
    if (!riferimentiAmmessi.contains(altro.key) || punti[altro.key] == null) {
      continue;
    }
    final sopra = proiettaSuSegmento(
      altro.value,
      muroScelto.inizio,
      muroScelto.fine,
    );
    if (sopra.distanza > _sogliaVicinoMuro(muroScelto)) continue;
    riferimenti.add((
      t: _tSulSegmento(altro.value, muroScelto.inizio, muroScelto.fine),
      cad: punti[altro.key]!,
    ));
  }
  if (riferimenti.isEmpty) return null;
  riferimenti.sort((a, b) => a.t.compareTo(b.t));

  if (riferimenti.length == 1) {
    final uno = riferimenti.first;
    final base = Offset.lerp(muroScelto.inizio, muroScelto.fine, uno.t)!;
    final qui = Offset.lerp(muroScelto.inizio, muroScelto.fine, t)!;
    return uno.cad + _inCad(qui - base, scala);
  }

  var prima = riferimenti.first;
  var dopo = riferimenti.last;
  if (t < riferimenti.first.t && riferimenti.length >= 2) {
    dopo = riferimenti[1];
  } else if (t > riferimenti.last.t && riferimenti.length >= 2) {
    prima = riferimenti[riferimenti.length - 2];
  } else {
    for (final riferimento in riferimenti) {
      if (riferimento.t <= t) prima = riferimento;
      if (riferimento.t >= t) {
        dopo = riferimento;
        break;
      }
    }
  }
  if ((dopo.t - prima.t).abs() < 0.0001) return prima.cad;
  final peso = (t - prima.t) / (dopo.t - prima.t);
  return Offset.lerp(prima.cad, dopo.cad, peso);
}

/// I muri dritti che si toccano restano sulla stessa retta.
void _allineaCateneMuri({
  required List<MuroMetri> muri,
  required List<List<Offset>> estremiSchizzo,
  required List<bool> orizzontali,
}) {
  final padre = List<int>.generate(muri.length, (i) => i);
  int radice(int i) {
    while (padre[i] != i) {
      padre[i] = padre[padre[i]];
      i = padre[i];
    }
    return i;
  }

  for (var i = 0; i < muri.length; i++) {
    for (var j = i + 1; j < muri.length; j++) {
      if (orizzontali[i] != orizzontali[j]) continue;
      final vicini = [
        for (final a in estremiSchizzo[i])
          for (final b in estremiSchizzo[j])
            if ((a - b).distance <= 8) true,
      ];
      if (vicini.isEmpty) continue;
      padre[radice(j)] = radice(i);
    }
  }

  final gruppi = <int, List<int>>{};
  for (var i = 0; i < muri.length; i++) {
    gruppi.putIfAbsent(radice(i), () => []).add(i);
  }
  for (final gruppo in gruppi.values) {
    if (orizzontali[gruppo.first]) {
      var y = 0.0;
      var quanti = 0;
      for (final i in gruppo) {
        for (final punto in muri[i].punti) {
          y += punto.dy;
          quanti++;
        }
      }
      y /= quanti;
      for (final i in gruppo) {
        for (var p = 0; p < muri[i].punti.length; p++) {
          muri[i].punti[p] = Offset(muri[i].punti[p].dx, y);
        }
      }
    } else {
      var x = 0.0;
      var quanti = 0;
      for (final i in gruppo) {
        for (final punto in muri[i].punti) {
          x += punto.dx;
          quanti++;
        }
      }
      x /= quanti;
      for (final i in gruppo) {
        for (var p = 0; p < muri[i].punti.length; p++) {
          muri[i].punti[p] = Offset(x, muri[i].punti[p].dy);
        }
      }
    }
  }
}

/// Due punti vicini, uno per lato di un muro, restano distanti quanto lo spessore.
void _separaPuntiDelGiunto({
  required Map<int, Offset> punti,
  required Map<int, Offset> schizzo,
  required List<_MuroPixel> muri,
  required List<_Vincolo> vincoli,
}) {
  final gruppoDi = <int, List<int>>{};
  final visti = <int>{};
  final vicini = <int, Set<int>>{
    for (final numero in schizzo.keys) numero: <int>{},
  };
  for (final vincolo in vincoli) {
    vicini[vincolo.a]?.add(vincolo.b);
    vicini[vincolo.b]?.add(vincolo.a);
  }
  for (final numero in schizzo.keys) {
    if (!visti.add(numero)) continue;
    final gruppo = <int>[numero];
    final coda = <int>[numero];
    while (coda.isNotEmpty) {
      final attuale = coda.removeLast();
      for (final altro in vicini[attuale] ?? const <int>{}) {
        if (visti.add(altro)) {
          gruppo.add(altro);
          coda.add(altro);
        }
      }
    }
    for (final membro in gruppo) {
      gruppoDi[membro] = gruppo;
    }
  }

  final numeri = schizzo.keys.toList()..sort();
  for (var i = 0; i < numeri.length; i++) {
    for (var j = i + 1; j < numeri.length; j++) {
      final a = numeri[i];
      final b = numeri[j];
      final sa = schizzo[a]!;
      final sb = schizzo[b]!;
      final deltaSchizzo = sb - sa;
      if (deltaSchizzo.distance < 1 || deltaSchizzo.distance > 40) continue;
      final orizzontale = deltaSchizzo.dx.abs() >= deltaSchizzo.dy.abs();
      if (orizzontale && deltaSchizzo.dy.abs() > 8) continue;
      if (!orizzontale && deltaSchizzo.dx.abs() > 8) continue;
      if (vincoli.any(
        (vincolo) =>
            (vincolo.a == a && vincolo.b == b) ||
            (vincolo.a == b && vincolo.b == a),
      )) {
        continue;
      }

      final mezzo = Offset((sa.dx + sb.dx) / 2, (sa.dy + sb.dy) / 2);
      _MuroPixel? traverso;
      var distanzaTraverso = 24.0;
      for (final muro in muri) {
        if (_muroOrizzontale(muro) == orizzontale) continue;
        final sopra = proiettaSuSegmento(mezzo, muro.inizio, muro.fine);
        if (sopra.distanza < distanzaTraverso) {
          distanzaTraverso = sopra.distanza;
          traverso = muro;
        }
      }
      if (traverso == null || punti[a] == null || punti[b] == null) continue;

      final gruppoA = gruppoDi[a] ?? <int>[a];
      final gruppoB = gruppoDi[b] ?? <int>[b];
      if (identical(gruppoA, gruppoB)) continue;

      final segno = orizzontale
          ? (sb.dx >= sa.dx ? 1.0 : -1.0)
          : (sb.dy >= sa.dy ? 1.0 : -1.0);
      final attuale = orizzontale
          ? punti[b]!.dx - punti[a]!.dx
          : punti[b]!.dy - punti[a]!.dy;
      if (attuale.sign != segno && attuale.abs() > 0.001) continue;
      if ((attuale.abs() - traverso.spessoreMetri).abs() < 0.015) continue;

      final muoviB = gruppoB.length <= gruppoA.length;
      final fisso = muoviB ? a : b;
      final mobile = muoviB ? b : a;
      final verso = muoviB ? segno : -segno;
      final destinazione = orizzontale
          ? Offset(
              punti[fisso]!.dx + verso * traverso.spessoreMetri,
              punti[mobile]!.dy,
            )
          : Offset(
              punti[mobile]!.dx,
              punti[fisso]!.dy + verso * traverso.spessoreMetri,
            );
      final spostamento = destinazione - punti[mobile]!;
      for (final numero in muoviB ? gruppoB : gruppoA) {
        final attualePunto = punti[numero];
        if (attualePunto != null) punti[numero] = attualePunto + spostamento;
      }
    }
  }
}

/// Sposta sui muri già misurati i gruppi di punti rimasti staccati.
void _agganciaGruppiAiMuri({
  required Map<int, Offset> punti,
  required Map<int, Offset> schizzo,
  required List<_MuroPixel> muri,
  required List<_Vincolo> vincoli,
  required double scala,
}) {
  final vicini = <int, Set<int>>{
    for (final numero in schizzo.keys) numero: <int>{},
  };
  for (final vincolo in vincoli) {
    vicini[vincolo.a]?.add(vincolo.b);
    vicini[vincolo.b]?.add(vincolo.a);
  }

  final visti = <int>{};
  final gruppi = <List<int>>[];
  for (final numero in schizzo.keys) {
    if (!visti.add(numero)) continue;
    final gruppo = <int>[numero];
    final coda = <int>[numero];
    while (coda.isNotEmpty) {
      final attuale = coda.removeLast();
      for (final altro in vicini[attuale] ?? const <int>{}) {
        if (visti.add(altro)) {
          gruppo.add(altro);
          coda.add(altro);
        }
      }
    }
    gruppi.add(gruppo);
  }
  if (gruppi.isEmpty) return;
  gruppi.sort((a, b) => b.length.compareTo(a.length));
  final principale = gruppi.first.toSet();

  for (final gruppo in gruppi.skip(1)) {
    int? aggancio;
    Offset? destinazione;
    for (final numero in gruppo) {
      final schizzoPunto = schizzo[numero];
      if (schizzoPunto == null) continue;
      final trovato = _puntoSulMuroRicostruito(
        schizzoPunto: schizzoPunto,
        schizzo: schizzo,
        punti: punti,
        muri: muri,
        riferimentiAmmessi: principale,
        scala: scala,
      );
      if (trovato == null) continue;
      aggancio = numero;
      destinazione = trovato;
      break;
    }
    if (aggancio == null || destinazione == null || punti[aggancio] == null) {
      continue;
    }
    final spostamento = destinazione - punti[aggancio]!;
    for (final numero in gruppo) {
      final attuale = punti[numero];
      if (attuale != null) punti[numero] = attuale + spostamento;
    }
    principale.addAll(gruppo);
  }
}

/// Incrocia due misure. Se non tornano, sceglie il punto più vicino allo schizzo.
Offset _incrocioMisure({
  required int numero,
  required List<_Vincolo> legati,
  required Map<int, Offset> punti,
  required Map<int, Offset> guida,
  required List<String> avvisi,
}) {
  final primo = legati[0];
  final secondo = legati[1];
  final a = primo.a == numero ? primo.b : primo.a;
  final b = secondo.a == numero ? secondo.b : secondo.a;
  final scelto = _incrocioCerchi(
    centroA: punti[a]!,
    raggioA: primo.metri,
    centroB: punti[b]!,
    raggioB: secondo.metri,
    preferito: guida[numero]!,
  );
  if (scelto == null) {
    avvisi.add(
      'Le misure del punto $numero non tornano: il DXF resta una base da sistemare.',
    );
    return _puntoLungo(
      da: punti[a]!,
      verso: _versoAsse(guida[numero]! - guida[a]!),
      metri: primo.metri,
    );
  }
  return scelto;
}

Offset? _incrocioCerchi({
  required Offset centroA,
  required double raggioA,
  required Offset centroB,
  required double raggioB,
  required Offset preferito,
}) {
  final d = (centroB - centroA).distance;
  if (d < 0.000001) return null;
  if (d > raggioA + raggioB + 0.02 || d < (raggioA - raggioB).abs() - 0.02) {
    return null;
  }

  final a = (raggioA * raggioA - raggioB * raggioB + d * d) / (2 * d);
  final h2 = raggioA * raggioA - a * a;
  final h = h2 <= 0 ? 0.0 : math.sqrt(h2);
  final medio = centroA + (centroB - centroA) * (a / d);
  final scarto = Offset(-(centroB.dy - centroA.dy), centroB.dx - centroA.dx);
  final unita = scarto / scarto.distance;
  final p1 = medio + unita * h;
  final p2 = medio - unita * h;
  return (p1 - preferito).distance <= (p2 - preferito).distance ? p1 : p2;
}

/// Avvicina ancora i punti alle misure, senza stravolgere la forma.
void _sistemaMisure(Map<int, Offset> punti, List<_Vincolo> vincoli) {
  for (var giro = 0; giro < 40; giro++) {
    for (final vincolo in vincoli) {
      final a = punti[vincolo.a];
      final b = punti[vincolo.b];
      if (a == null || b == null) continue;
      final delta = b - a;
      final attuale = delta.distance;
      if (attuale < 0.000001) continue;
      final errore = attuale - vincolo.metri;
      final passo = delta / attuale * (errore / 2);
      punti[vincolo.a] = a + passo;
      punti[vincolo.b] = b - passo;
    }
  }
}

/// Se il punto è vicino a un punto numerato, usa quello già in metri.
/// Altrimenti sposta il punto come si sono spostati i punti vicini.
Offset _mappaPunto({
  required Offset punto,
  required Map<int, Offset> guida,
  required Map<int, Offset> punti,
  required double soglia,
}) {
  int? vicino;
  var distanzaMinima = soglia;
  for (final voce in guida.entries) {
    final distanza = (voce.value - punto).distance;
    if (distanza <= distanzaMinima) {
      distanzaMinima = distanza;
      vicino = voce.key;
    }
  }
  if (vicino != null && punti[vicino] != null) return punti[vicino]!;

  var pesoTotale = 0.0;
  var spostamento = Offset.zero;
  for (final voce in guida.entries) {
    final nuovo = punti[voce.key];
    if (nuovo == null) continue;
    final distanza = (voce.value - punto).distance;
    final peso = 1 / math.max(distanza * distanza, 0.0001);
    pesoTotale += peso;
    spostamento += (nuovo - voce.value) * peso;
  }
  if (pesoTotale == 0) return punto;
  return punto + spostamento / pesoTotale;
}

MuroMetri? _muroPiuVicino(List<MuroMetri> muri, Offset inizio, Offset fine) {
  final centro = Offset((inizio.dx + fine.dx) / 2, (inizio.dy + fine.dy) / 2);
  MuroMetri? migliore;
  var distanzaMinima = double.infinity;
  for (final muro in muri) {
    for (var i = 0; i < muro.punti.length - 1; i++) {
      final distanza = proiettaSuSegmento(
        centro,
        muro.punti[i],
        muro.punti[i + 1],
      ).distanza;
      if (distanza < distanzaMinima) {
        distanzaMinima = distanza;
        migliore = muro;
      }
    }
  }
  return migliore;
}
