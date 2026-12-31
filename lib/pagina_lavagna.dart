import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import 'campo_giallo_lavagna.dart';
import 'dati_lavagna.dart';
import 'dxf_lavagna.dart';
import 'file_rilievo.dart';
import 'finestre_sfondo.dart';
import 'geometria_lavagna.dart';
import 'importa_sfondo.dart';
import 'lavagna_disegno.dart';
import 'magazzino_sfondi.dart';
import 'modifica_muro.dart';
import 'pdf_lavagna.dart';
import 'pianta_metri.dart';
import 'sposta_apertura.dart';

enum ModoLavagna {
  disegna,
  muroEsterno,
  muroInterno,
  modifica,
  spessore,
  punto,
  testo,
  apertura,
  misura,
  seziona,
  cancella,
  sposta,
  verifica,
}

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
  ColpoLinea? _primoColpoApertura;
  int? _puntoVerifica;
  bool _pronto = false;
  bool _ortho = true;
  bool _osnap = true;
  bool _schedaMisure = false;
  TestoLavagna? _testoPreso;
  Offset _scartoTesto = Offset.zero;
  bool _testoSpostato = false;

  /// Linea o muro scelto con "Modifica" e vertice tenuto dal dito.
  TrattoLavagna? _trattoScelto;

  /// Muri scelti con "Spessore". Si possono scegliere più muri insieme.
  final Set<TrattoLavagna> _muriSpessore = {};
  ModificaVertice? _verticePreso;
  Offset _scartoVertice = Offset.zero;
  bool _verticeSpostato = false;

  /// Apertura scelta toccando la sua etichetta.
  AperturaLavagna? _aperturaScelta;
  AperturaLavagna? _aperturaPresa;
  SpostamentoApertura? _scorrimentoApertura;
  bool _aperturaSpostata = false;

  /// Ultimo tocco su un'etichetta, per riconoscere il doppio clic.
  AperturaLavagna? _aperturaToccata;
  Duration _momentoTocco = Duration.zero;

  /// Per ogni spostamento di vertici, aperture o punti, come tornare indietro.
  final List<VoidCallback> _modificheFatte = [];

  /// Punto tenuto premuto, pronto da trascinare.
  PuntoNumerato? _puntoPreso;
  PuntoNumerato? _puntoCandidato;
  Offset _scartoPunto = Offset.zero;
  double _puntoXPrima = 0;
  double _puntoYPrima = 0;
  bool _puntoSpostato = false;
  bool _puntoProntoAlTraino = false;
  Timer? _attesaPunto;

  double _scala = 1;
  Offset _spostamento = Offset.zero;

  /// Foglio su cui si calcolano le posizioni.
  Size _areaTela = Size.zero;

  /// Parte di schermo in cui si vede la lavagna.
  Size _areaVista = Size.zero;
  bool _vistaDaAdattare = false;

  ui.Image? _immagineSfondo;
  bool _importazioneInCorso = false;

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

  @override
  void dispose() {
    _attesaPunto?.cancel();
    _immagineSfondo?.dispose();
    super.dispose();
  }

  Future<void> _carica() async {
    final archivio = await ArchivioLavagna.caricaElenco();
    if (!mounted) return;
    setState(() {
      _archivio = archivio;
      _dati = archivio.schedaAttiva.dati;
      _pronto = true;
      _vistaDaAdattare = true;
    });
    await _caricaSfondo();
  }

  /// Cambia l'immagine e libera la memoria di quella vecchia,
  /// ma solo dopo che lo schermo ha smesso di usarla.
  void _cambiaImmagine(ui.Image? nuova) {
    final vecchia = _immagineSfondo;
    _immagineSfondo = nuova;
    if (vecchia == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => vecchia.dispose());
  }

  void _avvisa(String messaggio) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(messaggio)));
  }

  /// Rilegge dal magazzino l'immagine della lavagna aperta.
  Future<void> _caricaSfondo() async {
    _cambiaImmagine(null);
    final sfondo = _dati.sfondo;
    if (sfondo == null) return;
    try {
      final bytes = await MagazzinoSfondi.leggi(sfondo.id);
      if (bytes == null) {
        _avvisa('Non trovo più l\'immagine di sfondo. Puoi importarla di nuovo.');
        return;
      }
      final immagine = await decodificaSfondo(bytes);
      // Nel frattempo si può aver aperto un'altra lavagna.
      if (!mounted || _dati.sfondo?.id != sfondo.id) {
        immagine.dispose();
        return;
      }
      setState(() => _cambiaImmagine(immagine));
    } catch (_) {
      _avvisa('Non riesco ad aprire l\'immagine di sfondo.');
    }
  }

  Future<void> _gestisciSfondo() async {
    if (_importazioneInCorso) return;
    final sfondo = _dati.sfondo;
    if (sfondo == null) {
      await _importaSfondo();
      return;
    }
    final scelta = await mostraOpzioniSfondo(
      context: context,
      opacita: sfondo.opacita,
      onOpacita: (valore) => setState(() => sfondo.opacita = valore),
    );
    await _salva();
    if (!mounted) return;
    if (scelta == SceltaSfondo.cambia) await _importaSfondo();
    if (scelta == SceltaSfondo.togli) await _togliSfondo();
  }

  Future<void> _importaSfondo() async {
    final dati = _dati;
    setState(() => _importazioneInCorso = true);
    try {
      final scelto = await scegliFileSfondo();
      if (scelto == null || !mounted) return;

      var bytes = scelto;
      if (ePdf(scelto)) {
        final pagine = await pagineDelPdf(scelto);
        if (pagine.isEmpty) throw const ErroreSfondo('Questo PDF è vuoto.');
        if (!mounted) return;
        final pagina = pagine.length == 1
            ? pagine.first
            : await scegliPaginaPdf(context: context, pagine: pagine);
        if (pagina == null) return;
        bytes = await immagineDaPagina(scelto, pagina);
      } else if (!eImmagine(scelto)) {
        throw const ErroreSfondo('Scegli un file JPG, PNG o PDF.');
      }

      final immagine = await decodificaSfondo(bytes);
      if (!mounted || !identical(_dati, dati) || _areaVista == Size.zero) {
        immagine.dispose();
        return;
      }
      final id = nuovoIdLavagna();
      await MagazzinoSfondi.salva(id, bytes);
      if (!mounted || !identical(_dati, dati)) {
        immagine.dispose();
        await MagazzinoSfondi.elimina(id);
        return;
      }

      final vecchio = dati.sfondo;
      setState(() {
        // Da adesso il foglio ha una misura fissa: la pianta non si deforma.
        if (foglioLavagna(dati) == null) {
          dati.foglioLargo = _areaVista.width;
          dati.foglioAlto = _areaVista.height;
        }
        final foglio = foglioLavagna(dati)!;
        final posto = posizioneSfondo(
          immagine: Size(immagine.width.toDouble(), immagine.height.toDouble()),
          foglio: foglio,
        );
        dati.sfondo = SfondoLavagna(
          id: id,
          x: posto.left / foglio.width,
          y: posto.top / foglio.height,
          larghezza: posto.width / foglio.width,
          altezza: posto.height / foglio.height,
          opacita: vecchio?.opacita ?? 0.6,
        );
        _cambiaImmagine(immagine);
        _schedaMisure = false;
        _vistaDaAdattare = true;
      });
      await _salva();
      if (vecchio != null) await MagazzinoSfondi.elimina(vecchio.id);
    } on ErroreSfondo catch (errore) {
      _avvisa(errore.messaggio);
    } catch (_) {
      _avvisa('Non riesco a leggere questo file.');
    } finally {
      if (mounted) setState(() => _importazioneInCorso = false);
    }
  }

  Future<void> _togliSfondo() async {
    final dati = _dati;
    final sfondo = dati.sfondo;
    if (sfondo == null || !await confermaTogliSfondo(context)) return;
    if (!mounted || !identical(_dati, dati)) return;
    setState(() {
      dati.sfondo = null;
      _cambiaImmagine(null);
    });
    await _salva();
    await MagazzinoSfondi.elimina(sfondo.id);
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
    _primoColpoApertura = null;
    _puntoVerifica = null;
    _schedaMisure = false;
    _scala = 1;
    _spostamento = Offset.zero;
    _lasciaTesto();
    _annullaDisegnoInCorso();
    _lasciaMuro();
    _vistaDaAdattare = true;
    unawaited(_caricaSfondo());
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

    final sfondo = _archivio.schedaAttiva.dati.sfondo;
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
    if (sfondo != null) await MagazzinoSfondi.elimina(sfondo.id);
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

  Offset _telaASchermo(Offset tela) {
    return tela * _scala + _spostamento;
  }

  /// Punto finale della linea: con ORTHO resta in asse, poi prova l'aggancio.
  ({PuntoLavagna punto, AggancioLavagna? aggancio}) _fineLinea(Offset locale) {
    if (_trattoInCorso.isEmpty || _areaTela == Size.zero) {
      return _puntoMagnetico(locale);
    }

    final inizio = _trattoInCorso.first;
    var candidato = _puntoDaTocco(locale, _areaTela);
    if (_ortho) {
      candidato = puntoOrtho(inizio: inizio, fine: candidato, area: _areaTela);
    }

    final localeAggancio = _ortho
        ? _telaASchermo(puntoInPixel(candidato, _areaTela))
        : locale;
    final magnete = _puntoMagnetico(localeAggancio);
    if (!_ortho) return magnete;
    if (magnete.aggancio != null &&
        sonoOrtho(inizio, magnete.punto, _areaTela)) {
      return magnete;
    }

    // La calamita porterebbe fuori asse: si va dritti fino al muro vicino.
    final incrocio = _osnap
        ? incrocioSullAsse(
            origine: puntoInPixel(inizio, _areaTela),
            fine: puntoInPixel(candidato, _areaTela),
            tratti: _dati.tratti,
            area: _areaTela,
            soglia: 22 / _scala,
          )
        : null;
    if (incrocio == null) return (punto: candidato, aggancio: null);
    return (
      punto: puntoDaPixel(incrocio, _areaTela),
      aggancio: AggancioLavagna(punto: incrocio, tipo: TipoAggancio.linea),
    );
  }

  PuntoLavagna _puntoDaTocco(Offset locale, Size area) {
    final tela = _schermoATela(locale);
    // Niente bordo: si può disegnare anche fuori dal foglio iniziale.
    return PuntoLavagna(
      x: tela.dx / area.width,
      y: tela.dy / area.height,
    );
  }

  /// Se il dito è vicino a un vertice o a una linea, restituisce quel punto.
  ({PuntoLavagna punto, AggancioLavagna? aggancio}) _puntoMagnetico(
    Offset locale,
  ) {
    final libero = _puntoDaTocco(locale, _areaTela);
    if (!_osnap || _areaTela == Size.zero) {
      return (punto: libero, aggancio: null);
    }

    final tocco = Offset(libero.x * _areaTela.width, libero.y * _areaTela.height);
    final aggancio = trovaAggancio(
      tocco: tocco,
      tratti: _dati.tratti,
      // In Punto il numero già messo non deve calamitare il tocco vicino:
      // altrimenti il nuovo punto finisce sopra quello vecchio.
      punti: _modo == ModoLavagna.punto ? const [] : _dati.punti,
      area: _areaTela,
      sogliaVertice: 28 / _scala,
      sogliaLinea: 22 / _scala,
      aperture: _dati.aperture,
      spigoliDeiMuri: _modo == ModoLavagna.punto,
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

    final originale = precedenti[colpo.indiceTratto];
    final pezzi = spezzaTratto(
      tratto: originale.punti,
      colpo: colpo,
      area: _areaTela,
      margine: 4,
    );
    if (pezzi == null) return;

    _dati.tratti.removeAt(colpo.indiceTratto);
    _dati.tratti.insertAll(
      colpo.indiceTratto,
      pezzi.map(
        (punti) => TrattoLavagna(
          punti: punti,
          tipo: originale.tipo,
          spessoreMetri: originale.spessoreMetri,
        ),
      ),
    );
  }

  PuntoNumerato? _puntoVicino(
    Offset locale,
    Size area, {
    double soglia = 32,
  }) {
    final tela = _schermoATela(locale);
    PuntoNumerato? trovato;
    var distanzaMinima = soglia;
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

  /// Vero se in quel posto c'è già un punto numerato.
  PuntoNumerato? _puntoNellaPosizione(PuntoLavagna posizione, Size area) {
    for (final punto in _dati.punti) {
      final dx = (punto.x - posizione.x) * area.width * _scala;
      final dy = (punto.y - posizione.y) * area.height * _scala;
      if (Offset(dx, dy).distance < 6) return punto;
    }
    return null;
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

  /// Cerca la misura già scritta tra due punti, in qualsiasi ordine.
  MisuraLavagna? _misuraTra(int primo, int secondo) {
    MisuraLavagna? trovata;
    for (final misura in _dati.misure) {
      final stessiPunti =
          (_stessoNumero(misura.punto, primo) &&
              _stessoNumero(misura.altroPunto, secondo)) ||
          (_stessoNumero(misura.punto, secondo) &&
              _stessoNumero(misura.altroPunto, primo));
      if (!stessiPunti) continue;
      if (misura.distanza.trim().isNotEmpty) return misura;
      trovata ??= misura;
    }
    return trovata;
  }

  /// Misure già scritte che partono dal punto scelto, o ci arrivano.
  List<MisuraLavagna> get _misureVerifica {
    final scelto = _puntoVerifica;
    if (scelto == null) return [];

    return _dati.misure.where((misura) {
      if (misura.distanza.trim().isEmpty) return false;
      return _stessoNumero(misura.punto, scelto) ||
          _stessoNumero(misura.altroPunto, scelto);
    }).toList();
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

  /// Trova il testo sotto il dito. Si parte dall'ultimo, quello sopra.
  TestoLavagna? _testoSottoIlDito(Offset locale, Size area) {
    if (_areaTela == Size.zero) return null;
    final tela = _schermoATela(locale);
    for (final testo in _dati.testi.reversed) {
      final pittore = preparaTestoLavagna(testo.testo);
      final sinistra = testo.x * area.width;
      final alto = testo.y * area.height;
      final riquadro = Rect.fromLTWH(
        sinistra,
        alto,
        pittore.width,
        pittore.height,
      ).inflate(10 / _scala);
      if (riquadro.contains(tela)) return testo;
    }
    return null;
  }

  void _lasciaTesto() {
    _testoPreso = null;
    _scartoTesto = Offset.zero;
    _testoSpostato = false;
  }

  void _spostaTestoPreso(Offset locale, Size area) {
    final testo = _testoPreso;
    if (testo == null || area == Size.zero) return;
    final tela = _schermoATela(locale);
    setState(() {
      testo.x = (tela.dx - _scartoTesto.dx) / area.width;
      testo.y = (tela.dy - _scartoTesto.dy) / area.height;
      _testoSpostato = true;
    });
  }

  void _lasciaMuro() {
    _trattoScelto = null;
    _muriSpessore.clear();
    _aperturaScelta = null;
    _aperturaToccata = null;
    _modificheFatte.clear();
  }

  void _annullaAttesaPunto() {
    _attesaPunto?.cancel();
    _attesaPunto = null;
    _puntoCandidato = null;
  }

  /// Dopo un attimo il punto si può trascinare.
  void _programmaPresaPunto(Offset locale) {
    _annullaAttesaPunto();
    // Come per il tocco: bisogna stare sul cerchio, così un punto vicino
    // non parte in trascinamento per sbaglio.
    final punto = _puntoVicino(locale, _areaTela, soglia: 16);
    if (punto == null) return;

    _puntoCandidato = punto;
    _attesaPunto = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _puntoCandidato == null || _inizioTocco == null) return;
      final preso = _puntoCandidato!;
      final tela = _schermoATela(_inizioTocco!);
      setState(() {
        _puntoPreso = preso;
        _puntoXPrima = preso.x;
        _puntoYPrima = preso.y;
        _puntoSpostato = false;
        _puntoProntoAlTraino = true;
        _scartoPunto =
            tela - Offset(preso.x * _areaTela.width, preso.y * _areaTela.height);
      });
    });
  }

  void _spostaPuntoPreso(Offset locale) {
    final punto = _puntoPreso;
    if (punto == null || _areaTela == Size.zero) return;

    var tela = _schermoATela(locale) - _scartoPunto;
    AggancioLavagna? aggancio;
    if (_osnap) {
      // Si aggancia a linee e vertici, non agli altri numeri.
      aggancio = trovaAggancio(
        tocco: tela,
        tratti: _dati.tratti,
        punti: const [],
        area: _areaTela,
        sogliaVertice: 28 / _scala,
        sogliaLinea: 22 / _scala,
        aperture: _dati.aperture,
        spigoliDeiMuri: true,
      );
      if (aggancio != null) tela = aggancio.punto;
    }

    setState(() {
      punto.x = tela.dx / _areaTela.width;
      punto.y = tela.dy / _areaTela.height;
      _puntoSpostato = true;
      _aggancioFine = aggancio;
    });
  }

  void _rimettiPunto() {
    final punto = _puntoPreso;
    if (punto == null || !_puntoSpostato) return;
    punto.x = _puntoXPrima;
    punto.y = _puntoYPrima;
  }

  void _lasciaPunto({bool rimetti = false}) {
    if (rimetti) _rimettiPunto();
    _annullaAttesaPunto();
    _puntoPreso = null;
    _scartoPunto = Offset.zero;
    _puntoSpostato = false;
    _puntoProntoAlTraino = false;
    _aggancioFine = null;
  }

  /// Comandi in cui si può prendere l'etichetta di un'apertura.
  bool get _etichetteAttive {
    if (_modo == ModoLavagna.apertura) return _primoColpoApertura == null;
    return _modoDisegno ||
        _modo == ModoLavagna.modifica ||
        _modo == ModoLavagna.sposta;
  }

  AperturaLavagna? _etichettaSottoIlDito(Offset locale) {
    if (_areaTela == Size.zero) return null;
    final tela = _schermoATela(locale);
    for (var i = _dati.aperture.length - 1; i >= 0; i--) {
      final apertura = _dati.aperture[i];
      final sigla = preparaSiglaApertura(siglaApertura(_dati.aperture, i));
      final riquadro = Rect.fromCenter(
        center: Offset(
          (apertura.x1 + apertura.x2) / 2 * _areaTela.width,
          (apertura.y1 + apertura.y2) / 2 * _areaTela.height,
        ),
        width: sigla.width,
        height: sigla.height,
      ).inflate(8 / _scala);
      if (riquadro.contains(tela)) return apertura;
    }
    return null;
  }

  /// Vero se il dito è su un'etichetta: allora il tocco è per l'apertura.
  bool _prendiApertura(Offset locale) {
    final apertura = _etichetteAttive ? _etichettaSottoIlDito(locale) : null;
    if (apertura == null) {
      if (_aperturaScelta != null) setState(() => _aperturaScelta = null);
      _aperturaToccata = null;
      return false;
    }
    setState(() {
      _aperturaScelta = apertura;
      _aperturaPresa = apertura;
      _aperturaSpostata = false;
      _scorrimentoApertura = SpostamentoApertura.inizia(
        apertura: apertura,
        tratti: _dati.tratti,
        area: _areaTela,
      );
    });
    return true;
  }

  void _trascinaApertura(Offset locale) {
    final scorrimento = _scorrimentoApertura;
    final inizio = _inizioTocco;
    if (scorrimento == null || inizio == null) return;
    final delta = locale - inizio;
    // Un piccolo tremolio del dito non deve spostare l'apertura.
    if (!_aperturaSpostata && delta.distance <= 6) return;
    setState(() {
      _aperturaSpostata = true;
      scorrimento.trascina(delta / _scala);
    });
  }

  /// Dito alzato: conferma lo spostamento, oppure conta i clic.
  Future<void> _finisciApertura(PointerEvent evento) async {
    final apertura = _aperturaPresa!;
    final scorrimento = _scorrimentoApertura;
    final spostata = _aperturaSpostata;
    _aperturaPresa = null;
    _scorrimentoApertura = null;
    _aperturaSpostata = false;

    if (spostata && scorrimento != null) {
      _aperturaToccata = null;
      _modificheFatte.add(scorrimento.annulla);
      await _salva();
      return;
    }

    final doppio =
        identical(_aperturaToccata, apertura) &&
        evento.timeStamp - _momentoTocco < const Duration(milliseconds: 450);
    if (!doppio) {
      _aperturaToccata = apertura;
      _momentoTocco = evento.timeStamp;
      return;
    }
    _aperturaToccata = null;
    await _modificaApertura(apertura);
  }

  Future<void> _modificaApertura(AperturaLavagna apertura) async {
    final dati = await _chiediApertura(esistente: apertura);
    if (dati == null || !mounted) return;
    setState(() {
      apertura
        ..tipo = dati.tipo
        ..larghezza = dati.larghezza
        ..altezza = dati.altezza
        ..davanzale = dati.davanzale;
    });
    await _salva();
  }

  /// Se il dito è su un vertice del muro scelto, lo prende.
  void _prendiVertice(Offset locale) {
    _verticePreso = null;
    _verticeSpostato = false;
    final tratto = _trattoScelto;
    if (tratto == null || _areaTela == Size.zero) return;

    final tela = _schermoATela(locale);
    final primo = puntoInPixel(tratto.punti.first, _areaTela);
    final ultimo = puntoInPixel(tratto.punti.last, _areaTela);
    final prendePrimo = (primo - tela).distance <= (ultimo - tela).distance;
    final vertice = prendePrimo ? primo : ultimo;
    if ((vertice - tela).distance * _scala > 32) return;

    _scartoVertice = tela - vertice;
    _verticePreso = ModificaVertice.inizia(
      tratto: tratto,
      primo: prendePrimo,
      aperture: _dati.aperture,
      area: _areaTela,
    );
  }

  void _spostaVertice(Offset locale) {
    final preso = _verticePreso;
    if (preso == null) return;
    final proposta = preso.proponi(
      dito: _schermoATela(locale) - _scartoVertice,
      mantieniDirezione: _ortho,
      aggancia: _osnap,
      tratti: _dati.tratti,
      punti: _dati.punti,
      sogliaVertice: 28 / _scala,
      sogliaLinea: 22 / _scala,
    );
    setState(() {
      _verticeSpostato = true;
      preso.sposta(proposta.punto);
      _aggancioFine = proposta.agganciato
          ? AggancioLavagna(punto: proposta.punto, tipo: TipoAggancio.vertice)
          : null;
    });
  }

  /// Dito alzato: conferma lo spostamento, oppure sceglie la linea o il muro.
  Future<void> _finisciModifica(Offset locale, bool unSoloDito) async {
    final preso = _verticePreso;
    if (preso != null && _verticeSpostato) {
      setState(() {
        _modificheFatte.add(preso.annulla);
        _verticePreso = null;
        _verticeSpostato = false;
        _aggancioFine = null;
      });
      await _salva();
      return;
    }

    _verticePreso = null;
    if (!unSoloDito || _inizioTocco == null) return;
    if ((locale - _inizioTocco!).distance > 12) return;
    final colpo = _lineaSottoIlDito(locale, _areaTela);
    setState(() {
      _trattoScelto = colpo == null ? null : _dati.tratti[colpo.indiceTratto];
    });
  }

  /// Tocco in Spessore: sceglie o toglie un muro. Le linee non si scelgono.
  Future<void> _finisciSpessore(Offset locale, bool unSoloDito) async {
    if (!unSoloDito || _inizioTocco == null) return;
    if ((locale - _inizioTocco!).distance > 12) return;

    final colpo = _lineaSottoIlDito(locale, _areaTela);
    if (colpo == null) {
      setState(() => _muriSpessore.clear());
      return;
    }

    final tratto = _dati.tratti[colpo.indiceTratto];
    if (tratto.tipo == TipoTratto.linea) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tocca un muro, non una linea.')),
      );
      return;
    }

    setState(() {
      if (!_muriSpessore.add(tratto)) {
        _muriSpessore.remove(tratto);
      }
    });
  }

  int? get _indiceTrattoScelto {
    final tratto = _trattoScelto;
    if (tratto == null) return null;
    final indice = _dati.tratti.indexOf(tratto);
    return indice < 0 ? null : indice;
  }

  Set<int> get _indiciMuriSpessore {
    final indici = <int>{};
    for (final muro in _muriSpessore) {
      final indice = _dati.tratti.indexOf(muro);
      if (indice >= 0) indici.add(indice);
    }
    return indici;
  }

  /// Se tutti i muri scelti hanno lo stesso spessore, propone quello.
  /// Altrimenti propone 0,30 per i muri esterni e 0,10 per quelli interni.
  String _spessoreProposto() {
    final muri = _muriSpessore.toList();
    if (muri.isEmpty) return '';

    double valoreDi(TrattoLavagna muro) {
      return muro.spessoreMetri ?? spessoreMetriPredefinito(muro.tipo);
    }

    final primo = valoreDi(muri.first);
    for (final muro in muri.skip(1)) {
      if ((valoreDi(muro) - primo).abs() > 0.0001) return '';
    }
    return testoSpessoreMetri(primo);
  }

  Future<void> _scriviSpessore() async {
    if (_muriSpessore.isEmpty) return;

    final testo = await _chiediSpessore(_spessoreProposto());
    if (testo == null || !mounted) return;

    final metri = leggiSpessoreMetri(testo);
    if (metri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Scrivi lo spessore in metri, per esempio 0,30.'),
        ),
      );
      return;
    }

    final muri = _muriSpessore.toList();
    final prima = {for (final muro in muri) muro: muro.spessoreMetri};
    setState(() {
      for (final muro in muri) {
        muro.spessoreMetri = metri;
      }
      _modificheFatte.add(() {
        prima.forEach((muro, valore) {
          muro.spessoreMetri = valore;
        });
      });
    });
    await _salva();
  }

  Future<String?> _chiediSpessore(String iniziale) async {
    final controller = TextEditingController(text: iniziale);
    if (iniziale.isNotEmpty) {
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: iniziale.length,
      );
    }
    final quanti = _muriSpessore.length;
    final titolo = quanti == 1
        ? 'Spessore del muro'
        : 'Spessore di $quanti muri';
    final testo = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(titolo),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9,\.]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Spessore in metri',
              hintText: 'Esempio: 0,30',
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

    if (testo == null || testo.isEmpty) return null;
    return testo;
  }

  Future<void> _gestisciTocco(Offset locale, Size area) async {
    if (_modo == ModoLavagna.verifica) {
      _verificaPunto(locale, area);
      return;
    }
    if (_modo == ModoLavagna.testo) {
      await _gestisciToccoTesto(locale, area);
      return;
    }
    if (_modo == ModoLavagna.punto || _modo == ModoLavagna.misura) {
      await _gestisciToccoPunto(locale, area);
      return;
    }
    if (_modo == ModoLavagna.apertura) {
      await _gestisciToccoApertura(locale, area);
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
    // In Punto bisogna toccare proprio il cerchio: così si possono
    // mettere punti vicini, per esempio i due spigoli di un'apertura.
    final esistente = _puntoVicino(
      locale,
      area,
      soglia: _modo == ModoLavagna.punto ? 16 : 32,
    );

    if (_modo == ModoLavagna.misura) {
      await _gestisciMisura(esistente);
      return;
    }

    if (esistente != null) {
      await _modificaPunto(esistente);
      return;
    }

    // Vicino a uno spigolo o a un muro, il punto si aggancia da solo.
    final magnete = _puntoMagnetico(locale);
    final posizione = magnete.punto;
    final giaMesso = _puntoNellaPosizione(posizione, area);
    if (giaMesso != null) {
      await _modificaPunto(giaMesso);
      return;
    }

    setState(() {
      _aggancioFine = magnete.aggancio;
      _dati.punti.add(
        PuntoNumerato(numero: _prossimoNumero, x: posizione.x, y: posizione.y),
      );
    });
    await _salva();
    if (mounted) setState(() => _aggancioFine = null);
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
    final esistente = _misuraTra(primo.numero, punto.numero);
    final distanza = await _chiediDistanza(
      primo.numero,
      punto.numero,
      iniziale: esistente?.distanza ?? '',
    );
    if (!mounted) return;

    setState(() => _primoPuntoMisura = null);
    if (distanza == null) return;

    setState(() {
      if (esistente != null) {
        // I due punti hanno già una riga: si aggiorna quella.
        esistente.distanza = distanza;
      } else {
        _dati.misure.add(
          MisuraLavagna(
            punto: '${primo.numero}',
            altroPunto: '${punto.numero}',
            distanza: distanza,
          ),
        );
      }
    });
    await _salva();
  }

  ColpoLinea? _muroSottoIlDito(Offset locale, Size area) {
    final colpo = _lineaSottoIlDito(locale, area);
    if (colpo == null) return null;
    if (_dati.tratti[colpo.indiceTratto].tipo == TipoTratto.linea) return null;
    return colpo;
  }

  Future<void> _gestisciToccoApertura(Offset locale, Size area) async {
    final colpo = _muroSottoIlDito(locale, area);
    if (colpo == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tocca un muro, non una linea.')),
      );
      return;
    }

    final primo = _primoColpoApertura;
    if (primo == null) {
      setState(() => _primoColpoApertura = colpo);
      return;
    }

    if (primo.indiceTratto != colpo.indiceTratto ||
        primo.indiceSegmento != colpo.indiceSegmento) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il secondo punto deve stare sullo stesso muro.')),
      );
      return;
    }

    if ((colpo.punto - primo.punto).distance * _scala < 8) return;

    final dati = await _chiediApertura();
    if (!mounted) return;
    setState(() => _primoColpoApertura = null);
    if (dati == null) return;

    final tratto = _dati.tratti[colpo.indiceTratto];
    setState(() {
      _modificheFatte.clear();
      _dati.aperture.add(
        AperturaLavagna(
          x1: primo.punto.dx / area.width,
          y1: primo.punto.dy / area.height,
          x2: colpo.punto.dx / area.width,
          y2: colpo.punto.dy / area.height,
          spessore: spessoreTratto(tratto.tipo),
          tipo: dati.tipo,
          larghezza: dati.larghezza,
          altezza: dati.altezza,
          davanzale: dati.davanzale,
        ),
      );
    });
    await _salva();
  }

  Future<({String tipo, String larghezza, String altezza, String davanzale})?>
  _chiediApertura({AperturaLavagna? esistente}) async {
    final larghezza = TextEditingController(text: esistente?.larghezza);
    final altezza = TextEditingController(text: esistente?.altezza);
    final davanzale = TextEditingController(text: esistente?.davanzale);
    var tipo = esistente?.tipo ?? 'F';
    final titolo = esistente == null
        ? 'Apertura nel muro'
        : 'Proprietà di ${siglaApertura(_dati.aperture, _dati.aperture.indexOf(esistente))}';

    final salvato = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, aggiorna) {
            return AlertDialog(
              title: Text(titolo),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: larghezza,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,\.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Larghezza',
                        hintText: 'Esempio: 1,20',
                      ),
                    ),
                    TextField(
                      controller: altezza,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,\.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Altezza',
                        hintText: 'Esempio: 1,50',
                      ),
                    ),
                    TextField(
                      controller: davanzale,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,\.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Davanzale',
                        hintText: 'Esempio: 0,90',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Tipo'),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final scelta in ['F', 'PF', 'P'])
                          ChoiceChip(
                            label: Text(scelta),
                            selected: tipo == scelta,
                            onSelected: (_) => aggiorna(() => tipo = scelta),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Annulla'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Salva'),
                ),
              ],
            );
          },
        );
      },
    );

    final risultato = salvato == true
        ? (
            tipo: tipo,
            larghezza: larghezza.text.trim(),
            altezza: altezza.text.trim(),
            davanzale: davanzale.text.trim(),
          )
        : null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      larghezza.dispose();
      altezza.dispose();
      davanzale.dispose();
    });
    return risultato;
  }

  Future<void> _sezionaLinea(Offset locale, Size area) async {
    final colpo = _lineaSottoIlDito(locale, area);
    if (colpo == null) return;

    final originale = _dati.tratti[colpo.indiceTratto];
    final pezzi = spezzaTratto(
      tratto: originale.punti,
      colpo: colpo,
      area: area,
      margine: 12 / _scala,
    );
    if (pezzi == null) return;

    setState(() {
      _dati.tratti.removeAt(colpo.indiceTratto);
      _dati.tratti.insertAll(
        colpo.indiceTratto,
        pezzi.map(
          (punti) => TrattoLavagna(
            punti: punti,
            tipo: originale.tipo,
            spessoreMetri: originale.spessoreMetri,
          ),
        ),
      );
    });
    await _salva();
  }

  Future<void> _gestisciToccoTesto(Offset locale, Size area) async {
    final esistente = _testoSottoIlDito(locale, area);
    if (esistente != null) {
      await _modificaTesto(esistente);
      return;
    }

    final scritto = await _chiediTesto();
    if (scritto == null || !mounted) return;

    final posizione = _puntoDaTocco(locale, area);
    setState(() {
      _dati.testi.add(
        TestoLavagna(testo: scritto, x: posizione.x, y: posizione.y),
      );
    });
    await _salva();
  }

  Future<String?> _chiediTesto({String iniziale = ''}) async {
    final controller = TextEditingController(text: iniziale);
    final scritto = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(iniziale.isEmpty ? 'Nuovo testo' : 'Modifica testo'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Testo',
              hintText: 'Esempio: cucina',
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

    if (scritto == null || scritto.isEmpty) return null;
    return scritto;
  }

  Future<void> _modificaTesto(TestoLavagna testo) async {
    final controller = TextEditingController(text: testo.testo);
    final azione = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Modifica testo'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Testo'),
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

    final scritto = controller.text.trim();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });

    if (azione == 'elimina') {
      setState(() => _dati.testi.remove(testo));
      await _salva();
    } else if (azione == 'salva' && scritto.isNotEmpty) {
      setState(() => testo.testo = scritto);
      await _salva();
    }
  }

  Future<void> _cancellaTesto(TestoLavagna testo) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancella testo'),
          content: const Text('Vuoi cancellare questo testo?'),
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

    setState(() => _dati.testi.remove(testo));
    await _salva();
  }

  int? _aperturaSottoIlDito(Offset locale, Size area) {
    final tela = _schermoATela(locale);
    int? trovata;
    var migliore = double.infinity;

    for (var i = 0; i < _dati.aperture.length; i++) {
      final apertura = _dati.aperture[i];
      final inizio = Offset(apertura.x1 * area.width, apertura.y1 * area.height);
      final fine = Offset(apertura.x2 * area.width, apertura.y2 * area.height);
      final proiezione = proiettaSuSegmento(tela, inizio, fine);
      final soglia = apertura.spessore / 2 + 12 / _scala;
      if (proiezione.distanza > soglia) continue;
      if (proiezione.distanza < migliore) {
        migliore = proiezione.distanza;
        trovata = i;
      }
    }
    return trovata;
  }

  Future<void> _cancellaApertura(int indice) async {
    final sigla = siglaApertura(_dati.aperture, indice);
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancella apertura'),
          content: Text('Vuoi cancellare $sigla?'),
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
    setState(() => _dati.aperture.removeAt(indice));
    await _salva();
  }

  Future<void> _cancellaLinea(Offset locale, Size area) async {
    final testo = _testoSottoIlDito(locale, area);
    if (testo != null) {
      await _cancellaTesto(testo);
      return;
    }

    final apertura = _aperturaSottoIlDito(locale, area);
    if (apertura != null) {
      await _cancellaApertura(apertura);
      return;
    }

    final colpo = _lineaSottoIlDito(locale, area);
    if (colpo == null) return;

    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancella tratto'),
          content: const Text('Vuoi cancellare questo tratto?'),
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

  Future<String?> _chiediDistanza(
    int punto,
    int altroPunto, {
    String iniziale = '',
  }) async {
    final controller = TextEditingController(text: iniziale);
    // Se la misura c'è già, è tutta selezionata: si può riscrivere subito.
    if (iniziale.isNotEmpty) {
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: iniziale.length,
      );
    }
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
      if (_modificheFatte.isNotEmpty && _primoColpoApertura == null) {
        // Prima si annullano gli spostamenti di vertici e aperture.
        _modificheFatte.removeLast()();
      } else if (_modo == ModoLavagna.modifica) {
        // Qui non si tolgono muri: non c'è altro da annullare.
      } else if (_modo == ModoLavagna.spessore) {
        // Qui non si tolgono muri: al massimo si tolgono i muri scelti.
        _muriSpessore.clear();
      } else if (_modo == ModoLavagna.misura && _primoPuntoMisura != null) {
        _primoPuntoMisura = null;
      } else if (_modo == ModoLavagna.apertura && _primoColpoApertura != null) {
        _primoColpoApertura = null;
      } else if (_modo == ModoLavagna.apertura && _dati.aperture.isNotEmpty) {
        _dati.aperture.removeLast();
      } else if (_modo == ModoLavagna.verifica && _puntoVerifica != null) {
        _puntoVerifica = null;
      } else if (_modo == ModoLavagna.punto && _dati.punti.isNotEmpty) {
        _dati.punti.removeLast();
      } else if (_modo == ModoLavagna.testo && _dati.testi.isNotEmpty) {
        _dati.testi.removeLast();
      } else if (_dati.tratti.isNotEmpty) {
        _dati.tratti.removeLast();
      } else if (_dati.punti.isNotEmpty) {
        _dati.punti.removeLast();
      } else if (_dati.testi.isNotEmpty) {
        _dati.testi.removeLast();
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
            'Vuoi cancellare disegno, punti, testi, aperture e tabella di questa lavagna? L\'immagine di sfondo, se c\'è, resta.',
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
      _dati = DatiLavagna(
        sfondo: _dati.sfondo,
        foglioLargo: _dati.foglioLargo,
        foglioAlto: _dati.foglioAlto,
      );
      _vistaDaAdattare = true;
      _archivio.schedaAttiva.dati = _dati;
      _trattoInCorso.clear();
      _primoPuntoMisura = null;
      _primoColpoApertura = null;
      _puntoVerifica = null;
      _schedaMisure = false;
      _scala = 1;
      _spostamento = Offset.zero;
      _lasciaTesto();
      _lasciaMuro();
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
    // Un vertice ancora sotto il dito torna al suo posto.
    if (_verticeSpostato) _verticePreso?.annulla();
    _verticePreso = null;
    _verticeSpostato = false;
    // Lo stesso vale per un'apertura.
    if (_aperturaSpostata) _scorrimentoApertura?.annulla();
    _aperturaPresa = null;
    _scorrimentoApertura = null;
    _aperturaSpostata = false;
    // E per un punto tenuto premuto.
    _lasciaPunto(rimetti: true);
    _trattoInCorso.clear();
    _aggancioInizio = null;
    _aggancioFine = null;
  }

  void _cambiaModo(ModoLavagna modo) {
    setState(() {
      _modo = modo;
      _schedaMisure = false;
      _annullaDisegnoInCorso();
      _lasciaTesto();
      _lasciaMuro();
      if (modo != ModoLavagna.misura) {
        _primoPuntoMisura = null;
      }
      if (modo != ModoLavagna.apertura) {
        _primoColpoApertura = null;
      }
      if (modo != ModoLavagna.verifica) {
        _puntoVerifica = null;
      }
    });
  }

  void _cambiaZoom(double fattore) {
    if (_areaTela == Size.zero) return;
    final centro = _areaVista.center(Offset.zero);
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
        area: _areaVista,
        mondo: mondoLavagna(_dati, _areaTela),
      );
      _scala = nuovaScala;
    });
  }

  void _ripristinaVista() {
    final vista = vistaLavagna(
      dati: _dati,
      area: _areaTela,
      schermo: _areaVista,
    );
    setState(() {
      _scala = vista.scala;
      _spostamento = vista.spostamento;
    });
  }

  void _ditoGiu(PointerDownEvent evento) {
    _dita[evento.pointer] = evento.localPosition;
    if (_dita.length == 2) {
      _annullaDisegnoInCorso();
      _lasciaTesto();
      _iniziaPizzico();
      setState(() {});
      return;
    }
    if (_dita.length != 1) return;

    _inizioTocco = evento.localPosition;
    if (_modo == ModoLavagna.testo) {
      final testo = _testoSottoIlDito(evento.localPosition, _areaTela);
      if (testo != null) {
        final tela = _schermoATela(evento.localPosition);
        _testoPreso = testo;
        _scartoTesto = Offset(
          tela.dx - testo.x * _areaTela.width,
          tela.dy - testo.y * _areaTela.height,
        );
        _testoSpostato = false;
        setState(() {});
      }
      return;
    }
    if (_modo == ModoLavagna.punto) {
      _programmaPresaPunto(evento.localPosition);
      final magnete = _puntoMagnetico(evento.localPosition);
      setState(() => _aggancioFine = magnete.aggancio);
    }
    if (_modo == ModoLavagna.modifica) {
      _prendiVertice(evento.localPosition);
      if (_verticePreso != null) return;
    }
    if (_prendiApertura(evento.localPosition)) return;
    if (_modoDisegno) {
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

    if (_aperturaPresa != null) {
      _trascinaApertura(evento.localPosition);
      return;
    }

    if (_modoDisegno && _trattoInCorso.length == 2) {
      final fine = _fineLinea(evento.localPosition);
      setState(() {
        _aggancioFine = fine.aggancio;
        _trattoInCorso[1] = fine.punto;
      });
      return;
    }

    if (_modo == ModoLavagna.modifica) {
      if (_verticePreso == null || _inizioTocco == null) return;
      // Un piccolo tremolio del dito non deve spostare il muro.
      if (_verticeSpostato ||
          (evento.localPosition - _inizioTocco!).distance > 6) {
        _spostaVertice(evento.localPosition);
      }
      return;
    }

    if (_modo == ModoLavagna.testo && _testoPreso != null) {
      if (_inizioTocco != null &&
          (evento.localPosition - _inizioTocco!).distance > 12) {
        _spostaTestoPreso(evento.localPosition, _areaTela);
      }
      return;
    }

    if (_modo == ModoLavagna.punto) {
      if (_puntoProntoAlTraino) {
        _spostaPuntoPreso(evento.localPosition);
        return;
      }
      // Se il dito si muove subito, non era una pressione lunga.
      if (_inizioTocco != null &&
          (evento.localPosition - _inizioTocco!).distance > 8) {
        _annullaAttesaPunto();
      }
      final magnete = _puntoMagnetico(evento.localPosition);
      setState(() => _aggancioFine = magnete.aggancio);
      return;
    }

    if (_modo == ModoLavagna.sposta) {
      setState(() {
        _spostamento = limitaSpostamento(
          spostamento: _spostamento + evento.delta,
          scala: _scala,
          area: _areaVista,
          mondo: mondoLavagna(_dati, _areaTela),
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
      _lasciaTesto();
      setState(() {});
      return;
    }

    final eraPizzico = _pizzicoAttivo;
    _pizzicoAttivo = false;

    if (eraPizzico) {
      _annullaDisegnoInCorso();
      _lasciaTesto();
      setState(() {});
      return;
    }

    if (_aperturaPresa != null) {
      await _finisciApertura(evento);
      return;
    }

    if (_modo == ModoLavagna.testo) {
      final testo = _testoPreso;
      final spostato = _testoSpostato;
      _lasciaTesto();
      if (testo != null && spostato) {
        setState(() {});
        await _salva();
        return;
      }
      if (!unSoloDito || _inizioTocco == null) return;
      if ((posizione - _inizioTocco!).distance > 12) return;
      await _gestisciToccoTesto(posizione, _areaTela);
      return;
    }

    if (_modo == ModoLavagna.punto && _puntoProntoAlTraino) {
      final punto = _puntoPreso;
      final spostato = _puntoSpostato;
      final xPrima = _puntoXPrima;
      final yPrima = _puntoYPrima;
      _lasciaPunto();
      if (punto != null && spostato) {
        setState(() {
          _modificheFatte.add(() {
            punto.x = xPrima;
            punto.y = yPrima;
          });
        });
        await _salva();
      } else {
        setState(() {});
      }
      return;
    }
    _annullaAttesaPunto();

    if (_modo == ModoLavagna.modifica) {
      await _finisciModifica(posizione, unSoloDito);
      return;
    }

    if (_modo == ModoLavagna.spessore) {
      await _finisciSpessore(posizione, unSoloDito);
      return;
    }

    if (_modoDisegno) {
      if (_trattoInCorso.length == 2) {
        final fine = _fineLinea(posizione);
        _trattoInCorso[1] = fine.punto;
        _aggancioFine = fine.aggancio;
      }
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
        area: _areaVista,
        mondo: mondoLavagna(_dati, _areaTela),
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
      _modificheFatte.clear();
      _dati.tratti.add(
        TrattoLavagna(punti: [partenza, arrivo], tipo: _tipoDisegno),
      );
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
      final sfondo = _dati.sfondo;
      final bytes = await creaPdfLavagna(
        nome: nome,
        dati: _dati,
        area: _areaTela,
        immagineSfondo: sfondo == null
            ? null
            : await MagazzinoSfondi.leggi(sfondo.id),
      );
      await Printing.sharePdf(bytes: bytes, filename: nomeFilePdf(nome));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Non riesco a creare il PDF.')),
      );
    }
  }

  Future<void> _salvaDxf() async {
    try {
      // Prima si controlla se il DXF si può fare. Solo dopo si chiede l'ortogonale.
      final anteprima = ricostruisciPianta(dati: _dati, area: _areaTela);
      final erroreAnteprima = anteprima.errore;
      if (erroreAnteprima != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(erroreAnteprima)));
        return;
      }

      var tuttiOrtogonali = false;
      if (!ciSonoDiagonali(dati: _dati, area: _areaTela)) {
        final conferma = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Muri in ortogonale'),
              content: const Text(
                'Non ci sono diagonali. Considero tutti i muri in ortogonale, cioè solo orizzontali e verticali?',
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
        if (conferma == null || !mounted) return;
        tuttiOrtogonali = conferma;
      }

      final esito = ricostruisciPianta(
        dati: _dati,
        area: _areaTela,
        tuttiOrtogonali: tuttiOrtogonali,
      );
      final errore = esito.errore;
      if (errore != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errore)));
        return;
      }

      final pianta = esito.pianta!;
      final nome = _archivio.schedaAttiva.nome;
      await condividiDxf(nomeFileDxf(nome), creaDxfLavagna(pianta));
      if (!mounted || pianta.avvisi.isEmpty) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pianta.avvisi.first)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Non riesco a creare il DXF.')),
      );
    }
  }

  /// Salva la lavagna aperta in un file, da portare su un altro dispositivo.
  Future<void> _salvaRilievoSuFile() async {
    try {
      final nome = _archivio.schedaAttiva.nome;
      final sfondo = _dati.sfondo;
      final sfondoBytes = sfondo == null
          ? null
          : await MagazzinoSfondi.leggi(sfondo.id);
      await condividiRilievo(
        nomeFileRilievo(nome),
        creaFileRilievo(nome: nome, dati: _dati, sfondoBytes: sfondoBytes),
      );
    } catch (_) {
      _avvisa('Non riesco a salvare il rilievo su file.');
    }
  }

  /// Apre un rilievo salvato su file e lo mette in una lavagna nuova.
  Future<void> _apriRilievoDaFile() async {
    try {
      final bytes = await scegliFileRilievo();
      if (bytes == null || !mounted) return;

      final rilievo = leggiFileRilievoBytes(bytes);
      final dati = rilievo.dati;
      final sfondo = dati.sfondo;
      if (sfondo != null && rilievo.sfondoBytes != null) {
        final nuovoId = nuovoIdLavagna();
        await MagazzinoSfondi.salva(nuovoId, rilievo.sfondoBytes!);
        dati.sfondo = SfondoLavagna(
          id: nuovoId,
          x: sfondo.x,
          y: sfondo.y,
          larghezza: sfondo.larghezza,
          altezza: sfondo.altezza,
          opacita: sfondo.opacita,
        );
      } else if (sfondo != null) {
        dati.sfondo = null;
      }

      final scheda = SchedaLavagna(
        id: nuovoIdLavagna(),
        nome: rilievo.nome,
        dati: dati,
      );
      setState(() {
        _archivio.lavagne.add(scheda);
        _apriScheda(scheda);
      });
      await _salva();
      if (sfondo != null && rilievo.sfondoBytes == null) {
        _avvisa('Rilievo aperto. La pianta di sfondo non era nel file.');
      } else {
        _avvisa('Rilievo aperto: ${scheda.nome}');
      }
    } on ErroreRilievo catch (errore) {
      _avvisa(errore.messaggio);
    } catch (_) {
      _avvisa('Non riesco ad aprire questo file.');
    }
  }

  bool get _modoDisegno =>
      _modo == ModoLavagna.disegna ||
      _modo == ModoLavagna.muroEsterno ||
      _modo == ModoLavagna.muroInterno;

  TipoTratto get _tipoDisegno {
    switch (_modo) {
      case ModoLavagna.muroEsterno:
        return TipoTratto.muroEsterno;
      case ModoLavagna.muroInterno:
        return TipoTratto.muroInterno;
      default:
        return TipoTratto.linea;
    }
  }

  String get _aiuto {
    switch (_modo) {
      case ModoLavagna.disegna:
        final aggancio = _osnap
            ? ' Vicino a un vertice o a una linea si aggancia.'
            : ' OSNAP spento: la linea non si aggancia.';
        if (_ortho) {
          return 'ORTHO attivo: la linea resta orizzontale o verticale.$aggancio';
        }
        return 'Trascina una linea dritta.$aggancio';
      case ModoLavagna.muroEsterno:
        return 'Trascina il muro esterno, quello più largo.';
      case ModoLavagna.muroInterno:
        return 'Trascina il muro interno, quello più stretto.';
      case ModoLavagna.modifica:
        if (_trattoScelto == null) {
          return 'Tocca la linea o il muro da modificare.';
        }
        return _ortho
            ? 'Trascina un cerchio per allungare o accorciare.'
            : 'Trascina un cerchio: può anche girare.';
      case ModoLavagna.spessore:
        if (_muriSpessore.isEmpty) {
          return 'Tocca uno o più muri. Tocca di nuovo per toglierli.';
        }
        if (_muriSpessore.length == 1) {
          return '1 muro scelto. Premi Scrivi spessore.';
        }
        return '${_muriSpessore.length} muri scelti. Premi Scrivi spessore.';
      case ModoLavagna.punto:
        final aggancio = _osnap
            ? ' Vicino a uno spigolo del muro o dell\'apertura si aggancia.'
            : ' OSNAP spento: il punto non si aggancia.';
        return 'Tocca per mettere un punto.$aggancio Tocca il cerchio per cambiarlo. Tieni premuto e trascina per spostarlo.';
      case ModoLavagna.testo:
        return 'Tocca per scrivere. Tocca un testo per modificarlo. Trascinalo per spostarlo.';
      case ModoLavagna.apertura:
        if (_aperturaScelta != null) {
          return 'Trascina l\'etichetta per spostarla. Doppio clic per le proprietà.';
        }
        return _primoColpoApertura == null
            ? 'Tocca il muro in un punto, poi nell\'altro.'
            : 'Ora tocca il secondo punto sullo stesso muro.';
      case ModoLavagna.misura:
        return _primoPuntoMisura == null
            ? 'Tocca il primo punto, poi il secondo. Se la misura c\'è già, la rivedi.'
            : 'Ora tocca il secondo punto.';
      case ModoLavagna.seziona:
        return 'Tocca una linea per dividerla in due pezzi.';
      case ModoLavagna.cancella:
        return 'Tocca una linea, un testo o un\'apertura per cancellarla.';
      case ModoLavagna.sposta:
        return 'Trascina con un dito per spostare la lavagna.';
      case ModoLavagna.verifica:
        if (_puntoVerifica == null) {
          return 'Tocca un punto: diventano verdi quelli con distanza già scritta.';
        }
        if (_puntiCollegati.isEmpty) {
          return 'Da questo punto non ci sono distanze scritte.';
        }
        return 'In verde i punti con distanza già scritta. Sotto c\'è il riepilogo.';
    }
  }

  Widget _schede() {
    if (_comandiStretti) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Comandi',
              onPressed: _apriComandi,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF0066CC),
                foregroundColor: Colors.white,
                minimumSize: const Size(44, 44),
              ),
              icon: const Icon(Icons.menu),
            ),
            const SizedBox(width: 6),
            _bottoneSchedaIcona(
              chiave: const ValueKey('scheda-disegno'),
              tooltip: 'Disegno',
              icona: Icons.draw,
              attiva: !_schedaMisure,
              onPressed: () => setState(() => _schedaMisure = false),
            ),
            const SizedBox(width: 6),
            _bottoneSchedaIcona(
              chiave: const ValueKey('scheda-misure'),
              tooltip: 'Misure',
              icona: Icons.table_rows,
              attiva: _schedaMisure,
              onPressed: () => setState(() => _schedaMisure = true),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _schedaMisure ? 'Misure' : _nomeModo,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF003366),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: _bottoneScheda(
              chiave: const ValueKey('scheda-disegno'),
              testo: 'Disegno',
              attiva: !_schedaMisure,
              onPressed: () => setState(() => _schedaMisure = false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _bottoneScheda(
              chiave: const ValueKey('scheda-misure'),
              testo: 'Misure',
              attiva: _schedaMisure,
              onPressed: () => setState(() => _schedaMisure = true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottoneSchedaIcona({
    required Key chiave,
    required String tooltip,
    required IconData icona,
    required bool attiva,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      key: chiave,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: attiva
            ? const Color(0xFF0066CC)
            : const Color(0xFFD6E4F5),
        foregroundColor: attiva ? Colors.white : const Color(0xFF003366),
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icona),
    );
  }

  Widget _bottoneScheda({
    required Key chiave,
    required String testo,
    required bool attiva,
    required VoidCallback onPressed,
  }) {
    return FilledButton(
      key: chiave,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: attiva
            ? const Color(0xFF0066CC)
            : const Color(0xFFD6E4F5),
        foregroundColor: attiva ? Colors.white : const Color(0xFF003366),
        minimumSize: const Size(0, 42),
      ),
      child: Text(testo),
    );
  }

  /// Piccolo riepilogo delle misure del punto scelto in verifica.
  Widget _popupVerifica() {
    final punto = _puntoVerifica;
    if (punto == null) return const SizedBox.shrink();

    final misure = _misureVerifica;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 12,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Misure dal punto $punto',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0066CC),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Chiudi riepilogo',
                    onPressed: () => setState(() => _puntoVerifica = null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              if (misure.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(right: 8, bottom: 4),
                  child: Text('Nessuna distanza scritta da questo punto.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final misura in misure)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4, right: 8),
                          child: Text(
                            '${misura.punto} → ${misura.altroPunto}: ${misura.distanza} m',
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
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
                  _schede(),
                  if (_schedaMisure)
                    Expanded(
                      key: ValueKey('tabella-${_archivio.attiva}'),
                      child: _tabella(),
                    )
                  else ...[
                    _barraStrumenti(),
                    if (!tastieraAperta)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                        child: Column(
                          children: [
                            Text(
                              _aiuto,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF003366),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_modo == ModoLavagna.spessore) ...[
                              const SizedBox(height: 6),
                              FilledButton(
                                onPressed: _muriSpessore.isEmpty
                                    ? null
                                    : _scriviSpessore,
                                child: const Text('Scrivi spessore'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    Expanded(
                      key: const ValueKey('tela-lavagna'),
                      child: Stack(
                        children: [
                          _tela(),
                          if (_modo == ModoLavagna.verifica) _popupVerifica(),
                          if (_importazioneInCorso)
                            const Positioned(
                              left: 8,
                              right: 8,
                              top: 4,
                              child: LinearProgressIndicator(),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  /// Sul telefono i comandi stanno in un solo pulsante, così resta spazio al disegno.
  bool get _comandiStretti => MediaQuery.sizeOf(context).width < 600;

  String get _nomeModo {
    switch (_modo) {
      case ModoLavagna.disegna:
        return 'Disegna';
      case ModoLavagna.muroEsterno:
        return 'Muro esterno';
      case ModoLavagna.muroInterno:
        return 'Muro interno';
      case ModoLavagna.modifica:
        return 'Modifica';
      case ModoLavagna.spessore:
        return 'Spessore';
      case ModoLavagna.punto:
        return 'Punto';
      case ModoLavagna.testo:
        return 'Testo';
      case ModoLavagna.apertura:
        return 'Apertura';
      case ModoLavagna.misura:
        return 'Misura';
      case ModoLavagna.seziona:
        return 'Seziona';
      case ModoLavagna.cancella:
        return 'Cancella';
      case ModoLavagna.sposta:
        return 'Sposta';
      case ModoLavagna.verifica:
        return 'Verifica';
    }
  }

  Future<void> _apriComandi() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, aggiorna) {
            void ricarica() {
              aggiorna(() {});
              setState(() {});
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Comandi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: Color(0xFF0066CC),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _voceComando(
                        nome: 'Disegna',
                        icona: Icons.edit,
                        colore: const Color(0xFFE65100),
                        attivo: _modo == ModoLavagna.disegna,
                        onTap: () {
                          Navigator.pop(context);
                          setState(() => _schedaMisure = false);
                          _cambiaModo(ModoLavagna.disegna);
                        },
                      ),
                      _voceComando(
                        nome: 'Muro esterno',
                        icona: Icons.crop_square,
                        colore: const Color(0xFF4E342E),
                        attivo: _modo == ModoLavagna.muroEsterno,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.muroEsterno);
                        },
                      ),
                      _voceComando(
                        nome: 'Muro interno',
                        icona: Icons.horizontal_rule,
                        colore: const Color(0xFF546E7A),
                        attivo: _modo == ModoLavagna.muroInterno,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.muroInterno);
                        },
                      ),
                      _voceComando(
                        nome: 'Modifica',
                        icona: Icons.open_in_full,
                        colore: const Color(0xFF9E5A00),
                        attivo: _modo == ModoLavagna.modifica,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.modifica);
                        },
                      ),
                      _voceComando(
                        nome: 'Spessore',
                        icona: Icons.line_weight,
                        colore: const Color(0xFF37474F),
                        attivo: _modo == ModoLavagna.spessore,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.spessore);
                        },
                      ),
                      _voceComando(
                        nome: 'Punto',
                        icona: Icons.place,
                        colore: const Color(0xFF1565C0),
                        attivo: _modo == ModoLavagna.punto,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.punto);
                        },
                      ),
                      _voceComando(
                        nome: 'Testo',
                        icona: Icons.text_fields,
                        colore: const Color(0xFF4527A0),
                        attivo: _modo == ModoLavagna.testo,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.testo);
                        },
                      ),
                      _voceComando(
                        nome: 'Apertura',
                        icona: Icons.door_front_door,
                        colore: const Color(0xFFAD1457),
                        attivo: _modo == ModoLavagna.apertura,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.apertura);
                        },
                      ),
                      _voceComando(
                        nome: 'Misura',
                        icona: Icons.straighten,
                        colore: const Color(0xFF00838F),
                        attivo: _modo == ModoLavagna.misura,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.misura);
                        },
                      ),
                      _voceComando(
                        nome: 'Seziona',
                        icona: Icons.content_cut,
                        colore: const Color(0xFF6A1B9A),
                        attivo: _modo == ModoLavagna.seziona,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.seziona);
                        },
                      ),
                      _voceComando(
                        nome: 'Cancella',
                        icona: Icons.delete,
                        colore: const Color(0xFFC62828),
                        attivo: _modo == ModoLavagna.cancella,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.cancella);
                        },
                      ),
                      _voceComando(
                        nome: 'Sposta',
                        icona: Icons.open_with,
                        colore: const Color(0xFF283593),
                        attivo: _modo == ModoLavagna.sposta,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.sposta);
                        },
                      ),
                      _voceComando(
                        nome: 'Verifica',
                        icona: Icons.fact_check,
                        colore: const Color(0xFF2E7D32),
                        attivo: _modo == ModoLavagna.verifica,
                        onTap: () {
                          Navigator.pop(context);
                          _cambiaModo(ModoLavagna.verifica);
                        },
                      ),
                      const Divider(),
                      _voceComando(
                        nome: 'Sfondo',
                        icona: Icons.image,
                        colore: const Color(0xFF00796B),
                        attivo: _dati.sfondo != null,
                        onTap: () {
                          Navigator.pop(context);
                          _gestisciSfondo();
                        },
                      ),
                      _voceComando(
                        nome: _ortho ? 'ORTHO acceso' : 'ORTHO spento',
                        icona: Icons.border_horizontal,
                        colore: const Color(0xFFEF6C00),
                        attivo: _ortho,
                        onTap: () {
                          _ortho = !_ortho;
                          ricarica();
                        },
                      ),
                      _voceComando(
                        nome: _osnap ? 'OSNAP acceso' : 'OSNAP spento',
                        icona: Icons.filter_center_focus,
                        colore: const Color(0xFF00695C),
                        attivo: _osnap,
                        onTap: () {
                          _osnap = !_osnap;
                          ricarica();
                        },
                      ),
                      _voceComando(
                        nome: 'Annulla',
                        icona: Icons.undo,
                        colore: const Color(0xFF5D4037),
                        onTap: () {
                          Navigator.pop(context);
                          _annullaUltimo();
                        },
                      ),
                      _voceComando(
                        nome: 'Rimpicciolisci',
                        icona: Icons.remove,
                        colore: const Color(0xFF455A64),
                        onTap: () => _cambiaZoom(0.8),
                      ),
                      _voceComando(
                        nome: 'Ingrandisci',
                        icona: Icons.add,
                        colore: const Color(0xFF455A64),
                        onTap: () => _cambiaZoom(1.25),
                      ),
                      _voceComando(
                        nome: 'Vista',
                        icona: Icons.fit_screen,
                        colore: const Color(0xFF0277BD),
                        onTap: () {
                          Navigator.pop(context);
                          _ripristinaVista();
                        },
                      ),
                      _voceComando(
                        nome: 'PDF',
                        icona: Icons.picture_as_pdf,
                        colore: const Color(0xFFB71C1C),
                        onTap: () {
                          Navigator.pop(context);
                          _salvaPdf();
                        },
                      ),
                      _voceComando(
                        nome: 'DXF',
                        icona: Icons.architecture,
                        colore: const Color(0xFF00695C),
                        onTap: () {
                          Navigator.pop(context);
                          _salvaDxf();
                        },
                      ),
                      _voceComando(
                        nome: 'Salva file',
                        icona: Icons.save_alt,
                        colore: const Color(0xFF1565C0),
                        onTap: () {
                          Navigator.pop(context);
                          _salvaRilievoSuFile();
                        },
                      ),
                      _voceComando(
                        nome: 'Apri file',
                        icona: Icons.folder_open,
                        colore: const Color(0xFF6A1B9A),
                        onTap: () {
                          Navigator.pop(context);
                          _apriRilievoDaFile();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _voceComando({
    required String nome,
    required IconData icona,
    required Color colore,
    required VoidCallback onTap,
    bool attivo = false,
  }) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: attivo ? colore : colore.withValues(alpha: 0.16),
        foregroundColor: attivo ? Colors.white : colore,
        child: Icon(icona),
      ),
      title: Text(nome),
      trailing: attivo ? const Icon(Icons.check, color: Color(0xFF0066CC)) : null,
      onTap: onTap,
    );
  }

  Widget _barraStrumenti() {
    if (_comandiStretti) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Column(
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _bottoneModo(
                tooltip: 'Disegna',
                icona: Icons.edit,
                colore: const Color(0xFFE65100),
                modo: ModoLavagna.disegna,
              ),
              _bottoneModo(
                tooltip: 'Muro esterno',
                icona: Icons.crop_square,
                colore: const Color(0xFF4E342E),
                modo: ModoLavagna.muroEsterno,
              ),
              _bottoneModo(
                tooltip: 'Muro interno',
                icona: Icons.horizontal_rule,
                colore: const Color(0xFF546E7A),
                modo: ModoLavagna.muroInterno,
              ),
              _bottoneModo(
                tooltip: 'Modifica',
                icona: Icons.open_in_full,
                colore: const Color(0xFF9E5A00),
                modo: ModoLavagna.modifica,
              ),
              _bottoneModo(
                tooltip: 'Spessore',
                icona: Icons.line_weight,
                colore: const Color(0xFF37474F),
                modo: ModoLavagna.spessore,
              ),
              _bottoneModo(
                tooltip: 'Punto',
                icona: Icons.place,
                colore: const Color(0xFF1565C0),
                modo: ModoLavagna.punto,
              ),
              _bottoneModo(
                tooltip: 'Testo',
                icona: Icons.text_fields,
                colore: const Color(0xFF4527A0),
                modo: ModoLavagna.testo,
              ),
              _bottoneModo(
                tooltip: 'Apertura',
                icona: Icons.door_front_door,
                colore: const Color(0xFFAD1457),
                modo: ModoLavagna.apertura,
              ),
              _bottoneModo(
                tooltip: 'Misura',
                icona: Icons.straighten,
                colore: const Color(0xFF00838F),
                modo: ModoLavagna.misura,
              ),
              _bottoneModo(
                tooltip: 'Seziona',
                icona: Icons.content_cut,
                colore: const Color(0xFF6A1B9A),
                modo: ModoLavagna.seziona,
              ),
              _bottoneModo(
                tooltip: 'Cancella',
                icona: Icons.delete,
                colore: const Color(0xFFC62828),
                modo: ModoLavagna.cancella,
              ),
              _bottoneModo(
                tooltip: 'Sposta',
                icona: Icons.open_with,
                colore: const Color(0xFF283593),
                modo: ModoLavagna.sposta,
              ),
              _bottoneModo(
                tooltip: 'Verifica',
                icona: Icons.fact_check,
                colore: const Color(0xFF2E7D32),
                modo: ModoLavagna.verifica,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _bottoneIcona(
                tooltip: 'ORTHO',
                icona: Icons.border_horizontal,
                colore: const Color(0xFFEF6C00),
                attivo: _ortho,
                onPressed: () => setState(() => _ortho = !_ortho),
              ),
              _bottoneIcona(
                tooltip: 'OSNAP',
                icona: Icons.filter_center_focus,
                colore: const Color(0xFF00695C),
                attivo: _osnap,
                onPressed: () => setState(() => _osnap = !_osnap),
              ),
              _bottoneIcona(
                tooltip: 'Annulla',
                icona: Icons.undo,
                colore: const Color(0xFF5D4037),
                onPressed: _annullaUltimo,
              ),
              _bottoneIcona(
                tooltip: 'Rimpicciolisci',
                icona: Icons.remove,
                colore: const Color(0xFF455A64),
                onPressed: () => _cambiaZoom(0.8),
              ),
              _bottoneIcona(
                tooltip: 'Ingrandisci',
                icona: Icons.add,
                colore: const Color(0xFF455A64),
                onPressed: () => _cambiaZoom(1.25),
              ),
              _bottoneIcona(
                tooltip: 'Vista',
                icona: Icons.fit_screen,
                colore: const Color(0xFF0277BD),
                onPressed: _ripristinaVista,
              ),
              _bottoneIcona(
                tooltip: 'Sfondo',
                icona: Icons.image,
                colore: const Color(0xFF00796B),
                attivo: _dati.sfondo != null,
                onPressed: _pronto ? _gestisciSfondo : null,
              ),
              _bottoneIcona(
                tooltip: 'PDF',
                icona: Icons.picture_as_pdf,
                colore: const Color(0xFFB71C1C),
                onPressed: _pronto ? _salvaPdf : null,
              ),
              _bottoneIcona(
                tooltip: 'DXF',
                icona: Icons.architecture,
                colore: const Color(0xFF00695C),
                onPressed: _pronto ? _salvaDxf : null,
              ),
              _bottoneIcona(
                tooltip: 'Salva file',
                icona: Icons.save_alt,
                colore: const Color(0xFF1565C0),
                onPressed: _pronto ? _salvaRilievoSuFile : null,
              ),
              _bottoneIcona(
                tooltip: 'Apri file',
                icona: Icons.folder_open,
                colore: const Color(0xFF6A1B9A),
                onPressed: _pronto ? _apriRilievoDaFile : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottoneModo({
    required String tooltip,
    required IconData icona,
    required Color colore,
    required ModoLavagna modo,
  }) {
    return _bottoneIcona(
      tooltip: tooltip,
      icona: icona,
      colore: colore,
      attivo: _modo == modo,
      onPressed: () => _cambiaModo(modo),
    );
  }

  Widget _bottoneIcona({
    required String tooltip,
    required IconData icona,
    required Color colore,
    required VoidCallback? onPressed,
    bool attivo = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: attivo ? colore : colore.withValues(alpha: 0.16),
        foregroundColor: attivo ? Colors.white : colore,
        disabledBackgroundColor: colore.withValues(alpha: 0.08),
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icona),
    );
  }

  Widget _tela() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: LayoutBuilder(
        builder: (context, vincoli) {
          _areaVista = Size(vincoli.maxWidth, vincoli.maxHeight);
          final foglio = foglioLavagna(_dati);
          _areaTela = foglio ?? _areaVista;
          if (_vistaDaAdattare) {
            _vistaDaAdattare = false;
            // Con un foglio fisso la pianta parte tutta visibile.
            if (foglio != null) {
              final vista = vistaLavagna(
                dati: _dati,
                area: foglio,
                schermo: _areaVista,
              );
              _scala = vista.scala;
              _spostamento = vista.spostamento;
            }
          }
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
                      testi: _dati.testi,
                      aperture: _dati.aperture,
                      trattoInCorso: _trattoInCorso,
                      tipoInCorso: _tipoDisegno,
                      scala: _scala,
                      spostamento: _spostamento,
                      sfondo: _dati.sfondo,
                      immagineSfondo: _immagineSfondo,
                      foglio: foglio,
                      testoSelezionato: _testoPreso,
                      aperturaSelezionata: _aperturaScelta,
                      lineaEvidenziata: _indiceTrattoScelto,
                      trattiEvidenziati: _indiciMuriSpessore,
                      maniglie: _trattoScelto == null
                          ? const []
                          : [
                              _trattoScelto!.punti.first,
                              _trattoScelto!.punti.last,
                            ],
                      puntoSelezionato:
                          _puntoPreso?.numero ??
                          _primoPuntoMisura?.numero ??
                          _puntoVerifica,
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
            flex: 3,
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
          const Divider(height: 16),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Aperture',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF0066CC),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            children: [
              SizedBox(width: 42, child: Text('Sigla', textAlign: TextAlign.center)),
              Expanded(child: Text('Tipo', textAlign: TextAlign.center)),
              Expanded(child: Text('L', textAlign: TextAlign.center)),
              Expanded(child: Text('H', textAlign: TextAlign.center)),
              Expanded(child: Text('Dav.', textAlign: TextAlign.center)),
              SizedBox(width: 36),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            flex: 2,
            child: _dati.aperture.isEmpty
                ? const Center(
                    child: Text(
                      'Tocca Apertura e scegli due punti sul muro.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: _dati.aperture.length,
                    itemBuilder: (context, indice) {
                      return KeyedSubtree(
                        key: ObjectKey(_dati.aperture[indice]),
                        child: _rigaApertura(indice),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _rigaApertura(int indice) {
    final apertura = _dati.aperture[indice];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              siglaApertura(_dati.aperture, indice),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: apertura.tipo,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'F', child: Text('F')),
                  DropdownMenuItem(value: 'PF', child: Text('PF')),
                  DropdownMenuItem(value: 'P', child: Text('P')),
                ],
                onChanged: (scelta) {
                  if (scelta == null) return;
                  setState(() => apertura.tipo = scelta);
                  _salva();
                },
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CampoGialloLavagna(
              valore: apertura.larghezza,
              distanza: true,
              onChanged: (valore) {
                apertura.larghezza = valore;
                _salva();
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CampoGialloLavagna(
              valore: apertura.altezza,
              distanza: true,
              onChanged: (valore) {
                apertura.altezza = valore;
                _salva();
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CampoGialloLavagna(
              valore: apertura.davanzale,
              distanza: true,
              onChanged: (valore) {
                apertura.davanzale = valore;
                _salva();
              },
            ),
          ),
          IconButton(
            onPressed: () => _eliminaApertura(indice),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Future<void> _eliminaApertura(int indice) async {
    setState(() {
      _modificheFatte.clear();
      _dati.aperture.removeAt(indice);
    });
    await _salva();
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
