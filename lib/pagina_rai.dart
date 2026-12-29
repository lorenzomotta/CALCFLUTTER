import 'package:material_ui/material_ui.dart';

import 'campo_giallo_rai.dart';
import 'motore_calcolo.dart';
import 'motore_rai.dart';

/// Una apertura con i campi da compilare e i risultati calcolati.
class AperturaRai {
  AperturaRai()
    : larghezza = TextEditingController(),
      altezza = TextEditingController(),
      hdavanzale = TextEditingController(),
      imposta = TextEditingController(text: '0,20'),
      sporgenza = TextEditingController();

  AperturaRai.copia(AperturaRai altra)
    : larghezza = TextEditingController(text: altra.larghezza.text),
      altezza = TextEditingController(text: altra.altezza.text),
      hdavanzale = TextEditingController(text: altra.hdavanzale.text),
      imposta = TextEditingController(text: altra.imposta.text),
      sporgenza = TextEditingController(text: altra.sporgenza.text);

  final TextEditingController larghezza;
  final TextEditingController altezza;
  final TextEditingController hdavanzale;
  final TextEditingController imposta;
  final TextEditingController sporgenza;

  AperturaCalcolata risultato = MotoreRai.calcolaApertura(
    larghezza: '',
    altezza: '',
    hdavanzale: '',
    imposta: '0,20',
    sporgenza: '',
  );

  void ricalcola() {
    risultato = MotoreRai.calcolaApertura(
      larghezza: larghezza.text,
      altezza: altezza.text,
      hdavanzale: hdavanzale.text,
      imposta: imposta.text,
      sporgenza: sporgenza.text,
    );
  }

  void dispose() {
    larghezza.dispose();
    altezza.dispose();
    hdavanzale.dispose();
    imposta.dispose();
    sporgenza.dispose();
  }
}

/// Schermata mobile del calcolo RAI, come nel file HTML.
class PaginaRai extends StatefulWidget {
  const PaginaRai({super.key});

  @override
  State<PaginaRai> createState() => _PaginaRaiState();
}

class _PaginaRaiState extends State<PaginaRai> {
  final TextEditingController _rapportoRichiesto = TextEditingController(
    text: '8,00',
  );
  final TextEditingController _specifica = TextEditingController();
  final PageController _pagine = PageController();
  final List<AperturaRai> _aperture = [];

  int _indice = 0;
  double _supUtile = 0;

  @override
  void initState() {
    super.initState();
    _aperture.add(AperturaRai());
    _ricalcolaTutto();
  }

  @override
  void dispose() {
    _rapportoRichiesto.dispose();
    _specifica.dispose();
    _pagine.dispose();
    for (final apertura in _aperture) {
      apertura.dispose();
    }
    super.dispose();
  }

  void _ricalcolaTutto() {
    for (final apertura in _aperture) {
      apertura.ricalcola();
    }
    _aggiornaSuperficie();
  }

  void _aggiornaSuperficie() {
    final testo = _specifica.text.trim();
    if (testo.isEmpty) {
      _supUtile = 0;
      return;
    }
    final risultato = MotoreCalcolo.calcola(testo);
    _supUtile = risultato.riuscito ? risultato.valore! : 0;
  }

  double get _areaTotale {
    var totale = 0.0;
    for (final apertura in _aperture) {
      totale += apertura.risultato.area;
    }
    return totale;
  }

  double get _rapporto => MotoreRai.calcolaRapporto(_supUtile, _areaTotale);

  bool get _verificato => MotoreRai.rapportoVerificato(
    _rapporto,
    MotoreRai.parseIT(_rapportoRichiesto.text),
  );

  void _aggiungi() {
    setState(() {
      _aperture.add(AperturaRai());
      _indice = _aperture.length - 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pagine.hasClients) {
        _pagine.animateToPage(
          _indice,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _elimina() async {
    if (_aperture.length == 1) {
      _avviso('Deve restare almeno un\'apertura');
      return;
    }
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Elimina apertura'),
          content: Text('Vuoi eliminare l\'apertura ${_indice + 1}?'),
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
      final daTogliere = _aperture.removeAt(_indice);
      daTogliere.dispose();
      if (_indice >= _aperture.length) {
        _indice = _aperture.length - 1;
      }
    });
    if (_pagine.hasClients) {
      _pagine.jumpToPage(_indice);
    }
  }

  void _duplica() {
    setState(() {
      final copia = AperturaRai.copia(_aperture[_indice]);
      copia.ricalcola();
      _aperture.add(copia);
      _indice = _aperture.length - 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pagine.hasClients) {
        _pagine.animateToPage(
          _indice,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _avviso(String testo) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo)));
  }

  @override
  Widget build(BuildContext context) {
    // Quando si apre la tastiera lo schermo si restringe.
    // Nascondiamo il piede, altrimenti copre i campi da compilare.
    final tastieraAperta = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0066CC),
        foregroundColor: Colors.white,
        title: const Text('Calcolo RAI'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, vincoli) {
            // Se resta poco spazio, il piede coprirebbe i campi gialli.
            final pocoSpazio = vincoli.maxHeight < 500;
            final compatta = tastieraAperta || pocoSpazio;
            return Column(
              children: [
                _testataLocale(compatta: compatta),
                _navigazioneAperture(),
                Expanded(child: _caroselloAperture(tastieraAperta: compatta)),
                if (!compatta) _piedeRisultati(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _testataLocale({required bool compatta}) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(8, compatta ? 4 : 8, 8, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFF0066CC), width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: compatta ? 4 : 6,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF0066CC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
            ),
            child: const Text(
              'LOCALE 1',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              10,
              compatta ? 4 : 6,
              10,
              compatta ? 4 : 6,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const _Etichetta('IDLOC'),
                    const SizedBox(width: 6),
                    _campoSoloLettura('1'),
                    const SizedBox(width: 10),
                    const Expanded(child: _Etichetta('RAPPORTO RICHIESTO')),
                    SizedBox(
                      width: 72,
                      child: CampoGialloRai(
                        key: const ValueKey('rapporto-richiesto'),
                        controller: _rapportoRichiesto,
                        soloNumeri: true,
                        centrato: true,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compatta ? 4 : 8),
                if (!compatta) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _Etichetta('Determinazione superficie'),
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  children: [
                    Expanded(
                      child: CampoGialloRai(
                        key: const ValueKey('specifica-superficie'),
                        controller: _specifica,
                        hint: 'Esempio: 4,20*3,50',
                        soloNumeri: false,
                        onChanged: (_) => setState(_aggiornaSuperficie),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9F9F9),
                        border: Border.all(color: const Color(0xFFCCCCCC)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        MotoreRai.formatIT(_supUtile),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navigazioneAperture() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: Row(
        children: [
          const Text(
            'Aperture',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF0066CC),
            ),
          ),
          const Spacer(),
          Text(
            '${_indice + 1} / ${_aperture.length}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _caroselloAperture({required bool tastieraAperta}) {
    return Column(
      children: [
        if (_aperture.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Wrap(
              spacing: 6,
              children: List.generate(_aperture.length, (i) {
                final attivo = i == _indice;
                return GestureDetector(
                  onTap: () {
                    _pagine.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                    );
                  },
                  child: Container(
                    width: attivo ? 12 : 9,
                    height: attivo ? 12 : 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: attivo
                          ? const Color(0xFF0066CC)
                          : const Color(0xFFB0BEC5),
                    ),
                  ),
                );
              }),
            ),
          ),
        Expanded(
          child: PageView.builder(
            controller: _pagine,
            itemCount: _aperture.length,
            onPageChanged: (i) => setState(() => _indice = i),
            itemBuilder: (context, index) {
              return _schedaApertura(index, tastieraAperta: tastieraAperta);
            },
          ),
        ),
      ],
    );
  }

  Widget _schedaApertura(int index, {required bool tastieraAperta}) {
    final apertura = _aperture[index];
    final r = apertura.risultato;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFF),
            border: Border.all(color: const Color(0xFFC9D6E5)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Apertura ${index + 1}',
                style: const TextStyle(
                  color: Color(0xFF0066CC),
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              Visibility(
                visible: !tastieraAperta,
                maintainState: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(child: _riquadroMeta('ID Locale', '1')),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _riquadroMeta('ID Apertura', '${index + 1}'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                key: ValueKey('campi-apertura-$index'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _rigaCampo(
                      'L',
                      apertura.larghezza,
                      apertura,
                      chiave: 'L-$index',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _rigaCampo(
                      'A',
                      apertura.altezza,
                      apertura,
                      chiave: 'A-$index',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _rigaCampo(
                      'HD',
                      apertura.hdavanzale,
                      apertura,
                      chiave: 'HD-$index',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _rigaCampo(
                      'IMP',
                      apertura.imposta,
                      apertura,
                      chiave: 'IMP-$index',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _rigaCampo(
                      'SP',
                      apertura.sporgenza,
                      apertura,
                      chiave: 'SP-$index',
                    ),
                  ),
                ],
              ),
              Visibility(
                visible: !tastieraAperta,
                maintainState: true,
                child: const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(
                    'L larghezza  ·  A altezza  ·  HD davanzale\nIMP imposta  ·  SP sporgenza  ·  A.Fin area finestrata',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: Color(0xFF556677)),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _riquadroCalcolo('HTot', MotoreRai.formatIT(r.htot)),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _riquadroCalcolo('L/2', MotoreRai.formatIT(r.l2, 3)),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _riquadroCalcolo(
                      '1/3',
                      MotoreRai.formatIT(r.terzo, 3),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _riquadroCalcolo(
                      'Intero',
                      MotoreRai.formatIT(r.intero),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _riquadroCalcolo(
                      'A.Fin',
                      MotoreRai.formatIT(r.area),
                      evidenza: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rigaCampo(
    String etichetta,
    TextEditingController controller,
    AperturaRai apertura, {
    required String chiave,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            etichetta,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF003366),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 2),
          CampoGialloRai(
            key: ValueKey(chiave),
            controller: controller,
            centrato: true,
            soloNumeri: true,
            onChanged: (_) => setState(apertura.ricalcola),
          ),
        ],
      ),
    );
  }

  Widget _piedeRisultati() {
    final ok = _verificato;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 6,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _totaleBox(
                  'Superficie Locale',
                  MotoreRai.formatIT(_supUtile),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _totaleBox(
                  'Area finestrata tot.',
                  MotoreRai.formatIT(_areaTotale),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _totaleBox(
                  ok ? 'Rapporto' : 'NON VERIFICATO',
                  MotoreRai.formatIT(_rapporto),
                  sfondo: ok
                      ? const Color(0xFFCCFF99)
                      : const Color(0xFFFF6666),
                  testo: ok ? Colors.black : Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _bottoneTondo(
                '+',
                const Color(0xFF0066CC),
                Colors.white,
                _aggiungi,
              ),
              const SizedBox(width: 16),
              _bottoneTondo('×', Colors.black, Colors.white, _elimina),
              const SizedBox(width: 16),
              _bottoneTondo(
                'D',
                const Color(0xFFFFCC00),
                Colors.black,
                _duplica,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _totaleBox(
    String titolo,
    String valore, {
    Color sfondo = const Color(0xFFF5F5F5),
    Color testo = Colors.black,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: sfondo,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Text(
            titolo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          Text(
            valore,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: testo,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottoneTondo(
    String testo,
    Color sfondo,
    Color coloreTesto,
    VoidCallback azione,
  ) {
    return SizedBox(
      width: 42,
      height: 42,
      child: ElevatedButton(
        onPressed: azione,
        style: ElevatedButton.styleFrom(
          backgroundColor: sfondo,
          foregroundColor: coloreTesto,
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        child: Text(
          testo,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _riquadroMeta(String titolo, String valore) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Text(
            titolo,
            style: const TextStyle(fontSize: 11, color: Color(0xFF556677)),
          ),
          Text(
            valore,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF003366),
            ),
          ),
        ],
      ),
    );
  }

  Widget _riquadroCalcolo(
    String titolo,
    String valore, {
    bool evidenza = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: evidenza ? const Color(0xFFFFF3F3) : const Color(0xFFF7F7F7),
        border: Border.all(color: const Color(0xFFDDDDDD)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Text(
            titolo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11),
          ),
          Text(
            valore,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _campoSoloLettura(String valore) {
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFCCCCCC)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(valore, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

class _Etichetta extends StatelessWidget {
  const _Etichetta(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) {
    return Text(
      testo,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: Color(0xFF003366),
        fontSize: 12,
      ),
    );
  }
}
