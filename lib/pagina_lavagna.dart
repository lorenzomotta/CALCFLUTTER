import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import 'campo_giallo_lavagna.dart';
import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';
import 'lavagna_disegno.dart';
import 'pdf_lavagna.dart';

enum ModoLavagna { disegna, punto, misura, seziona, cancella, sposta, verifica }

/// Schermata della lavagna: linee dritte, punti numerati e tabella delle distanze.
class PaginaLavagna extends StatefulWidget {
  const PaginaLavagna({super.key});

  @override
  State<PaginaLavagna> createState() => _PaginaLavagnaState();
}

class _PaginaLavagnaState extends State<PaginaLavagna> {
  ArchivioLavagne _archivio = ArchivioLavagne.vuoto();
  DatiLavagna _dati = DatiLavagna();
  ModoLavagna _modo = ModoLavagna.disegna;
  final List<PuntoLavagna> _trattoInCorso = [];
  PuntoNumerato? _primoPuntoMisura;
  int? _puntoVerifica;
  bool _pronto = false;

  double _scala = 1;
  Offset _spostamento = Offset.zero;
  Size _areaTela = Size.zero;

  final Map<int, Offset> _dita = {};
  Offset? _inizioTocco;
  bool _pizzicoAttivo = false;
  double _distanzaDitaInizio = 1;
  double _scalaInizio = 1;
  Offset _spostamentoInizio = Offset.zero;
  Offset _focaleInizio = Offset.zero;
  AggancioLavagna? _aggancioInizio;
  AggancioLavagna? _aggancioFine;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final archivio = await ArchivioLavagna.caricaElenco();
    if (!mounted) return;
    setState(() {
      _archivio = archivio;
      _dati = archivio.schedaAttiva.dati;
      _pronto = true;
    });
  }

  Future<void> _salva() async {
    await ArchivioLavagna.salvaElenco(_archivio);
  }

  void _apriScheda(SchedaLavagna scheda) {
    _archivio.attiva = scheda.id;
    _dati = scheda.dati;
    _modo = ModoLavagna.disegna;
    _trattoInCorso.clear();
    _primoPuntoMisura = null;
    _puntoVerifica = null;
    _scala = 1;
    _spostamento = Offset.zero;
    _annullaDisegnoInCorso();
  }

  Future<void> _nuovaLavagna() async {
    final scheda = SchedaLavagna(
      id: nuovoIdLavagna(),
      nome: prossimoNomeLavagna(_archivio.lavagne),
    );
    setState(() {
      _archivio.lavagne.add(scheda);
      _apriScheda(scheda);
    });
    await _salva();
  }

  Future<void> _scegliLavagna() async {
    final scelta = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Le tue lavagne'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final scheda in _archivio.lavagne)
                  ListTile(
                    title: Text(scheda.nome),
                    trailing: scheda.id == _archivio.attiva
                        ? const Icon(Icons.check, color: Color(0xFF0066CC))
                        : null,
                    onTap: () => Navigator.pop(context, scheda.id),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'elimina'),
              child: const Text('Elimina questa'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        );
      },
    );
    if (!mounted || scelta == null) return;
    if (scelta == 'elimina') {
      await _eliminaLavagna();
      return;
    }
    if (scelta == _archivio.attiva) return;

    final scheda = _archivio.lavagne.firstWhere((voce) => voce.id == scelta);
    setState(() => _apriScheda(scheda));
    await _salva();
  }

  Future<void> _rinominaLavagna() async {
    final controller = TextEditingController(
      text: _archivio.schedaAttiva.nome,
    );
    final nome = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Nome della lavagna'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nome',
              hintText: 'Esempio: Cucina',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Salva'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });
    if (nome == null || nome.isEmpty || !mounted) return;
    setState(() => _archivio.schedaAttiva.nome = nome);
    await _salva();
  }

  Future<void> _eliminaLavagna() async {
    final nome = _archivio.schedaAttiva.nome;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Elimina lavagna'),
          content: Text('Vuoi eliminare $nome, con disegno, punti e tabella?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sì'),
            ),
          ],
        );
      },
    );
    if (conferma != true || !mounted) return;

    setState(() {
      if (_archivio.lavagne.length == 1) {
        _archivio.schedaAttiva.dati = DatiLavagna();
        _archivio.schedaAttiva.nome = 'Lavagna 1';
        _apriScheda(_archivio.schedaAttiva);
      } else {
        final id = _archivio.attiva;
        _archivio.lavagne.removeWhere((scheda) => scheda.id == id);
        _apriScheda(_archivio.lavagne.first);
      }
    });
    await _salva();
  }

  int get _prossimoNumero {
    if (_dati.punti.isEmpty) return 1;
    return _dati.punti
            .map((punto) => punto.numero)
            .reduce((a, b) => a > b ? a : b) +
        1;
  }

  Offset _schermoATela(Offset locale) {
    return (locale - _spostamento) / _scala;
  }

  PuntoLavagna _puntoDaTocco(Offset locale, Size area) {
    final tela = _schermoATela(locale);
    final x = (tela.dx / area.width).clamp(0.0, 1.0);
    final y = (tela.dy / area.height).clamp(0.0, 1.0);
    return PuntoLavagna(x: x, y: y);
  }

  /// Se il dito è vicino a un vertice o a una linea, restituisce quel punto.
  ({PuntoLavagna punto, AggancioLavagna? aggancio}) _puntoMagnetico(
    Offset locale,
  ) {
    final libero = _puntoDaTocco(locale, _areaTela);
    if (_areaTela == Size.zero) {
      return (punto: libero, aggancio: null);
    }

    final tocco = Offset(libero.x * _areaTela.width, libero.y * _areaTela.height);
    final aggancio = trovaAggancio(
      tocco: tocco,
      tratti: _dati.tratti,
      punti: _dati.punti,
      area: _areaTela,
      sogliaVertice: 28 / _scala,
      sogliaLinea: 22 / _scala,
    );
    if (aggancio == null) {
      return (punto: libero, aggancio: null);
    }
    return (punto: puntoDaPixel(aggancio.punto, _areaTela), aggancio: aggancio);
  }

  List<PuntoLavagna> get _agganciVisibili {
    return [
      if (_aggancioInizio != null)
        puntoDaPixel(_aggancioInizio!.punto, _areaTela),
      if (_aggancioFine != null) puntoDaPixel(_aggancioFine!.punto, _areaTela),
    ];
  }

  /// Se la linea arriva a metà di un'altra, crea un vertice in quel punto.
  void _creaVerticeDiContatto(PuntoLavagna punto) {
    if (_dati.tratti.length < 2) return;
    final precedenti = _dati.tratti.sublist(0, _dati.tratti.length - 1);
    final colpo = lineaPiuVicina(
      tratti: precedenti,
      tocco: puntoInPixel(punto, _areaTela),
      area: _areaTela,
      soglia: 1.5,
    );
    if (colpo == null) return;

    final pezzi = spezzaTratto(
      tratto: precedenti[colpo.indiceTratto],
      colpo: colpo,
      area: _areaTela,
      margine: 4,
    );
    if (pezzi == null) return;

    _dati.tratti.removeAt(colpo.indiceTratto);
    _dati.tratti.insertAll(colpo.indiceTratto, pezzi);
  }

  PuntoNumerato? _puntoVicino(Offset locale, Size area) {
    final tela = _schermoATela(locale);
    PuntoNumerato? trovato;
    var distanzaMinima = 32.0;
    for (final punto in _dati.punti) {
      final dx = punto.x * area.width * _scala - tela.dx * _scala;
      final dy = punto.y * area.height * _scala - tela.dy * _scala;
      final distanza = Offset(dx, dy).distance;
      if (distanza < distanzaMinima) {
        distanzaMinima = distanza;
        trovato = punto;
      }
    }
    return trovato;
  }

  ColpoLinea? _lineaSottoIlDito(Offset locale, Size area) {
    return lineaPiuVicina(
      tratti: _dati.tratti,
      tocco: _schermoATela(locale),
      area: area,
      soglia: 24 / _scala,
    );
  }

  bool _stessoNumero(String testo, int numero) {
    final pulito = testo.trim();
    if (pulito == '$numero') return true;
    return int.tryParse(pulito) == numero;
  }

  /// Punti che hanno già una distanza scritta rispetto al punto scelto.
  Set<int> get _puntiCollegati {
    final scelto = _puntoVerifica;
    if (scelto == null) return {};

    final collegati = <int>{};
    for (final misura in _dati.misure) {
      if (misura.distanza.trim().isEmpty) continue;

      final primo = misura.punto.trim();
      final secondo = misura.altroPunto.trim();
      if (_stessoNumero(primo, scelto)) {
        final altro = int.tryParse(secondo);
        if (altro != null && altro != scelto) collegati.add(altro);
      } else if (_stessoNumero(secondo, scelto)) {
        final altro = int.tryParse(primo);
        if (altro != null && altro != scelto) collegati.add(altro);
      }
    }
    return collegati;
  }

  void _verificaPunto(Offset locale, Size area) {
    final punto = _puntoVicino(locale, area);
    setState(() {
      _puntoVerifica = punto?.numero;
    });
  }

  Future<void> _gestisciTocco(Offset locale, Size area) async {
    if (_modo == ModoLavagna.verifica) {
      _verificaPunto(locale, area);
      return;
    }
    if (_modo == ModoLavagna.punto || _modo == ModoLavagna.misura) {
      await _gestisciToccoPunto(locale, area);
      return;
    }
    if (_modo == ModoLavagna.seziona) {
      await _sezionaLinea(locale, area);
      return;
    }
    if (_modo == ModoLavagna.cancella) {
      await _cancellaLinea(locale, area);
    }
  }

  Future<void> _gestisciToccoPunto(Offset locale, Size area) async {
    final esistente = _puntoVicino(locale, area);

    if (_modo == ModoLavagna.misura) {
      await _gestisciMisura(esistente);
      return;
    }

    if (esistente != null) {
      await _modificaPunto(esistente);
      return;
    }

    final posizione = _puntoDaTocco(locale, area);
    setState(() {
      _dati.punti.add(
        PuntoNumerato(numero: _prossimoNumero, x: posizione.x, y: posizione.y),
      );
    });
    await _salva();
  }

  Future<void> _gestisciMisura(PuntoNumerato? punto) async {
    if (punto == null) {
      // Se hai già scelto il primo punto, un tocco a vuoto non lo cancella.
      return;
    }

    if (_primoPuntoMisura == null) {
      setState(() => _primoPuntoMisura = punto);
      return;
    }

    if (_primoPuntoMisura!.numero == punto.numero) {
      return;
    }

    final primo = _primoPuntoMisura!;
    final distanza = await _chiediDistanza(primo.numero, punto.numero);
    if (!mounted) return;

    setState(() => _primoPuntoMisura = null);
    if (distanza == null) return;

    setState(() {
      _dati.misure.add(
        MisuraLavagna(
          punto: '${primo.numero}',
          altroPunto: '${punto.numero}',
          distanza: distanza,
        ),
      );
    });
    await _salva();
  }

  Future<void> _sezionaLinea(Offset locale, Size area) async {
    final colpo = _lineaSottoIlDito(locale, area);
    if (colpo == null) return;

    final pezzi = spezzaTratto(
      tratto: _dati.tratti[colpo.indiceTratto],
      colpo: colpo,
      area: area,
      margine: 12 / _scala,
    );
    if (pezzi == null) return;

    setState(() {
      _dati.tratti.removeAt(colpo.indiceTratto);
      _dati.tratti.insertAll(colpo.indiceTratto, pezzi);
    });
    await _salva();
  }

  Future<void> _cancellaLinea(Offset locale, Size area) async {
    final colpo = _lineaSottoIlDito(locale, area);
    if (colpo == null) return;

    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancella linea'),
          content: const Text('Vuoi cancellare questa linea?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sì'),
            ),
          ],
        );
      },
    );
    if (conferma != true || !mounted) return;

    setState(() => _dati.tratti.removeAt(colpo.indiceTratto));
    await _salva();
  }

  Future<String?> _chiediDistanza(int punto, int altroPunto) async {
    final controller = TextEditingController();
    final distanza = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Distanza tra $punto e $altroPunto'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9,\.]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Distanza in metri',
              hintText: 'Esempio: 4,20',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Salva'),
            ),
          ],
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });

    if (distanza == null || distanza.isEmpty) return null;
    return distanza;
  }

  Future<void> _modificaPunto(PuntoNumerato punto) async {
    final controller = TextEditingController(text: '${punto.numero}');
    final azione = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Punto'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Numero del punto'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'elimina'),
              child: const Text('Elimina'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'annulla'),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'salva'),
              child: const Text('Salva'),
            ),
          ],
        );
      },
    );

    final testo = controller.text.trim();
    // Il dialogo si chiude ancora un attimo: il controller si puo togliere solo dopo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });

    if (azione == 'elimina') {
      setState(() => _dati.punti.remove(punto));
      await _salva();
    } else if (azione == 'salva') {
      final numero = int.tryParse(testo);
      if (numero != null && numero > 0) {
        setState(() => punto.numero = numero);
        await _salva();
      }
    }
  }

  Future<void> _annullaUltimo() async {
    setState(() {
      if (_modo == ModoLavagna.misura && _primoPuntoMisura != null) {
        _primoPuntoMisura = null;
      } else if (_modo == ModoLavagna.verifica && _puntoVerifica != null) {
        _puntoVerifica = null;
      } else if (_modo == ModoLavagna.punto && _dati.punti.isNotEmpty) {
        _dati.punti.removeLast();
      } else if (_dati.tratti.isNotEmpty) {
        _dati.tratti.removeLast();
      } else if (_dati.punti.isNotEmpty) {
        _dati.punti.removeLast();
      } else if (_dati.misure.isNotEmpty) {
        _dati.misure.removeLast();
      }
    });
    await _salva();
  }

  Future<void> _cancellaTutto() async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancella disegno'),
          content: const Text(
            'Vuoi cancellare disegno, punti e tabella di questa lavagna?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sì'),
            ),
          ],
        );
      },
    );
    if (conferma != true) return;
    setState(() {
      _dati = DatiLavagna();
      _archivio.schedaAttiva.dati = _dati;
      _trattoInCorso.clear();
      _primoPuntoMisura = null;
      _puntoVerifica = null;
      _scala = 1;
      _spostamento = Offset.zero;
    });
    await _salva();
  }

  Future<void> _aggiungiRiga() async {
    setState(() {
      _dati.misure.add(MisuraLavagna(punto: '', altroPunto: '', distanza: ''));
    });
    await _salva();
  }

  Future<void> _eliminaRiga(int indice) async {
    setState(() => _dati.misure.removeAt(indice));
    await _salva();
  }

  void _annullaDisegnoInCorso() {
    _trattoInCorso.clear();
    _aggancioInizio = null;
    _aggancioFine = null;
  }

  void _cambiaModo(ModoLavagna modo) {
    setState(() {
      _modo = modo;
      _annullaDisegnoInCorso();
      if (modo != ModoLavagna.misura) {
        _primoPuntoMisura = null;
      }
      if (modo != ModoLavagna.verifica) {
        _puntoVerifica = null;
      }
    });
  }

  void _cambiaZoom(double fattore) {
    if (_areaTela == Size.zero) return;
    final centro = Offset(_areaTela.width / 2, _areaTela.height / 2);
    final nuovaScala = limitaScala(_scala * fattore);
    setState(() {
      _spostamento = limitaSpostamento(
        spostamento: spostamentoDopoZoom(
          focale: centro,
          spostamento: _spostamento,
          scalaPrima: _scala,
          scalaDopo: nuovaScala,
        ),
        scala: nuovaScala,
        area: _areaTela,
      );
      _scala = nuovaScala;
    });
  }

  void _ripristinaVista() {
    setState(() {
      _scala = 1;
      _spostamento = Offset.zero;
    });
  }

  void _ditoGiu(PointerDownEvent evento) {
    _dita[evento.pointer] = evento.localPosition;
    if (_dita.length == 2) {
      _annullaDisegnoInCorso();
      _iniziaPizzico();
      setState(() {});
      return;
    }
    if (_dita.length != 1) return;

    _inizioTocco = evento.localPosition;
    if (_modo == ModoLavagna.disegna) {
      final magnete = _puntoMagnetico(evento.localPosition);
      final punto = magnete.punto;
      setState(() {
        _aggancioInizio = magnete.aggancio;
        _aggancioFine = magnete.aggancio;
        _trattoInCorso
          ..clear()
          ..add(punto)
          ..add(PuntoLavagna(x: punto.x, y: punto.y));
      });
    }
  }

  void _ditoMuove(PointerMoveEvent evento) {
    if (!_dita.containsKey(evento.pointer)) return;
    _dita[evento.pointer] = evento.localPosition;

    if (_dita.length >= 2) {
      _aggiornaPizzico();
      return;
    }

    if (_pizzicoAttivo) return;

    if (_modo == ModoLavagna.disegna && _trattoInCorso.length == 2) {
      final magnete = _puntoMagnetico(evento.localPosition);
      setState(() {
        _aggancioFine = magnete.aggancio;
        _trattoInCorso[1] = magnete.punto;
      });
      return;
    }

    if (_modo == ModoLavagna.sposta) {
      setState(() {
        _spostamento = limitaSpostamento(
          spostamento: _spostamento + evento.delta,
          scala: _scala,
          area: _areaTela,
        );
      });
    }
  }

  Future<void> _ditoSu(PointerEvent evento) async {
    final posizione = evento.localPosition;
    final unSoloDito = _dita.length == 1;
    _dita.remove(evento.pointer);

    if (_dita.length >= 2) return;
    if (_dita.length == 1) {
      // Dopo lo zoom resta un dito: non iniziare un disegno per sbaglio.
      _annullaDisegnoInCorso();
      setState(() {});
      return;
    }

    final eraPizzico = _pizzicoAttivo;
    _pizzicoAttivo = false;

    if (eraPizzico) {
      _annullaDisegnoInCorso();
      setState(() {});
      return;
    }

    if (_modo == ModoLavagna.disegna) {
      await _finisciLinea();
      return;
    }

    if (!unSoloDito || _inizioTocco == null) return;
    if ((posizione - _inizioTocco!).distance > 12) return;
    await _gestisciTocco(posizione, _areaTela);
  }

  void _iniziaPizzico() {
    final punti = _dita.values.toList();
    _pizzicoAttivo = true;
    _distanzaDitaInizio = (punti[0] - punti[1]).distance;
    if (_distanzaDitaInizio < 1) _distanzaDitaInizio = 1;
    _scalaInizio = _scala;
    _spostamentoInizio = _spostamento;
    _focaleInizio = Offset(
      (punti[0].dx + punti[1].dx) / 2,
      (punti[0].dy + punti[1].dy) / 2,
    );
  }

  void _aggiornaPizzico() {
    final punti = _dita.values.toList();
    if (punti.length < 2) return;

    final distanzaDita = (punti[0] - punti[1]).distance;
    final focale = Offset(
      (punti[0].dx + punti[1].dx) / 2,
      (punti[0].dy + punti[1].dy) / 2,
    );
    final nuovaScala = limitaScala(
      _scalaInizio * distanzaDita / _distanzaDitaInizio,
    );
    final dopoZoom = spostamentoDopoZoom(
      focale: _focaleInizio,
      spostamento: _spostamentoInizio,
      scalaPrima: _scalaInizio,
      scalaDopo: nuovaScala,
    );
    // Se le due dita si spostano insieme, la lavagna segue.
    final spostato = dopoZoom + (focale - _focaleInizio);

    setState(() {
      _scala = nuovaScala;
      _spostamento = limitaSpostamento(
        spostamento: spostato,
        scala: nuovaScala,
        area: _areaTela,
      );
    });
  }

  Future<void> _finisciLinea() async {
    if (_trattoInCorso.length < 2 || _areaTela == Size.zero) {
      setState(_annullaDisegnoInCorso);
      return;
    }

    final inizio = puntoInPixel(_trattoInCorso.first, _areaTela);
    final fine = puntoInPixel(_trattoInCorso.last, _areaTela);
    final lunghezzaSchermo = (fine - inizio).distance * _scala;
    if (lunghezzaSchermo < 8) {
      setState(() {
        _trattoInCorso.clear();
        _aggancioInizio = null;
        _aggancioFine = null;
      });
      return;
    }

    final partenza = PuntoLavagna(
      x: _trattoInCorso.first.x,
      y: _trattoInCorso.first.y,
    );
    final arrivo = PuntoLavagna(
      x: _trattoInCorso.last.x,
      y: _trattoInCorso.last.y,
    );

    setState(() {
      _dati.tratti.add([partenza, arrivo]);
      _creaVerticeDiContatto(partenza);
      _creaVerticeDiContatto(arrivo);
      _trattoInCorso.clear();
      _aggancioInizio = null;
      _aggancioFine = null;
    });
    await _salva();
  }

  Future<void> _salvaPdf() async {
    try {
      final nome = _archivio.schedaAttiva.nome;
      final bytes = await creaPdfLavagna(nome: nome, dati: _dati);
      await Printing.sharePdf(bytes: bytes, filename: nomeFilePdf(nome));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Non riesco a creare il PDF.')),
      );
    }
  }

  String get _aiuto {
    switch (_modo) {
      case ModoLavagna.disegna:
        return 'Trascina una linea dritta. Vicino a un vertice o a una linea si aggancia.';
      case ModoLavagna.punto:
        return 'Tocca per mettere un punto. Tocca un punto per cambiarlo.';
      case ModoLavagna.misura:
        return _primoPuntoMisura == null
            ? 'Tocca il primo punto, poi il secondo.'
            : 'Ora tocca il secondo punto.';
      case ModoLavagna.seziona:
        return 'Tocca una linea per dividerla in due pezzi.';
      case ModoLavagna.cancella:
        return 'Tocca una linea per cancellarla.';
      case ModoLavagna.sposta:
        return 'Trascina con un dito per spostare la lavagna.';
      case ModoLavagna.verifica:
        if (_puntoVerifica == null) {
          return 'Tocca un punto: diventano verdi quelli con distanza già scritta.';
        }
        if (_puntiCollegati.isEmpty) {
          return 'Da questo punto non ci sono distanze scritte.';
        }
        return 'In verde i punti con distanza già scritta da questo punto.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tastieraAperta = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0066CC),
        foregroundColor: Colors.white,
        title: InkWell(
          onTap: _pronto ? _scegliLavagna : null,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  _pronto ? _archivio.schedaAttiva.nome : 'Lavagna',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Nuova lavagna',
            onPressed: _pronto ? _nuovaLavagna : null,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            tooltip: 'Cambia nome',
            onPressed: _pronto ? _rinominaLavagna : null,
            icon: const Icon(Icons.edit),
          ),
          IconButton(
            tooltip: 'Cancella disegno',
            onPressed: _pronto ? _cancellaTutto : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: !_pronto
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  _barraStrumenti(),
                  if (!tastieraAperta)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: Text(
                        _aiuto,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF003366),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (!tastieraAperta)
                    Expanded(
                      key: const ValueKey('tela-lavagna'),
                      flex: 3,
                      child: _tela(),
                    ),
                  Expanded(
                    key: ValueKey('tabella-${_archivio.attiva}'),
                    flex: 2,
                    child: _tabella(),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _barraStrumenti() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Column(
        children: [
          Row(
            children: [
              _bottoneModo('Disegna', ModoLavagna.disegna),
              const SizedBox(width: 4),
              _bottoneModo('Punto', ModoLavagna.punto),
              const SizedBox(width: 4),
              _bottoneModo('Misura', ModoLavagna.misura),
              const Spacer(),
              TextButton(
                onPressed: _annullaUltimo,
                child: const Text('Annulla'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _bottoneModo('Seziona', ModoLavagna.seziona),
              const SizedBox(width: 4),
              _bottoneModo('Cancella', ModoLavagna.cancella),
              const SizedBox(width: 4),
              _bottoneModo('Sposta', ModoLavagna.sposta),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _bottoneModo('Verifica', ModoLavagna.verifica),
              const SizedBox(width: 4),
              _bottoneZoom('−', () => _cambiaZoom(0.8)),
              _bottoneZoom('+', () => _cambiaZoom(1.25)),
              TextButton(
                onPressed: _ripristinaVista,
                child: const Text('Vista'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _pronto ? _salvaPdf : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0066CC),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('PDF'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottoneModo(String testo, ModoLavagna modo) {
    final attivo = _modo == modo;
    return FilledButton(
      onPressed: () => _cambiaModo(modo),
      style: FilledButton.styleFrom(
        backgroundColor: attivo ? const Color(0xFF0066CC) : Colors.white,
        foregroundColor: attivo ? Colors.white : const Color(0xFF003366),
        side: const BorderSide(color: Color(0xFF0066CC)),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(testo),
    );
  }

  Widget _bottoneZoom(String testo, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF003366),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(36, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(testo),
      ),
    );
  }

  Widget _tela() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: LayoutBuilder(
        builder: (context, vincoli) {
          final area = Size(vincoli.maxWidth, vincoli.maxHeight);
          _areaTela = area;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFF0066CC), width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: ExcludeSemantics(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _ditoGiu,
                  onPointerMove: _ditoMuove,
                  onPointerUp: _ditoSu,
                  onPointerCancel: _ditoSu,
                  child: CustomPaint(
                    painter: PittoreLavagna(
                      tratti: _dati.tratti,
                      punti: _dati.punti,
                      trattoInCorso: _trattoInCorso,
                      scala: _scala,
                      spostamento: _spostamento,
                      puntoSelezionato:
                          _primoPuntoMisura?.numero ?? _puntoVerifica,
                      puntiCollegati: _modo == ModoLavagna.verifica
                          ? _puntiCollegati
                          : const {},
                      agganci: _areaTela == Size.zero
                          ? const []
                          : _agganciVisibili,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tabella() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC9D6E5)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Misure',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0066CC),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _aggiungiRiga,
                icon: const Icon(Icons.add),
                label: const Text('Riga'),
              ),
            ],
          ),
          const Row(
            children: [
              Expanded(child: Text('Punto', textAlign: TextAlign.center)),
              Expanded(child: Text('Altro punto', textAlign: TextAlign.center)),
              Expanded(child: Text('Distanza', textAlign: TextAlign.center)),
              SizedBox(width: 36),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _dati.misure.isEmpty
                ? const Center(
                    child: Text(
                      'Tocca Misura e scegli due punti, oppure premi Riga.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: _dati.misure.length,
                    itemBuilder: (context, indice) {
                      return KeyedSubtree(
                        key: ObjectKey(_dati.misure[indice]),
                        child: _rigaMisura(indice),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _rigaMisura(int indice) {
    final misura = _dati.misure[indice];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: CampoGialloLavagna(
              valore: misura.punto,
              onChanged: (valore) {
                misura.punto = valore;
                _salva();
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CampoGialloLavagna(
              valore: misura.altroPunto,
              onChanged: (valore) {
                misura.altroPunto = valore;
                _salva();
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CampoGialloLavagna(
              valore: misura.distanza,
              distanza: true,
              onChanged: (valore) {
                misura.distanza = valore;
                _salva();
              },
            ),
          ),
          IconButton(
            onPressed: () => _eliminaRiga(indice),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
