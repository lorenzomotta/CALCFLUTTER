import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';

/// Due estremità più vicine di così contano come lo stesso punto.
const double _tolleranza = 3;

/// Margine piccolissimo, serve solo contro gli errori di arrotondamento.
const double _margine = 0.01;

/// Un pezzo di contorno del muro, già raccordato agli angoli.
class SegmentoContorno {
  const SegmentoContorno({
    required this.a,
    required this.b,
    required this.evidenziato,
  });

  final Offset a;
  final Offset b;
  final bool evidenziato;
}

class _Muro {
  _Muro({
    required this.inizio,
    required this.fine,
    required this.meta,
    required this.evidenziato,
  });

  final Offset inizio;
  final Offset fine;

  /// Metà dello spessore.
  final double meta;
  final bool evidenziato;

  double get lunghezza => (fine - inizio).distance;

  Offset get direzione {
    final d = fine - inizio;
    final lunga = d.distance;
    if (lunga == 0) return Offset.zero;
    return d / lunga;
  }

  Offset get normale {
    final d = direzione;
    return Offset(-d.dy, d.dx);
  }

  Offset estremo(bool dallInizio) => dallInizio ? inizio : fine;

  /// Direzione che esce dal muro in quella estremità.
  Offset versoFuori(bool dallInizio) => dallInizio ? -direzione : direzione;
}

class _Estremo {
  const _Estremo({required this.muro, required this.inizio});

  final int muro;
  final bool inizio;
}

/// I quattro spigoli di un muro. Se un'estremità è raccordata,
/// lì non si disegna la linea di chiusura.
class _Sagoma {
  _Sagoma(this.muro)
    : piuInizio = muro.inizio + muro.normale * muro.meta,
      menoInizio = muro.inizio - muro.normale * muro.meta,
      piuFine = muro.fine + muro.normale * muro.meta,
      menoFine = muro.fine - muro.normale * muro.meta;

  final _Muro muro;
  Offset piuInizio;
  Offset menoInizio;
  Offset piuFine;
  Offset menoFine;
  bool inizioRaccordato = false;
  bool fineRaccordata = false;

  bool raccordato(bool inizio) => inizio ? inizioRaccordato : fineRaccordata;

  /// "piu" e "meno" sono visti guardando dall'estremità verso il muro.
  void raccorda({
    required bool inizio,
    required Offset piu,
    required Offset meno,
  }) {
    if (inizio) {
      piuInizio = piu;
      menoInizio = meno;
      inizioRaccordato = true;
    } else {
      // In fondo al muro il verso è girato: il lato più diventa il lato meno.
      piuFine = meno;
      menoFine = piu;
      fineRaccordata = true;
    }
  }

  /// I quattro bordi, visti come "da questa parte sei dentro il muro".
  late final List<({Offset normale, double soglia})> bordi = [
    (
      normale: muro.normale,
      soglia: _scalare(muro.normale, muro.inizio) + muro.meta - _margine,
    ),
    (
      normale: -muro.normale,
      soglia: -_scalare(muro.normale, muro.inizio) + muro.meta - _margine,
    ),
    _bordoFondo(
      piuInizio,
      menoInizio,
      muro.versoFuori(true),
      inizioRaccordato ? 0 : _margine,
    ),
    _bordoFondo(
      piuFine,
      menoFine,
      muro.versoFuori(false),
      fineRaccordata ? 0 : _margine,
    ),
  ];

  static ({Offset normale, double soglia}) _bordoFondo(
    Offset piu,
    Offset meno,
    Offset fuori,
    double margine,
  ) {
    final lato = piu - meno;
    final lunga = lato.distance;
    var normale = lunga == 0 ? fuori : Offset(-lato.dy, lato.dx) / lunga;
    if (_scalare(normale, fuori) < 0) normale = -normale;
    return (normale: normale, soglia: _scalare(normale, piu) + margine);
  }

  /// Parte della linea AB che sta dentro questo muro, da 0 a 1.
  ({double da, double a})? parteInterna(Offset a, Offset b) {
    final verso = b - a;
    var da = 0.0;
    var fino = 1.0;
    for (final bordo in bordi) {
      final distanza = _scalare(bordo.normale, a) - bordo.soglia;
      final pendenza = _scalare(bordo.normale, verso);
      if (pendenza.abs() < 1e-9) {
        if (distanza >= 0) return null;
        continue;
      }
      final t = -distanza / pendenza;
      if (pendenza > 0) {
        fino = math.min(fino, t);
      } else {
        da = math.max(da, t);
      }
      if (da >= fino) return null;
    }
    return (da: da, a: fino);
  }
}

/// Contorno dei muri. Dove due o più muri si toccano, il disegno
/// diventa unico: le linee che finirebbero dentro un altro muro spariscono.
List<SegmentoContorno> contornoMuri({
  required List<TrattoLavagna> tratti,
  required Size area,
  int? evidenziato,
  Set<int> evidenziati = const {},
  List<PuntoLavagna>? inCorso,
  TipoTratto tipoInCorso = TipoTratto.linea,
  double Function(TipoTratto tipo)? spessoreDi,
}) {
  final spessore = spessoreDi ?? spessoreTratto;
  final muri = <_Muro>[];

  void aggiungi(TrattoLavagna tratto, bool acceso) {
    if (tratto.tipo == TipoTratto.linea || tratto.punti.length < 2) return;
    final meta = spessore(tratto.tipo) / 2;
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
      muri.add(_Muro(inizio: a, fine: b, meta: meta, evidenziato: acceso));
    }
  }

  for (var i = 0; i < tratti.length; i++) {
    aggiungi(tratti[i], i == evidenziato || evidenziati.contains(i));
  }
  if (inCorso != null && tipoInCorso != TipoTratto.linea) {
    aggiungi(TrattoLavagna(punti: inCorso, tipo: tipoInCorso), false);
  }

  return _contorno(muri);
}

/// Stesso raccordo, ma con punti e spessori già pronti.
/// Serve al PDF, dove le coordinate non sono quelle dello schermo.
/// [portataMinima] è la distanza entro cui un muro si accosta al vicino.
List<SegmentoContorno> contornoMuriDaSegmenti(
  List<({Offset inizio, Offset fine, double spessore})> segmenti, {
  double portataMinima = 0,
}) {
  final muri = <_Muro>[];
  for (final segmento in segmenti) {
    if ((segmento.fine - segmento.inizio).distance < 0.5) continue;
    muri.add(
      _Muro(
        inizio: segmento.inizio,
        fine: segmento.fine,
        meta: segmento.spessore / 2,
        evidenziato: false,
      ),
    );
  }
  return _contorno(muri, portataMinima: portataMinima);
}

List<SegmentoContorno> _contorno(
  List<_Muro> originali, {
  double portataMinima = 0,
}) {
  // 1. Le estremità quasi a contatto arrivano fino all'asse del vicino.
  final muri = [
    for (var i = 0; i < originali.length; i++)
      _Muro(
        inizio: _estremoAccostato(originali, i, true, portataMinima),
        fine: _estremoAccostato(originali, i, false, portataMinima),
        meta: originali[i].meta,
        evidenziato: originali[i].evidenziato,
      ),
  ];

  // 2. Si sistemano gli spigoli: prima gli angoli, poi gli incontri a T.
  final sagome = [for (final muro in muri) _Sagoma(muro)];
  _raccordaAngoli(muri, sagome);
  _raccordaTi(muri, sagome);

  // 3. Si disegna solo quello che non sta dentro un altro muro.
  final linee = <SegmentoContorno>[];
  for (var i = 0; i < sagome.length; i++) {
    final s = sagome[i];
    _aggiungiVisibile(linee, s.piuInizio, s.piuFine, i, sagome);
    _aggiungiVisibile(linee, s.menoInizio, s.menoFine, i, sagome);
    if (!s.inizioRaccordato) {
      _aggiungiVisibile(linee, s.piuInizio, s.menoInizio, i, sagome);
    }
    if (!s.fineRaccordata) {
      _aggiungiVisibile(linee, s.piuFine, s.menoFine, i, sagome);
    }
  }
  return linee;
}

/// Allunga o accorcia di poco l'estremità, sempre lungo il suo muro,
/// per farla arrivare sull'asse del muro vicino.
/// Cambia solo il disegno, non i dati salvati.
Offset _estremoAccostato(
  List<_Muro> muri,
  int indice,
  bool inizio,
  double portataMinima,
) {
  final muro = muri[indice];
  final punto = muro.estremo(inizio);
  final fuori = muro.versoFuori(inizio);

  var giaUnito = false;
  var fessura = 0.0;
  for (var j = 0; j < muri.length; j++) {
    if (j == indice) continue;
    for (final altroInizio in const [true, false]) {
      final distanza = (muri[j].estremo(altroInizio) - punto).distance;
      if (distanza > _tolleranza) continue;
      giaUnito = true;
      if (_opposti(fuori, muri[j].versoFuori(altroInizio))) {
        fessura = math.max(fessura, distanza);
      }
    }
  }
  if (giaUnito) return punto + fuori * fessura;

  final altroCapo = muro.estremo(!inizio);
  var migliore = double.infinity;
  var risultato = punto;
  for (var j = 0; j < muri.length; j++) {
    if (j == indice) continue;
    final ospite = muri[j];
    if (_croce(muro.direzione, ospite.direzione).abs() < 0.2) continue;
    final incrocio = _interseca(
      punto,
      muro.direzione,
      ospite.inizio,
      ospite.direzione,
    );
    if (incrocio == null) continue;

    final distanza = (incrocio - punto).distance;
    if (distanza >= migliore) continue;
    if (distanza > math.max(ospite.meta + _tolleranza, portataMinima)) continue;

    final lungoOspite = _scalare(incrocio - ospite.inizio, ospite.direzione);
    final gioco = math.max(muro.meta + _tolleranza, portataMinima);
    if (lungoOspite < -gioco || lungoOspite > ospite.lunghezza + gioco) {
      continue;
    }
    // Il muro non deve sparire o girarsi dall'altra parte.
    if (_scalare(incrocio - altroCapo, fuori) < 1) continue;

    migliore = distanza;
    risultato = incrocio;
  }
  return risultato;
}

/// Dove si incontrano due sole estremità si chiude lo spigolo.
void _raccordaAngoli(List<_Muro> muri, List<_Sagoma> sagome) {
  final estremi = [
    for (var i = 0; i < muri.length; i++) ...[
      _Estremo(muro: i, inizio: true),
      _Estremo(muro: i, inizio: false),
    ],
  ];
  Offset puntoDi(_Estremo estremo) => muri[estremo.muro].estremo(estremo.inizio);

  final usato = List<bool>.filled(estremi.length, false);
  for (var i = 0; i < estremi.length; i++) {
    if (usato[i]) continue;
    usato[i] = true;
    final gruppo = [estremi[i]];
    for (var j = i + 1; j < estremi.length; j++) {
      if (usato[j]) continue;
      if ((puntoDi(estremi[j]) - puntoDi(estremi[i])).distance <= _tolleranza) {
        gruppo.add(estremi[j]);
        usato[j] = true;
      }
    }
    if (gruppo.length != 2 || gruppo[0].muro == gruppo[1].muro) continue;

    final primo = gruppo[0];
    final secondo = gruppo[1];
    final spigoli = _spigoliAngolo(
      muri[primo.muro],
      primo.inizio,
      muri[secondo.muro],
      secondo.inizio,
      (puntoDi(primo) + puntoDi(secondo)) / 2,
    );
    if (spigoli == null) continue;

    sagome[primo.muro].raccorda(
      inizio: primo.inizio,
      piu: spigoli.piu,
      meno: spigoli.meno,
    );
    // Sul secondo muro il verso è opposto, quindi più e meno si scambiano.
    sagome[secondo.muro].raccorda(
      inizio: secondo.inizio,
      piu: spigoli.meno,
      meno: spigoli.piu,
    );
  }
}

/// Calcola i due spigoli dell'angolo.
/// Se l'angolo è troppo acuto, lascia il taglio dritto.
({Offset piu, Offset meno})? _spigoliAngolo(
  _Muro primo,
  bool primoInizio,
  _Muro secondo,
  bool secondoInizio,
  Offset giunto,
) {
  final d1 = -primo.versoFuori(primoInizio);
  final d2 = -secondo.versoFuori(secondoInizio);
  final n1 = Offset(-d1.dy, d1.dx);
  final n2 = Offset(-d2.dy, d2.dx);
  final piu = _interseca(
    giunto + n1 * primo.meta,
    d1,
    giunto - n2 * secondo.meta,
    d2,
  );
  final meno = _interseca(
    giunto - n1 * primo.meta,
    d1,
    giunto + n2 * secondo.meta,
    d2,
  );
  if (piu == null || meno == null) return null;

  final limite = 6 * math.max(primo.meta, secondo.meta);
  if ((piu - giunto).distance > limite || (meno - giunto).distance > limite) {
    return null;
  }
  return (piu: piu, meno: meno);
}

/// Incontro a T: il muro che arriva si ferma sull'asse di quello che passa.
void _raccordaTi(List<_Muro> muri, List<_Sagoma> sagome) {
  for (var i = 0; i < muri.length; i++) {
    for (final inizio in const [true, false]) {
      if (sagome[i].raccordato(inizio)) continue;
      final muro = muri[i];
      final punto = muro.estremo(inizio);
      final ospite = _muroPassante(muri, i, punto);
      if (ospite == null) continue;

      final verso = -muro.versoFuori(inizio);
      final n = Offset(-verso.dy, verso.dx);
      final piu = _interseca(
        punto + n * muro.meta,
        verso,
        ospite.inizio,
        ospite.direzione,
      );
      final meno = _interseca(
        punto - n * muro.meta,
        verso,
        ospite.inizio,
        ospite.direzione,
      );
      if (piu == null || meno == null) continue;

      final limite = 6 * math.max(muro.meta, ospite.meta);
      if ((piu - punto).distance > limite || (meno - punto).distance > limite) {
        continue;
      }
      sagome[i].raccorda(inizio: inizio, piu: piu, meno: meno);
    }
  }
}

/// Cerca un muro che continua da entrambe le parti del punto.
/// Può essere un muro intero, oppure due pezzi in fila già divisi.
_Muro? _muroPassante(List<_Muro> muri, int indice, Offset punto) {
  final muro = muri[indice];
  for (var j = 0; j < muri.length; j++) {
    if (j == indice) continue;
    final ospite = muri[j];
    if (_croce(muro.direzione, ospite.direzione).abs() < 0.2) continue;

    final delta = punto - ospite.inizio;
    if (_croce(ospite.direzione, delta).abs() > _tolleranza) continue;
    final lungo = _scalare(ospite.direzione, delta);
    if (lungo > _tolleranza && lungo < ospite.lunghezza - _tolleranza) {
      return ospite;
    }

    for (final capo in const [true, false]) {
      if ((ospite.estremo(capo) - punto).distance > _tolleranza * 2) continue;
      for (var k = 0; k < muri.length; k++) {
        if (k == indice || k == j) continue;
        for (final altroCapo in const [true, false]) {
          final vicino =
              (muri[k].estremo(altroCapo) - punto).distance <= _tolleranza * 2;
          if (vicino &&
              _opposti(ospite.versoFuori(capo), muri[k].versoFuori(altroCapo))) {
            return ospite;
          }
        }
      }
    }
  }
  return null;
}

/// Aggiunge la linea AB, togliendo i pezzi coperti dagli altri muri.
void _aggiungiVisibile(
  List<SegmentoContorno> linee,
  Offset a,
  Offset b,
  int indice,
  List<_Sagoma> sagome,
) {
  final verso = b - a;
  final lunghezza = verso.distance;
  if (lunghezza == 0) return;

  final coperti = <({double da, double a})>[];
  for (var j = 0; j < sagome.length; j++) {
    if (j == indice) continue;
    final parte = sagome[j].parteInterna(a, b);
    if (parte != null) coperti.add(parte);
  }
  coperti.sort((x, y) => x.da.compareTo(y.da));

  void aggiungi(double da, double fino) {
    if ((fino - da) * lunghezza <= _margine * 3) return;
    linee.add(
      SegmentoContorno(
        a: a + verso * da,
        b: a + verso * fino,
        evidenziato: sagome[indice].muro.evidenziato,
      ),
    );
  }

  var cursore = 0.0;
  for (final parte in coperti) {
    if (parte.da > cursore) aggiungi(cursore, parte.da);
    cursore = math.max(cursore, parte.a);
  }
  if (cursore < 1) aggiungi(cursore, 1);
}

double _scalare(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

double _croce(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

/// Vero se le due direzioni sono sulla stessa retta, ma in versi contrari.
bool _opposti(Offset a, Offset b) =>
    _croce(a, b).abs() < 0.02 && _scalare(a, b) < 0;

Offset? _interseca(Offset p, Offset d, Offset q, Offset e) {
  final croce = _croce(d, e);
  if (croce.abs() < 1e-8) return null;
  final t = _croce(q - p, e) / croce;
  return p + d * t;
}
