import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Un punto dello schizzo.
/// Di solito le coordinate stanno tra 0 e 1, ma possono uscire:
/// così il disegno può continuare oltre il primo foglio.
/// Restano proporzioni, quindi il rilievo resta uguale se cambia lo schermo.
class PuntoLavagna {
  PuntoLavagna({required this.x, required this.y});

  double x;
  double y;

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory PuntoLavagna.fromJson(Map<String, dynamic> json) {
    return PuntoLavagna(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

/// Un angolo numerato sul disegno.
class PuntoNumerato {
  PuntoNumerato({required this.numero, required this.x, required this.y});

  int numero;
  double x;
  double y;

  Map<String, dynamic> toJson() => {'numero': numero, 'x': x, 'y': y};

  factory PuntoNumerato.fromJson(Map<String, dynamic> json) {
    return PuntoNumerato(
      numero: json['numero'] as int,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

/// Tipo di tratto disegnato sulla lavagna.
enum TipoTratto { linea, muroEsterno, muroInterno }

TipoTratto tipoTrattoDaTesto(String? testo) {
  switch (testo) {
    case 'muroEsterno':
      return TipoTratto.muroEsterno;
    case 'muroInterno':
      return TipoTratto.muroInterno;
    default:
      return TipoTratto.linea;
  }
}

String testoTipoTratto(TipoTratto tipo) {
  switch (tipo) {
    case TipoTratto.linea:
      return 'linea';
    case TipoTratto.muroEsterno:
      return 'muroEsterno';
    case TipoTratto.muroInterno:
      return 'muroInterno';
  }
}

/// Spessore del muro sulla lavagna, alla vista normale.
/// Con lo zoom questo spessore cresce o diminuisce insieme al disegno.
double spessoreTratto(TipoTratto tipo) {
  switch (tipo) {
    case TipoTratto.linea:
      return 3;
    case TipoTratto.muroInterno:
      return 10;
    case TipoTratto.muroEsterno:
      return 18;
  }
}

/// Spessore vero proposto se il muro non ne ha ancora uno.
/// Esterno 30 cm, interno 10 cm.
double spessoreMetriPredefinito(TipoTratto tipo) {
  switch (tipo) {
    case TipoTratto.muroEsterno:
      return 0.30;
    case TipoTratto.muroInterno:
      return 0.10;
    case TipoTratto.linea:
      return 0;
  }
}

/// Scrive i metri con la virgola, come le altre misure: 0,30.
String testoSpessoreMetri(double metri) {
  return metri.toStringAsFixed(2).replaceAll('.', ',');
}

/// Legge 0,30 oppure 0.30. Se il testo non va bene, torna null.
double? leggiSpessoreMetri(String testo) {
  final pulito = testo.trim().replaceAll(',', '.');
  final valore = double.tryParse(pulito);
  if (valore == null || valore <= 0) return null;
  return valore;
}

/// Una linea oppure un muro, fatto di punti.
class TrattoLavagna {
  TrattoLavagna({
    required this.punti,
    this.tipo = TipoTratto.linea,
    this.spessoreMetri,
  });

  List<PuntoLavagna> punti;
  TipoTratto tipo;

  /// Spessore vero del muro, in metri. Manca sulle linee e sui muri vecchi.
  double? spessoreMetri;

  Map<String, dynamic> toJson() => {
    'tipo': testoTipoTratto(tipo),
    'punti': punti.map((punto) => punto.toJson()).toList(),
    if (spessoreMetri != null) 'spessoreMetri': spessoreMetri,
  };

  factory TrattoLavagna.fromJson(dynamic json) {
    // Le lavagne di prima salvavano solo l'elenco dei punti.
    if (json is List) {
      return TrattoLavagna(
        punti: json
            .map((punto) => PuntoLavagna.fromJson(punto as Map<String, dynamic>))
            .toList(),
      );
    }

    final mappa = json as Map<String, dynamic>;
    final puntiJson = mappa['punti'] as List<dynamic>? ?? [];
    return TrattoLavagna(
      tipo: tipoTrattoDaTesto(mappa['tipo'] as String?),
      spessoreMetri: (mappa['spessoreMetri'] as num?)?.toDouble(),
      punti: puntiJson
          .map((punto) => PuntoLavagna.fromJson(punto as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Grandezza del testo libero alla vista normale.
/// Con lo zoom il testo cresce o diminuisce insieme al disegno.
const double corpoTestoLavagna = 16;

/// Un testo libero scritto sulla lavagna.
/// x e y sono l'angolo in alto a sinistra, da 0 a 1.
class TestoLavagna {
  TestoLavagna({required this.testo, required this.x, required this.y});

  String testo;
  double x;
  double y;

  Map<String, dynamic> toJson() => {'testo': testo, 'x': x, 'y': y};

  factory TestoLavagna.fromJson(Map<String, dynamic> json) {
    return TestoLavagna(
      testo: json['testo'] as String? ?? '',
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Un'apertura dentro lo spessore di un muro.
/// I due punti stanno sul centro del muro, da 0 a 1.
class AperturaLavagna {
  AperturaLavagna({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.spessore,
    required this.tipo,
    required this.larghezza,
    required this.altezza,
    required this.davanzale,
  });

  double x1;
  double y1;
  double x2;
  double y2;
  double spessore;
  String tipo;
  String larghezza;
  String altezza;
  String davanzale;

  Map<String, dynamic> toJson() => {
    'x1': x1,
    'y1': y1,
    'x2': x2,
    'y2': y2,
    'spessore': spessore,
    'tipo': tipo,
    'larghezza': larghezza,
    'altezza': altezza,
    'davanzale': davanzale,
  };

  factory AperturaLavagna.fromJson(Map<String, dynamic> json) {
    return AperturaLavagna(
      x1: (json['x1'] as num?)?.toDouble() ?? 0,
      y1: (json['y1'] as num?)?.toDouble() ?? 0,
      x2: (json['x2'] as num?)?.toDouble() ?? 0,
      y2: (json['y2'] as num?)?.toDouble() ?? 0,
      spessore: (json['spessore'] as num?)?.toDouble() ?? 10,
      tipo: json['tipo'] as String? ?? 'F',
      larghezza: json['larghezza'] as String? ?? '',
      altezza: json['altezza'] as String? ?? '',
      davanzale: json['davanzale'] as String? ?? '',
    );
  }
}

/// Sigla piccola: F1, F2, PF1, P1, e così via.
String siglaApertura(List<AperturaLavagna> aperture, int indice) {
  final tipo = aperture[indice].tipo;
  var numero = 0;
  for (var i = 0; i <= indice; i++) {
    if (aperture[i].tipo == tipo) numero++;
  }
  return '$tipo$numero';
}

/// Una riga della tabella: da un punto a un altro, con distanza scritta a mano.
class MisuraLavagna {
  MisuraLavagna({
    required this.punto,
    required this.altroPunto,
    required this.distanza,
  });

  String punto;
  String altroPunto;
  String distanza;

  Map<String, dynamic> toJson() => {
    'punto': punto,
    'altroPunto': altroPunto,
    'distanza': distanza,
  };

  factory MisuraLavagna.fromJson(Map<String, dynamic> json) {
    return MisuraLavagna(
      punto: json['punto'] as String? ?? '',
      altroPunto: json['altroPunto'] as String? ?? '',
      distanza: json['distanza'] as String? ?? '',
    );
  }
}

/// Immagine sotto il disegno, per esempio la pianta di un appartamento.
/// Qui ci sono solo posizione e trasparenza: l'immagine è salvata a parte.
/// Usa le stesse proporzioni dei muri, così restano sempre allineati.
class SfondoLavagna {
  SfondoLavagna({
    required this.id,
    required this.x,
    required this.y,
    required this.larghezza,
    required this.altezza,
    this.opacita = 0.6,
  });

  final String id;
  final double x;
  final double y;
  final double larghezza;
  final double altezza;

  /// 1 è pieno, vicino a 0 è quasi invisibile.
  double opacita;

  Map<String, dynamic> toJson() => {
    'id': id,
    'x': x,
    'y': y,
    'larghezza': larghezza,
    'altezza': altezza,
    'opacita': opacita,
  };

  static SfondoLavagna? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    return SfondoLavagna(
      id: json['id'] as String,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      larghezza: (json['larghezza'] as num).toDouble(),
      altezza: (json['altezza'] as num).toDouble(),
      opacita: (json['opacita'] as num?)?.toDouble() ?? 0.6,
    );
  }
}

/// Tutto quello che si salva della lavagna.
class DatiLavagna {
  DatiLavagna({
    List<TrattoLavagna>? tratti,
    List<PuntoNumerato>? punti,
    List<MisuraLavagna>? misure,
    List<TestoLavagna>? testi,
    List<AperturaLavagna>? aperture,
    this.sfondo,
    this.foglioLargo,
    this.foglioAlto,
  }) : tratti = tratti ?? [],
       punti = punti ?? [],
       misure = misure ?? [],
       testi = testi ?? [],
       aperture = aperture ?? [];

  final List<TrattoLavagna> tratti;
  final List<PuntoNumerato> punti;
  final List<MisuraLavagna> misure;
  final List<TestoLavagna> testi;
  final List<AperturaLavagna> aperture;
  SfondoLavagna? sfondo;

  /// Misura fissa del foglio, decisa quando si importa uno sfondo.
  /// Così la pianta non si deforma se cambia lo schermo.
  /// Se manca, il foglio è grande come lo schermo.
  double? foglioLargo;
  double? foglioAlto;

  Map<String, dynamic> toJson() => {
    if (sfondo != null) 'sfondo': sfondo!.toJson(),
    if (foglioLargo != null) 'foglioLargo': foglioLargo,
    if (foglioAlto != null) 'foglioAlto': foglioAlto,
    'tratti': tratti.map((tratto) => tratto.toJson()).toList(),
    'punti': punti.map((punto) => punto.toJson()).toList(),
    'misure': misure.map((misura) => misura.toJson()).toList(),
    'testi': testi.map((testo) => testo.toJson()).toList(),
    'aperture': aperture.map((apertura) => apertura.toJson()).toList(),
  };

  factory DatiLavagna.fromJson(Map<String, dynamic> json) {
    final trattiJson = json['tratti'] as List<dynamic>? ?? [];
    final puntiJson = json['punti'] as List<dynamic>? ?? [];
    final misureJson = json['misure'] as List<dynamic>? ?? [];
    final testiJson = json['testi'] as List<dynamic>? ?? [];
    final apertureJson = json['aperture'] as List<dynamic>? ?? [];

    return DatiLavagna(
      sfondo: SfondoLavagna.fromJson(json['sfondo'] as Map<String, dynamic>?),
      foglioLargo: (json['foglioLargo'] as num?)?.toDouble(),
      foglioAlto: (json['foglioAlto'] as num?)?.toDouble(),
      tratti: trattiJson.map(TrattoLavagna.fromJson).toList(),
      punti: puntiJson
          .map((punto) => PuntoNumerato.fromJson(punto as Map<String, dynamic>))
          .toList(),
      misure: misureJson
          .map(
            (misura) => MisuraLavagna.fromJson(misura as Map<String, dynamic>),
          )
          .toList(),
      testi: testiJson
          .map((testo) => TestoLavagna.fromJson(testo as Map<String, dynamic>))
          .toList(),
      aperture: apertureJson
          .map(
            (apertura) =>
                AperturaLavagna.fromJson(apertura as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

/// Una lavagna, con il suo nome e i suoi punti.
class SchedaLavagna {
  SchedaLavagna({
    required this.id,
    required this.nome,
    DatiLavagna? dati,
  }) : dati = dati ?? DatiLavagna();

  String id;
  String nome;
  DatiLavagna dati;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nome': nome,
    'dati': dati.toJson(),
  };

  factory SchedaLavagna.fromJson(Map<String, dynamic> json) {
    return SchedaLavagna(
      id: json['id'] as String? ?? nuovoIdLavagna(),
      nome: json['nome'] as String? ?? 'Lavagna',
      dati: DatiLavagna.fromJson(
        json['dati'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
    );
  }
}

/// Elenco delle lavagne salvate e lavagna aperta adesso.
class ArchivioLavagne {
  ArchivioLavagne({required this.attiva, required this.lavagne});

  String attiva;
  final List<SchedaLavagna> lavagne;

  SchedaLavagna get schedaAttiva {
    for (final scheda in lavagne) {
      if (scheda.id == attiva) return scheda;
    }
    return lavagne.first;
  }

  Map<String, dynamic> toJson() => {
    'attiva': attiva,
    'lavagne': lavagne.map((scheda) => scheda.toJson()).toList(),
  };

  factory ArchivioLavagne.fromJson(Map<String, dynamic> json) {
    final elenco = (json['lavagne'] as List<dynamic>? ?? [])
        .map((voce) => SchedaLavagna.fromJson(voce as Map<String, dynamic>))
        .toList();
    if (elenco.isEmpty) return ArchivioLavagne.vuoto();
    return ArchivioLavagne(
      attiva: json['attiva'] as String? ?? elenco.first.id,
      lavagne: elenco,
    );
  }

  factory ArchivioLavagne.vuoto() {
    final prima = SchedaLavagna(id: '1', nome: 'Lavagna 1');
    return ArchivioLavagne(attiva: prima.id, lavagne: [prima]);
  }
}

String nuovoIdLavagna() => DateTime.now().microsecondsSinceEpoch.toString();

/// Nome libero: Lavagna 1, Lavagna 2, e così via.
String prossimoNomeLavagna(List<SchedaLavagna> lavagne) {
  var numero = 1;
  while (lavagne.any((scheda) => scheda.nome == 'Lavagna $numero')) {
    numero++;
  }
  return 'Lavagna $numero';
}

/// Salva e rilegge le lavagne sul telefono.
class ArchivioLavagna {
  static const String chiaveVecchia = 'lavagna_rilievo';
  static const String chiave = 'lavagne_rilievo';

  static Future<ArchivioLavagne> caricaElenco() async {
    final prefs = await SharedPreferences.getInstance();
    final testo = prefs.getString(chiave);
    if (testo != null && testo.isNotEmpty) {
      try {
        return ArchivioLavagne.fromJson(
          jsonDecode(testo) as Map<String, dynamic>,
        );
      } catch (_) {
        return ArchivioLavagne.vuoto();
      }
    }

    // La lavagna di prima diventa la prima dell'elenco.
    final vecchio = prefs.getString(chiaveVecchia);
    if (vecchio != null && vecchio.isNotEmpty) {
      try {
        final dati = DatiLavagna.fromJson(
          jsonDecode(vecchio) as Map<String, dynamic>,
        );
        final archivio = ArchivioLavagne(
          attiva: '1',
          lavagne: [SchedaLavagna(id: '1', nome: 'Lavagna 1', dati: dati)],
        );
        await salvaElenco(archivio);
        await prefs.remove(chiaveVecchia);
        return archivio;
      } catch (_) {
        return ArchivioLavagne.vuoto();
      }
    }

    return ArchivioLavagne.vuoto();
  }

  static Future<void> salvaElenco(ArchivioLavagne archivio) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chiave, jsonEncode(archivio.toJson()));
  }
}
