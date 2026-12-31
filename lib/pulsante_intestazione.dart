import 'package:material_ui/material_ui.dart';

import 'effetto_rilievo.dart';

/// Pulsante piccolo della riga in alto: una scritta oppure un'icona.
class PulsanteIntestazione extends StatelessWidget {
  const PulsanteIntestazione.testo(
    String this.testo, {
    super.key,
    required this.colore,
    required this.onPremuto,
  }) : icona = null,
       suggerimento = null,
       abbassato = false;

  const PulsanteIntestazione.icona(
    IconData this.icona, {
    super.key,
    required this.colore,
    required this.onPremuto,
    required String this.suggerimento,
    this.abbassato = false,
  }) : testo = null;

  final String? testo;
  final IconData? icona;

  /// Spiega l'icona a chi ci passa sopra o usa la lettura dello schermo.
  final String? suggerimento;
  final Color colore;
  final VoidCallback onPremuto;
  final bool abbassato;

  @override
  Widget build(BuildContext context) {
    final pulsante = EffettoRilievo(
      colore: colore,
      onPremuto: onPremuto,
      spessore: 3,
      raggio: 6,
      abbassato: abbassato,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: SizedBox(
          height: 32,
          child: Center(
            widthFactor: 1,
            child: icona != null
                ? Icon(icona, color: Colors.white, size: 22)
                : Text(
                    testo!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
      ),
    );
    if (suggerimento == null) return pulsante;
    return Tooltip(message: suggerimento!, child: pulsante);
  }
}
