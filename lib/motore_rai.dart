/// Calcolo RAI: stesse formule del file HTML di riferimento.
library;

class AperturaCalcolata {
  const AperturaCalcolata({
    required this.htot,
    required this.l2,
    required this.terzo,
    required this.intero,
    required this.area,
  });

  final double htot;
  final double l2;
  final double terzo;
  final double intero;
  final double area;
}

class MotoreRai {
  static double parseIT(String valore) {
    final testo = valore.trim().replaceAll(',', '.');
    if (testo.isEmpty) return 0;
    return double.tryParse(testo) ?? 0;
  }

  static String formatIT(double numero, [int decimali = 2]) {
    return numero.toStringAsFixed(decimali).replaceAll('.', ',');
  }

  /// Calcola una singola apertura.
  static AperturaCalcolata calcolaApertura({
    required String larghezza,
    required String altezza,
    required String hdavanzale,
    required String imposta,
    required String sporgenza,
  }) {
    final l = parseIT(larghezza);
    final h = parseIT(altezza);
    final davanzale = parseIT(hdavanzale);
    final imp = parseIT(imposta);
    final spor = parseIT(sporgenza);

    final htot = h + davanzale + imp;
    final l2 = l / 2;
    var unterzo = h / 3;
    double intero;

    if (davanzale > 0) {
      if (davanzale <= 0.6) {
        intero = h - (unterzo + 0.6);
      } else {
        intero = h - unterzo;
      }
    } else {
      intero = (h - 0.6) - unterzo;
    }

    if (spor >= 1.21) {
      unterzo = (spor / 2) - imp;
      if (unterzo > h) unterzo = h;
    } else {
      unterzo = 0;
    }

    if (davanzale > 0) {
      if (davanzale <= 0.6) {
        intero = h - (unterzo + 0.6);
      } else {
        intero = h - unterzo;
      }
    } else {
      intero = (h - 0.6) - unterzo;
    }

    if (intero < 0) {
      unterzo = unterzo + intero;
      intero = 0;
    }

    final area = l > 0 ? l * (intero + (unterzo / 3)) : 0.0;

    return AperturaCalcolata(
      htot: htot,
      l2: l2,
      terzo: unterzo,
      intero: intero,
      area: area,
    );
  }

  /// Rapporto = superficie locale / area finestrata totale.
  static double calcolaRapporto(double superficieLocale, double areaTotale) {
    if (areaTotale <= 0) return 0;
    return superficieLocale / areaTotale;
  }

  /// Nel file HTML il rapporto è verificato se NON è maggiore di quello richiesto.
  static bool rapportoVerificato(double rapporto, double rapportoRichiesto) {
    return !(rapporto > rapportoRichiesto);
  }
}
