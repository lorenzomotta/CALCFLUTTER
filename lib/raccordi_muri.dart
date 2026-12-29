import 'dart:math' as math;
import 'dart:ui';

import 'dati_lavagna.dart';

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
  final double meta;
  final bool evidenziato;

  Offset get direzione {
    final d = fine - inizio;
    final lunghezza = d.distance;
    if (lunghezza == 0) return Offset.zero;
    return d / lunghezza;
  }

  Offset get normale {
    final d = direzione;
    return Offset(-d.dy, d.dx);
  }
}

class _Estremo {
  _Estremo({required this.muro, required this.inizio});

  final int muro;
  final bool inizio;
}

class _Buco {
  _Buco(this.da, this.a);

  final Offset da;
  final Offset a;
}

/// Contorno dei muri. Dove due muri si toccano, l'angolo si chiude da solo.
List<SegmentoContorno> contornoMuri({
  required List<TrattoLavagna> tratti,
  required Size area,
  int? evidenziato,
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
    aggiungi(tratti[i], i == evidenziato);
  }
  if (inCorso != null && tipoInCorso != TipoTratto.linea) {
    aggiungi(TrattoLavagna(punti: inCorso, tipo: tipoInCorso), false);
  }

  return _contorno(muri);
}

/// Stesso raccordo, ma con punti e spessori già pronti.
/// Serve al PDF, dove le coordinate non sono quelle dello schermo.
List<SegmentoContorno> contornoMuriDaSegmenti(
  List<({Offset inizio, Offset fine, double spessore})> segmenti,
) {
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
  return _contorno(muri);
}

List<SegmentoContorno> _contorno(List<_Muro> muri) {
  const tolleranza = 3.0;
  final angoliPiu = List<Offset?>.filled(muri.length, null);
  final angoliMeno = List<Offset?>.filled(muri.length, null);
  final angoliPiuFine = List<Offset?>.filled(muri.length, null);
  final angoliMenoFine = List<Offset?>.filled(muri.length, null);
  final chiusoInizio = List<bool>.filled(muri.length, false);
  final chiusoFine = List<bool>.filled(muri.length, false);
  final buchiPiu = List<List<_Buco>>.generate(muri.length, (_) => []);
  final buchiMeno = List<List<_Buco>>.generate(muri.length, (_) => []);

  final estremi = <_Estremo>[];
  for (var i = 0; i < muri.length; i++) {
    estremi.add(_Estremo(muro: i, inizio: true));
    estremi.add(_Estremo(muro: i, inizio: false));
  }

  final usato = List<bool>.filled(estremi.length, false);
  for (var i = 0; i < estremi.length; i++) {
    if (usato[i]) continue;
    final gruppo = <int>[i];
    usato[i] = true;
    final puntoI = _puntoEstremo(muri, estremi[i]);
    for (var j = i + 1; j < estremi.length; j++) {
      if (usato[j]) continue;
      if ((_puntoEstremo(muri, estremi[j]) - puntoI).distance <= tolleranza) {
        gruppo.add(j);
        usato[j] = true;
      }
    }
    if (gruppo.length != 2) continue;

    final primo = estremi[gruppo[0]];
    final secondo = estremi[gruppo[1]];
    if (primo.muro == secondo.muro) continue;

    final giunto = (_puntoEstremo(muri, primo) + _puntoEstremo(muri, secondo)) / 2;
    final raccordo = _raccordoAngolo(
      muri[primo.muro],
      primo.inizio,
      muri[secondo.muro],
      secondo.inizio,
      giunto,
    );
    if (raccordo == null) continue;

    _salvaAngolo(
      primo,
      raccordo.primoPiu,
      raccordo.primoMeno,
      angoliPiu,
      angoliMeno,
      angoliPiuFine,
      angoliMenoFine,
      chiusoInizio,
      chiusoFine,
    );
    _salvaAngolo(
      secondo,
      raccordo.secondoPiu,
      raccordo.secondoMeno,
      angoliPiu,
      angoliMeno,
      angoliPiuFine,
      angoliMenoFine,
      chiusoInizio,
      chiusoFine,
    );
  }

  for (var i = 0; i < muri.length; i++) {
    if (!chiusoInizio[i]) {
      _raccordoTi(
        muri: muri,
        indice: i,
        inizio: true,
        angoliPiu: angoliPiu,
        angoliMeno: angoliMeno,
        angoliPiuFine: angoliPiuFine,
        angoliMenoFine: angoliMenoFine,
        chiusoInizio: chiusoInizio,
        chiusoFine: chiusoFine,
        buchiPiu: buchiPiu,
        buchiMeno: buchiMeno,
      );
    }
    if (!chiusoFine[i]) {
      _raccordoTi(
        muri: muri,
        indice: i,
        inizio: false,
        angoliPiu: angoliPiu,
        angoliMeno: angoliMeno,
        angoliPiuFine: angoliPiuFine,
        angoliMenoFine: angoliMenoFine,
        chiusoInizio: chiusoInizio,
        chiusoFine: chiusoFine,
        buchiPiu: buchiPiu,
        buchiMeno: buchiMeno,
      );
    }
  }

  final linee = <SegmentoContorno>[];
  for (var i = 0; i < muri.length; i++) {
    final muro = muri[i];
    final n = muro.normale;
    final piuInizio = chiusoInizio[i]
        ? angoliPiu[i]!
        : muro.inizio + n * muro.meta;
    final menoInizio = chiusoInizio[i]
        ? angoliMeno[i]!
        : muro.inizio - n * muro.meta;
    final piuFine = chiusoFine[i] ? angoliPiuFine[i]! : muro.fine + n * muro.meta;
    final menoFine = chiusoFine[i]
        ? angoliMenoFine[i]!
        : muro.fine - n * muro.meta;

    _aggiungiLato(linee, piuInizio, piuFine, buchiPiu[i], muro.evidenziato);
    _aggiungiLato(linee, menoInizio, menoFine, buchiMeno[i], muro.evidenziato);
    if (!chiusoInizio[i]) {
      linee.add(
        SegmentoContorno(a: piuInizio, b: menoInizio, evidenziato: muro.evidenziato),
      );
    }
    if (!chiusoFine[i]) {
      linee.add(
        SegmentoContorno(a: piuFine, b: menoFine, evidenziato: muro.evidenziato),
      );
    }
  }
  return linee;
}

Offset _puntoEstremo(List<_Muro> muri, _Estremo estremo) {
  final muro = muri[estremo.muro];
  return estremo.inizio ? muro.inizio : muro.fine;
}

void _salvaAngolo(
  _Estremo estremo,
  Offset piu,
  Offset meno,
  List<Offset?> angoliPiu,
  List<Offset?> angoliMeno,
  List<Offset?> angoliPiuFine,
  List<Offset?> angoliMenoFine,
  List<bool> chiusoInizio,
  List<bool> chiusoFine,
) {
  if (estremo.inizio) {
    angoliPiu[estremo.muro] = piu;
    angoliMeno[estremo.muro] = meno;
    chiusoInizio[estremo.muro] = true;
  } else {
    // In fondo al muro il verso è girato: il lato più diventa il lato meno.
    angoliPiuFine[estremo.muro] = meno;
    angoliMenoFine[estremo.muro] = piu;
    chiusoFine[estremo.muro] = true;
  }
}

class _CoppiaAngoli {
  const _CoppiaAngoli({
    required this.primoPiu,
    required this.primoMeno,
    required this.secondoPiu,
    required this.secondoMeno,
  });

  final Offset primoPiu;
  final Offset primoMeno;
  final Offset secondoPiu;
  final Offset secondoMeno;
}

/// Calcola i due spigoli dell'angolo. Se l'angolo è troppo acuto, lascia il taglio dritto.
_CoppiaAngoli? _raccordoAngolo(
  _Muro primo,
  bool primoInizio,
  _Muro secondo,
  bool secondoInizio,
  Offset giunto,
) {
  final d1 = primoInizio ? primo.direzione : -primo.direzione;
  final d2 = secondoInizio ? secondo.direzione : -secondo.direzione;
  if (d1 == Offset.zero || d2 == Offset.zero) return null;

  final n1 = Offset(-d1.dy, d1.dx);
  final n2 = Offset(-d2.dy, d2.dx);
  final piu1 = _interseca(giunto + n1 * primo.meta, d1, giunto - n2 * secondo.meta, d2);
  final meno1 = _interseca(giunto - n1 * primo.meta, d1, giunto + n2 * secondo.meta, d2);
  if (piu1 == null || meno1 == null) return null;

  final limite = 6 * math.max(primo.meta, secondo.meta);
  if ((piu1 - giunto).distance > limite || (meno1 - giunto).distance > limite) {
    return null;
  }

  // Sul secondo muro il verso è opposto, quindi i lati più e meno si scambiano.
  return _CoppiaAngoli(
    primoPiu: piu1,
    primoMeno: meno1,
    secondoPiu: meno1,
    secondoMeno: piu1,
  );
}

void _raccordoTi({
  required List<_Muro> muri,
  required int indice,
  required bool inizio,
  required List<Offset?> angoliPiu,
  required List<Offset?> angoliMeno,
  required List<Offset?> angoliPiuFine,
  required List<Offset?> angoliMenoFine,
  required List<bool> chiusoInizio,
  required List<bool> chiusoFine,
  required List<List<_Buco>> buchiPiu,
  required List<List<_Buco>> buchiMeno,
}) {
  final stecca = muri[indice];
  final punto = inizio ? stecca.inizio : stecca.fine;
  final verso = inizio ? stecca.direzione : -stecca.direzione;
  if (verso == Offset.zero) return;

  var migliore = -1;
  var distanzaMigliore = double.infinity;
  Offset? contatto;

  for (var i = 0; i < muri.length; i++) {
    if (i == indice) continue;
    final ospite = muri[i];
    final proiezione = _proietta(punto, ospite.inizio, ospite.fine);
    final lunghezza = (ospite.fine - ospite.inizio).distance;
    if (proiezione.t * lunghezza < 4 || (1 - proiezione.t) * lunghezza < 4) {
      continue;
    }
    if (proiezione.distanza > ospite.meta + 3) continue;
    if (proiezione.distanza < distanzaMigliore) {
      distanzaMigliore = proiezione.distanza;
      migliore = i;
      contatto = proiezione.punto;
    }
  }
  if (migliore < 0 || contatto == null) return;

  final ospite = muri[migliore];
  final n = ospite.normale;
  final lato = (verso.dx * n.dx + verso.dy * n.dy) >= 0 ? 1.0 : -1.0;
  final faccia = contatto + n * (ospite.meta * lato);
  final direzioneFaccia = ospite.direzione;

  final nStecca = Offset(-verso.dy, verso.dx);
  final piu = _interseca(
    punto + nStecca * stecca.meta,
    verso,
    faccia,
    direzioneFaccia,
  );
  final meno = _interseca(
    punto - nStecca * stecca.meta,
    verso,
    faccia,
    direzioneFaccia,
  );
  if (piu == null || meno == null) return;

  _salvaAngolo(
    _Estremo(muro: indice, inizio: inizio),
    piu,
    meno,
    angoliPiu,
    angoliMeno,
    angoliPiuFine,
    angoliMenoFine,
    chiusoInizio,
    chiusoFine,
  );

  if (lato > 0) {
    buchiPiu[migliore].add(_Buco(piu, meno));
  } else {
    buchiMeno[migliore].add(_Buco(piu, meno));
  }
}

void _aggiungiLato(
  List<SegmentoContorno> linee,
  Offset inizio,
  Offset fine,
  List<_Buco> buchi,
  bool evidenziato,
) {
  if (buchi.isEmpty) {
    linee.add(SegmentoContorno(a: inizio, b: fine, evidenziato: evidenziato));
    return;
  }

  final verso = fine - inizio;
  final lunghezza2 = verso.dx * verso.dx + verso.dy * verso.dy;
  if (lunghezza2 == 0) return;

  double tDi(Offset punto) {
    return ((punto.dx - inizio.dx) * verso.dx + (punto.dy - inizio.dy) * verso.dy) /
        lunghezza2;
  }

  final tagli = <({double da, double a})>[];
  for (final buco in buchi) {
    var t0 = tDi(buco.da);
    var t1 = tDi(buco.a);
    if (t0 > t1) {
      final scambio = t0;
      t0 = t1;
      t1 = scambio;
    }
    tagli.add((da: t0.clamp(0.0, 1.0), a: t1.clamp(0.0, 1.0)));
  }
  tagli.sort((a, b) => a.da.compareTo(b.da));

  var cursore = 0.0;
  for (final taglio in tagli) {
    if (taglio.da > cursore + 0.001) {
      linee.add(
        SegmentoContorno(
          a: inizio + verso * cursore,
          b: inizio + verso * taglio.da,
          evidenziato: evidenziato,
        ),
      );
    }
    if (taglio.a > cursore) cursore = taglio.a;
  }
  if (cursore < 0.999) {
    linee.add(
      SegmentoContorno(
        a: inizio + verso * cursore,
        b: fine,
        evidenziato: evidenziato,
      ),
    );
  }
}

Offset? _interseca(Offset p, Offset d, Offset q, Offset e) {
  final croce = d.dx * e.dy - d.dy * e.dx;
  if (croce.abs() < 1e-8) return null;
  final t = ((q.dx - p.dx) * e.dy - (q.dy - p.dy) * e.dx) / croce;
  return Offset(p.dx + d.dx * t, p.dy + d.dy * t);
}

({Offset punto, double distanza, double t}) _proietta(
  Offset p,
  Offset a,
  Offset b,
) {
  final ab = b - a;
  final lunghezza2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lunghezza2 == 0) {
    return (punto: a, distanza: (p - a).distance, t: 0);
  }
  var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lunghezza2;
  t = t.clamp(0.0, 1.0);
  final punto = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (punto: punto, distanza: (p - punto).distance, t: t);
}
