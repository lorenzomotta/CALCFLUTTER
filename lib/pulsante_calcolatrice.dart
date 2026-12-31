import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'colori_calcolatrice.dart';
import 'effetto_rilievo.dart';

/// Un tasto della calcolatrice, con colore e testo personalizzabili.
class PulsanteCalcolatrice extends StatelessWidget {
  const PulsanteCalcolatrice({
    super.key,
    required this.testo,
    required this.colore,
    required this.onPremuto,
    this.coloreTesto = ColoriCalcolatrice.testoChiaro,
    this.dimensioneTesto = 22,
    this.onPressioneLunga,
  });

  final String testo;
  final Color colore;
  final Color coloreTesto;
  final double dimensioneTesto;
  final VoidCallback onPremuto;
  final VoidCallback? onPressioneLunga;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: EffettoRilievo(
        colore: colore,
        onPremuto: () {
          HapticFeedback.selectionClick();
          onPremuto();
        },
        onPressioneLunga: onPressioneLunga == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onPressioneLunga!();
              },
        child: Center(
          child: Text(
            testo,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: coloreTesto,
              fontSize: dimensioneTesto,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
