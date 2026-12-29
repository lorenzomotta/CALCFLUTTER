import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Un punto dello schizzo, con coordinate da 0 a 1.
/// Così il disegno resta uguale anche se cambia la grandezza dello schermo.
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

/// Tutto quello che si salva della lavagna.
class DatiLavagna {
  DatiLavagna({
    List<List<PuntoLavagna>>? tratti,
    List<PuntoNumerato>? punti,
    List<MisuraLavagna>? misure,
  }) : tratti = tratti ?? [],
       punti = punti ?? [],
       misure = misure ?? [];

  final List<List<PuntoLavagna>> tratti;
  final List<PuntoNumerato> punti;
  final List<MisuraLavagna> misure;

  Map<String, dynamic> toJson() => {
    'tratti': tratti
        .map((tratto) => tratto.map((punto) => punto.toJson()).toList())
        .toList(),
    'punti': punti.map((punto) => punto.toJson()).toList(),
    'misure': misure.map((misura) => misura.toJson()).toList(),
  };

  factory DatiLavagna.fromJson(Map<String, dynamic> json) {
    final trattiJson = json['tratti'] as List<dynamic>? ?? [];
    final puntiJson = json['punti'] as List<dynamic>? ?? [];
    final misureJson = json['misure'] as List<dynamic>? ?? [];

    return DatiLavagna(
      tratti: trattiJson.map((tratto) {
        return (tratto as List<dynamic>)
            .map(
              (punto) => PuntoLavagna.fromJson(punto as Map<String, dynamic>),
            )
            .toList();
      }).toList(),
      punti: puntiJson
          .map((punto) => PuntoNumerato.fromJson(punto as Map<String, dynamic>))
          .toList(),
      misure: misureJson
          .map(
            (misura) => MisuraLavagna.fromJson(misura as Map<String, dynamic>),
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
