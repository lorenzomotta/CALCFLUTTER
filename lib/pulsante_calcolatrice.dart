import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'colori_calcolatrice.dart';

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
      child: Material(
        color: colore,
        elevation: 1.5,
        shadowColor: Colors.black54,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: const BorderSide(color: ColoriCalcolatrice.bordoTasto, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () {
            HapticFeedback.selectionClick();
            onPremuto();
          },
          onLongPress: onPressioneLunga == null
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
      ),
    );
  }
}
