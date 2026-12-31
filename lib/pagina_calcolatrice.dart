import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'colori_calcolatrice.dart';
import 'motore_calcolo.dart';
import 'pagina_lavagna.dart';
import 'pagina_rai.dart';
import 'pulsante_calcolatrice.dart';
import 'pulsante_intestazione.dart';

class VoceNastro {
  VoceNastro({
    required this.espressione,
    required this.risultato,
    String? formula,
  }) : formula = formula ?? espressione;

  /// Testo che si legge nel nastro.
  final String espressione;
  final String risultato;

  /// Espressione da rimettere nella casella quando si tocca la riga.
  final String formula;
}

/// Schermata principale: riproduce la calcolatrice dell'immagine.
class PaginaCalcolatrice extends StatefulWidget {
  const PaginaCalcolatrice({super.key});

  @override
  State<PaginaCalcolatrice> createState() => _PaginaCalcolatriceState();
}

class _PaginaCalcolatriceState extends State<PaginaCalcolatrice> {
  final TextEditingController _espressione = TextEditingController();
  final FocusNode _focusEspressione = FocusNode();
  final List<VoceNastro> _nastro = [];

  int _decimali = 2;
  bool _mostraNastro = false;
  bool _appenaCalcolato = false;
  double _memoria = 0;
  double _aliquotaIva = 22;
  bool _ivaAggiungi = true;
  String _display = '0,00';

  @override
  void initState() {
    super.initState();
    _caricaPreferenze();
  }

  @override
  void dispose() {
    _espressione.dispose();
    _focusEspressione.dispose();
    super.dispose();
  }

  Future<void> _caricaPreferenze() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _decimali = prefs.getInt('decimali') ?? 2;
      _aliquotaIva = prefs.getDouble('aliquotaIva') ?? 22;
      _ivaAggiungi = prefs.getBool('ivaAggiungi') ?? true;
      _display = MotoreCalcolo.formatta(0, _decimali);
    });
  }

  Future<void> _salvaPreferenze() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('decimali', _decimali);
    await prefs.setDouble('aliquotaIva', _aliquotaIva);
    await prefs.setBool('ivaAggiungi', _ivaAggiungi);
  }

  void _aggiornaDisplayDaNumero(double valore) {
    _display = MotoreCalcolo.formatta(valore, _decimali);
  }

  /// Parte di testo selezionata. Senza cursore si lavora in fondo.
  ({int inizio, int fine}) get _cursore {
    final scelta = _espressione.selection;
    final fondo = _espressione.text.length;
    if (!scelta.isValid) return (inizio: fondo, fine: fondo);
    return (inizio: scelta.start, fine: scelta.end);
  }

  /// Cambia l'espressione e mette il cursore nel punto indicato.
  void _scrivi(String testo, int cursore) {
    _espressione.value = TextEditingValue(
      text: testo,
      selection: TextSelection.collapsed(offset: cursore),
    );
  }

  void _inserisci(String pezzo) {
    setState(() {
      if (_appenaCalcolato && _eInizioNuovoCalcolo(pezzo)) {
        _espressione.text = '';
      }
      _appenaCalcolato = false;
      final (:inizio, :fine) = _cursore;
      _scrivi(
        _espressione.text.replaceRange(inizio, fine, pezzo),
        inizio + pezzo.length,
      );
      _anteprima();
    });
  }

  bool _eInizioNuovoCalcolo(String pezzo) {
    return RegExp(r'^[0-9,(]$').hasMatch(pezzo);
  }

  void _anteprima() {
    final testo = _espressione.text.trim();
    if (testo.isEmpty) {
      _aggiornaDisplayDaNumero(0);
      return;
    }
    final risultato = MotoreCalcolo.calcola(testo);
    if (risultato.riuscito) {
      _aggiornaDisplayDaNumero(risultato.valore!);
    }
  }

  void _azzera() {
    setState(() {
      _espressione.clear();
      _appenaCalcolato = false;
      _aggiornaDisplayDaNumero(0);
    });
  }

  void _annulla() {
    setState(() {
      if (_espressione.text.isEmpty) {
        _aggiornaDisplayDaNumero(0);
        return;
      }
      var (:inizio, :fine) = _cursore;
      if (inizio == fine && inizio > 0) inizio--;
      _scrivi(_espressione.text.replaceRange(inizio, fine, ''), inizio);
      _appenaCalcolato = false;
      _anteprima();
    });
  }

  void _calcola({bool daInvio = false}) {
    final testo = _espressione.text.trim();
    if (testo.isEmpty) {
      return;
    }
    final risultato = MotoreCalcolo.calcola(testo);
    setState(() {
      if (!risultato.riuscito) {
        _display = 'Errore';
        _appenaCalcolato = false;
        return;
      }
      final valore = risultato.valore!;
      _aggiornaDisplayDaNumero(valore);
      _nastro.insert(
        0,
        VoceNastro(
          espressione: testo,
          risultato: MotoreCalcolo.formatta(valore, _decimali),
        ),
      );
      if (_nastro.length > 40) {
        _nastro.removeLast();
      }
      _espressione.text = MotoreCalcolo.valorePerEspressione(valore, _decimali);
      _appenaCalcolato = true;
    });
    if (daInvio) {
      _focusEspressione.unfocus();
    }
  }

  double? _valoreAttuale() {
    final testo = _espressione.text.trim();
    if (testo.isEmpty) {
      final pulito = _display.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(pulito);
    }
    final risultato = MotoreCalcolo.calcola(testo);
    return risultato.valore;
  }

  void _percentuale() {
    final valore = _valoreAttuale();
    if (valore == null) {
      return;
    }
    // Se prima del cursore c'è un numero, aggiunge il simbolo %.
    // Il motore poi interpreta 200+10% come 220.
    final testo = _espressione.text.substring(0, _cursore.inizio).trim();
    if (testo.isNotEmpty && RegExp(r'[0-9)]$').hasMatch(testo)) {
      _inserisci('%');
      return;
    }
    setState(() {
      final percento = valore / 100;
      _espressione.text = MotoreCalcolo.valorePerEspressione(
        percento,
        _decimali,
      );
      _aggiornaDisplayDaNumero(percento);
      _appenaCalcolato = true;
    });
  }

  void _applicaIva() {
    final valore = _valoreAttuale();
    if (valore == null) {
      setState(() => _display = 'Errore');
      return;
    }
    final fattore = 1 + (_aliquotaIva / 100);
    final nuovo = _ivaAggiungi ? valore * fattore : valore / fattore;
    final modo = _ivaAggiungi ? '+IVA' : 'scorporo IVA';
    final formula = _formulaIva(valore);
    setState(() {
      _nastro.insert(
        0,
        VoceNastro(
          espressione:
              '$modo ${_aliquotaIva.toStringAsFixed(0)}% di ${MotoreCalcolo.formatta(valore, _decimali)}',
          risultato: MotoreCalcolo.formatta(nuovo, _decimali),
          formula: formula,
        ),
      );
      _espressione.text = MotoreCalcolo.valorePerEspressione(nuovo, _decimali);
      _aggiornaDisplayDaNumero(nuovo);
      _appenaCalcolato = true;
    });
  }

  /// Scrive il calcolo dell'IVA come espressione che si può modificare.
  /// Esempi: 100+22% per aggiungerla, 122÷1,22 per scorporarla.
  String _formulaIva(double valore) {
    var base = _espressione.text.trim();
    if (base.isEmpty) {
      base = MotoreCalcolo.valorePerEspressione(valore, _decimali);
    }
    if (!RegExp(r'^[0-9,.]+$').hasMatch(base)) base = '($base)';
    if (_ivaAggiungi) return '$base+${_aliquotaIva.toStringAsFixed(0)}%';
    final divisore = MotoreCalcolo.valorePerEspressione(
      1 + _aliquotaIva / 100,
      2,
    );
    return '$base÷$divisore';
  }

  Future<void> _scegliIva() async {
    double aliquota = _aliquotaIva;
    bool aggiungi = _ivaAggiungi;
    final confermato = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Impostazioni IVA'),
          content: StatefulBuilder(
            builder: (context, setDialog) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Aliquota'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [4.0, 5.0, 10.0, 22.0].map((valore) {
                      return ChoiceChip(
                        label: Text('${valore.toStringAsFixed(0)}%'),
                        selected: aliquota == valore,
                        onSelected: (_) => setDialog(() => aliquota = valore),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Cosa fa il tasto IVA'),
                  RadioGroup<bool>(
                    groupValue: aggiungi,
                    onChanged: (v) => setDialog(() => aggiungi = v ?? true),
                    child: const Column(
                      children: [
                        RadioListTile<bool>(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Aggiunge l\'IVA'),
                          subtitle: Text('Esempio: 100 diventa 122'),
                          value: true,
                        ),
                        RadioListTile<bool>(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Scorpora l\'IVA'),
                          subtitle: Text('Esempio: 122 diventa 100'),
                          value: false,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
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

    if (confermato == true) {
      setState(() {
        _aliquotaIva = aliquota;
        _ivaAggiungi = aggiungi;
      });
      await _salvaPreferenze();
    }
  }

  void _memoriaPiu() {
    final valore = _valoreAttuale();
    if (valore == null) return;
    setState(() => _memoria += valore);
  }

  void _memoriaMeno() {
    final valore = _valoreAttuale();
    if (valore == null) return;
    setState(() => _memoria -= valore);
  }

  void _memoriaRichiama() {
    setState(() {
      _espressione.text = MotoreCalcolo.valorePerEspressione(
        _memoria,
        _decimali,
      );
      _aggiornaDisplayDaNumero(_memoria);
      _appenaCalcolato = true;
    });
  }

  void _memoriaCancella() {
    setState(() => _memoria = 0);
  }

  /// Rimette nella casella il calcolo di quella riga, pronto da modificare.
  void _riusaDalNastro(VoceNastro voce) {
    setState(() {
      _scrivi(voce.formula, voce.formula.length);
      // Le cifre nuove si aggiungono, non cancellano l'espressione.
      _appenaCalcolato = false;
      _anteprima();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoriCalcolatrice.sfondo,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, vincoli) {
            // Su iPad la calcolatrice resta larga come un telefono.
            final larghezza = vincoli.maxWidth > 520 ? 520.0 : vincoli.maxWidth;
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: larghezza,
                height: vincoli.maxHeight,
                child: Column(
                  children: [
                    _intestazione(),
                    if (_mostraNastro) _pannelloNastro(),
                    _casellaEspressione(),
                    _displayRisultato(),
                    Expanded(child: _tastiera()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _intestazione() {
    return Container(
      width: double.infinity,
      color: ColoriCalcolatrice.intestazione,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Column(
        children: [
          Row(
            children: [
              PulsanteIntestazione.icona(
                Icons.history,
                colore: ColoriCalcolatrice.arancio,
                suggerimento: _mostraNastro
                    ? 'Nascondi nastro'
                    : 'Mostra nastro',
                abbassato: _mostraNastro,
                onPremuto: () => setState(() => _mostraNastro = !_mostraNastro),
              ),
              const SizedBox(width: 6),
              PulsanteIntestazione.testo(
                'RAI',
                colore: const Color(0xFF0066CC),
                onPremuto: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PaginaRai()),
                  );
                },
              ),
              const SizedBox(width: 6),
              PulsanteIntestazione.testo(
                'RILIEVO',
                colore: const Color(0xFF2E7D32),
                onPremuto: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PaginaLavagna()),
                  );
                },
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Decimali:',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: ColoriCalcolatrice.testoScuro,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              DropdownButton<int>(
                value: _decimali,
                underline: const SizedBox.shrink(),
                items: List.generate(7, (i) {
                  return DropdownMenuItem(value: i, child: Text('$i'));
                }),
                onChanged: (valore) async {
                  if (valore == null) return;
                  setState(() {
                    _decimali = valore;
                    _anteprima();
                  });
                  await _salvaPreferenze();
                },
              ),
            ],
          ),
          if (_memoria != 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Memoria: ${MotoreCalcolo.formatta(_memoria, _decimali)}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6D4C2F)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pannelloNastro() {
    return Container(
      width: double.infinity,
      height: 140,
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: ColoriCalcolatrice.nastroSfondo,
        border: Border.all(color: const Color(0xFFD7C48A)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'Nastro',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: _nastro.isEmpty
                    ? null
                    : () => setState(_nastro.clear),
                child: const Text('Pulisci'),
              ),
            ],
          ),
          Expanded(
            child: _nastro.isEmpty
                ? const Center(
                    child: Text(
                      'Nessun calcolo ancora.',
                      style: TextStyle(color: Color(0xFF777777)),
                    ),
                  )
                : ListView.builder(
                    itemCount: _nastro.length,
                    itemBuilder: (context, index) {
                      final voce = _nastro[index];
                      return InkWell(
                        onTap: () => _riusaDalNastro(voce),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '${voce.espressione}  =  ${voce.risultato}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _casellaEspressione() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: TextField(
        controller: _espressione,
        focusNode: _focusEspressione,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(r'[0-9,\.\+\-−\*\/xX×÷:()% ]'),
          ),
        ],
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          hintText: 'Scrivi qui l\'espressione',
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: Color(0xFFBDBDBD)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: Color(0xFFBDBDBD)),
          ),
        ),
        onChanged: (_) {
          setState(() {
            _appenaCalcolato = false;
            _anteprima();
          });
        },
        onSubmitted: (_) => _calcola(daInvio: true),
      ),
    );
  }

  Widget _displayRisultato() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: ColoriCalcolatrice.displaySfondo,
      alignment: Alignment.centerRight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          _display,
          style: const TextStyle(
            color: ColoriCalcolatrice.displayTesto,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }

  Widget _tastiera() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 0, 5, 6),
      child: Column(
        children: [
          _riga([
            _tasto('Azzera', ColoriCalcolatrice.rosso, _azzera, dimensione: 18),
            _tasto(
              'Annulla',
              ColoriCalcolatrice.verde,
              _annulla,
              dimensione: 18,
            ),
            _tasto('%', ColoriCalcolatrice.marrone, _percentuale),
            _tasto(
              'IVA',
              ColoriCalcolatrice.marrone,
              _applicaIva,
              pressioneLunga: _scegliIva,
            ),
          ]),
          _riga([
            _tasto(
              'CM',
              ColoriCalcolatrice.marrone,
              _memoriaCancella,
              dimensione: 18,
            ),
            _tasto(
              'M+',
              ColoriCalcolatrice.marrone,
              _memoriaPiu,
              dimensione: 18,
            ),
            _tasto(
              'M−',
              ColoriCalcolatrice.marrone,
              _memoriaMeno,
              dimensione: 18,
            ),
            _tasto(
              'RM',
              ColoriCalcolatrice.marrone,
              _memoriaRichiama,
              dimensione: 18,
            ),
          ]),
          _riga([
            _numero('7'),
            _numero('8'),
            _numero('9'),
            _tasto('÷', ColoriCalcolatrice.blu, () => _inserisci('÷')),
          ]),
          _riga([
            _numero('4'),
            _numero('5'),
            _numero('6'),
            _tasto('×', ColoriCalcolatrice.blu, () => _inserisci('×')),
          ]),
          _riga([
            _numero('1'),
            _numero('2'),
            _numero('3'),
            _tasto('−', ColoriCalcolatrice.blu, () => _inserisci('−')),
          ]),
          _riga([
            _numero('0'),
            _tasto(
              ',',
              ColoriCalcolatrice.giallo,
              () => _inserisci(','),
              coloreTesto: ColoriCalcolatrice.testoScuro,
              dimensione: 28,
            ),
            _tasto('=', ColoriCalcolatrice.verde, _calcola),
            _tasto('+', ColoriCalcolatrice.blu, () => _inserisci('+')),
          ]),
        ],
      ),
    );
  }

  Widget _riga(List<Widget> tasti) {
    return Expanded(
      child: Row(children: tasti.map((t) => Expanded(child: t)).toList()),
    );
  }

  Widget _numero(String cifra) {
    return _tasto(
      cifra,
      ColoriCalcolatrice.giallo,
      () => _inserisci(cifra),
      coloreTesto: ColoriCalcolatrice.testoScuro,
      dimensione: 26,
    );
  }

  Widget _tasto(
    String testo,
    Color colore,
    VoidCallback azione, {
    Color coloreTesto = ColoriCalcolatrice.testoChiaro,
    double dimensione = 22,
    VoidCallback? pressioneLunga,
  }) {
    return PulsanteCalcolatrice(
      testo: testo,
      colore: colore,
      coloreTesto: coloreTesto,
      dimensioneTesto: dimensione,
      onPremuto: azione,
      onPressioneLunga: pressioneLunga,
    );
  }
}
