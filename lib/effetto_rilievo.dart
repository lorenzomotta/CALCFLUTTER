import 'package:material_ui/material_ui.dart';

/// Pulsante in rilievo: luce in alto, bordo scuro in basso.
/// Quando si preme, la faccia scende come un tasto vero.
class EffettoRilievo extends StatefulWidget {
  const EffettoRilievo({
    super.key,
    required this.colore,
    required this.onPremuto,
    required this.child,
    this.onPressioneLunga,
    this.spessore = 4,
    this.raggio = 8,
    this.abbassato = false,
  });

  final Color colore;
  final VoidCallback onPremuto;
  final VoidCallback? onPressioneLunga;
  final Widget child;

  /// Quanto sporge il tasto, in pixel.
  final double spessore;
  final double raggio;

  /// Tiene il tasto giù, per esempio quando il suo pannello è aperto.
  final bool abbassato;

  @override
  State<EffettoRilievo> createState() => _EffettoRilievoState();
}

class _EffettoRilievoState extends State<EffettoRilievo> {
  bool _premuto = false;

  void _cambia(bool premuto) {
    if (_premuto != premuto) setState(() => _premuto = premuto);
  }

  Color _schiarisci(double quanto) =>
      Color.lerp(widget.colore, Colors.white, quanto)!;

  Color _scurisci(double quanto) =>
      Color.lerp(widget.colore, Colors.black, quanto)!;

  @override
  Widget build(BuildContext context) {
    final giu = _premuto || widget.abbassato;
    final bordi = BorderRadius.circular(widget.raggio);
    // La somma dei due spazi non cambia: il tasto scende senza muovere gli altri.
    final discesa = giu ? widget.spessore - 1 : 0.0;

    return Listener(
      onPointerDown: (_) => _cambia(true),
      onPointerUp: (_) => _cambia(false),
      onPointerCancel: (_) => _cambia(false),
      child: Stack(
        children: [
          // Fianco del tasto, visibile sotto la faccia.
          Positioned.fill(
            top: widget.spessore,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _scurisci(0.42),
                borderRadius: bordi,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: giu ? 0.15 : 0.35),
                    blurRadius: giu ? 1 : 3,
                    offset: Offset(0, giu ? 0 : 1.5),
                  ),
                ],
              ),
            ),
          ),
          AnimatedPadding(
            duration: const Duration(milliseconds: 60),
            padding: EdgeInsets.only(
              top: discesa,
              bottom: widget.spessore - discesa,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: bordi,
                border: Border.all(color: _scurisci(0.25), width: 0.8),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: giu
                      ? [_scurisci(0.14), widget.colore]
                      : [_schiarisci(0.32), widget.colore, _scurisci(0.1)],
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: bordi,
                  onTap: widget.onPremuto,
                  onLongPress: widget.onPressioneLunga,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
