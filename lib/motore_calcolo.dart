/// Motore di calcolo: legge un'espressione scritta e ne restituisce il risultato.
///
/// Esempi accettati:
/// - (3,2*5,2)+10
/// - 200+10%
/// - 50*3,5
library;

class RisultatoCalcolo {
  const RisultatoCalcolo.ok(this.valore) : errore = null;
  const RisultatoCalcolo.errore(this.errore) : valore = null;

  final double? valore;
  final String? errore;

  bool get riuscito => errore == null && valore != null;
}

class MotoreCalcolo {
  /// Calcola un'espressione. Usa la virgola oppure il punto per i decimali.
  static RisultatoCalcolo calcola(String espressione) {
    final testo = _normalizza(espressione);
    if (testo.isEmpty) {
      return const RisultatoCalcolo.errore('Espressione vuota');
    }

    try {
      final parser = _Parser(testo);
      final valore = parser.leggiEspressione();
      parser.controllaFine();
      if (valore.isNaN || valore.isInfinite) {
        return const RisultatoCalcolo.errore('Risultato non valido');
      }
      return RisultatoCalcolo.ok(valore);
    } on _ErroreParser catch (e) {
      return RisultatoCalcolo.errore(e.messaggio);
    }
  }

  /// Mostra un numero all'italiana: 1234.5 con 2 decimali diventa 1.234,50
  static String formatta(double valore, int decimali) {
    final negativo = valore < 0;
    final assoluto = valore.abs();
    final fisso = assoluto.toStringAsFixed(decimali);
    final parti = fisso.split('.');
    final intero = _migliaia(parti[0]);
    final decimaliTesto = parti.length > 1 ? parti[1] : '';
    final segno = negativo ? '-' : '';
    if (decimali <= 0) {
      return '$segno$intero';
    }
    return '$segno$intero,$decimaliTesto';
  }

  /// Trasforma un risultato in testo da rimettere nell'espressione.
  static String valorePerEspressione(double valore, int decimali) {
    return formatta(valore, decimali).replaceAll('.', '');
  }

  static String _normalizza(String espressione) {
    return espressione
        .trim()
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('x', '*')
        .replaceAll('X', '*')
        .replaceAll('÷', '/')
        .replaceAll(':', '/')
        .replaceAll('−', '-')
        .replaceAll(',', '.');
  }

  static String _migliaia(String cifre) {
    final buffer = StringBuffer();
    for (var i = 0; i < cifre.length; i++) {
      final rimanenti = cifre.length - i;
      buffer.write(cifre[i]);
      if (rimanenti > 1 && rimanenti % 3 == 1) {
        buffer.write('.');
      }
    }
    return buffer.toString();
  }
}

class _ErroreParser implements Exception {
  _ErroreParser(this.messaggio);
  final String messaggio;
}

class _Valore {
  _Valore(this.numero, {this.percentuale = false});
  final double numero;
  final bool percentuale;
}

class _Parser {
  _Parser(this.testo);

  final String testo;
  int posizione = 0;

  double leggiEspressione() {
    var sinistra = leggiTermine();

    while (true) {
      if (_guarda('+')) {
        posizione++;
        final destra = leggiTermine();
        sinistra = _Valore(sinistra.numero + _applicaPercentuale(sinistra, destra));
      } else if (_guarda('-')) {
        posizione++;
        final destra = leggiTermine();
        sinistra = _Valore(sinistra.numero - _applicaPercentuale(sinistra, destra));
      } else {
        break;
      }
    }

    return sinistra.numero;
  }

  _Valore leggiTermine() {
    var sinistra = leggiFattore();

    while (true) {
      if (_guarda('*')) {
        posizione++;
        final destra = leggiFattore();
        sinistra = _Valore(sinistra.numero * destra.numero);
      } else if (_guarda('/')) {
        posizione++;
        final destra = leggiFattore();
        if (destra.numero == 0) {
          throw _ErroreParser('Divisione per zero');
        }
        sinistra = _Valore(sinistra.numero / destra.numero);
      } else {
        break;
      }
    }

    return sinistra;
  }

  _Valore leggiFattore() {
    if (_guarda('+')) {
      posizione++;
      return leggiFattore();
    }
    if (_guarda('-')) {
      posizione++;
      final valore = leggiFattore();
      return _Valore(-valore.numero, percentuale: valore.percentuale);
    }
    if (_guarda('(')) {
      posizione++;
      final dentro = leggiEspressione();
      if (!_guarda(')')) {
        throw _ErroreParser('Manca una parentesi chiusa');
      }
      posizione++;
      return _conPercentuale(_Valore(dentro));
    }
    return _conPercentuale(_leggiNumero());
  }

  _Valore _leggiNumero() {
    final inizio = posizione;
    var punti = 0;
    while (posizione < testo.length) {
      final c = testo[posizione];
      if (c == '.') {
        punti++;
        if (punti > 1) {
          throw _ErroreParser('Numero non valido');
        }
        posizione++;
      } else if (_eCifra(c)) {
        posizione++;
      } else {
        break;
      }
    }

    if (inizio == posizione) {
      throw _ErroreParser('Espressione incompleta');
    }

    final pezzo = testo.substring(inizio, posizione);
    if (pezzo == '.') {
      throw _ErroreParser('Numero non valido');
    }
    return _Valore(double.parse(pezzo));
  }

  _Valore _conPercentuale(_Valore valore) {
    if (_guarda('%')) {
      posizione++;
      return _Valore(valore.numero / 100, percentuale: true);
    }
    return valore;
  }

  /// Con + e - la percentuale si calcola sul numero di sinistra.
  /// Esempio: 200+10% diventa 200+20.
  double _applicaPercentuale(_Valore sinistra, _Valore destra) {
    if (destra.percentuale) {
      return sinistra.numero * destra.numero;
    }
    return destra.numero;
  }

  void controllaFine() {
    if (posizione < testo.length) {
      throw _ErroreParser('Espressione non valida');
    }
  }

  bool _guarda(String carattere) {
    return posizione < testo.length && testo[posizione] == carattere;
  }

  bool _eCifra(String c) {
    return c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
  }
}
