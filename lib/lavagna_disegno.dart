import 'package:material_ui/material_ui.dart';

import 'dati_lavagna.dart';

/// Disegna linee e punti numerati sulla lavagna.
class PittoreLavagna extends CustomPainter {
  PittoreLavagna({
    required this.tratti,
    required this.punti,
    required this.trattoInCorso,
    required this.scala,
    required this.spostamento,
    this.puntoSelezionato,
    this.lineaEvidenziata,
    this.agganci = const [],
    this.puntiCollegati = const {},
  });

  final List<List<PuntoLavagna>> tratti;
  final List<PuntoNumerato> punti;
  final List<PuntoLavagna> trattoInCorso;
  final double scala;
  final Offset spostamento;
  final int? puntoSelezionato;
  final int? lineaEvidenziata;
  final List<PuntoLavagna> agganci;
  final Set<int> puntiCollegati;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(spostamento.dx, spostamento.dy);
    canvas.scale(scala);

    final penna = Paint()
      ..color = Colors.black
      ..strokeWidth = 3 / scala
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final pennaEvidenziata = Paint()
      ..color = const Color(0xFFE65100)
      ..strokeWidth = 5 / scala
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < tratti.length; i++) {
      _disegnaTratto(
        canvas,
        size,
        tratti[i],
        i == lineaEvidenziata ? pennaEvidenziata : penna,
      );
    }
    if (trattoInCorso.isNotEmpty) {
      _disegnaTratto(canvas, size, trattoInCorso, penna);
    }

    for (final punto in punti) {
      final centro = Offset(punto.x * size.width, punto.y * size.height);
      final selezionato = punto.numero == puntoSelezionato;
      final collegato = puntiCollegati.contains(punto.numero);
      final raggio = (selezionato ? 17.0 : 14.0) / scala;
      final colore = selezionato
          ? const Color(0xFFE65100)
          : collegato
          ? const Color(0xFF2E7D32)
          : const Color(0xFF0066CC);
      canvas.drawCircle(centro, raggio, Paint()..color = colore);
      canvas.drawCircle(
        centro,
        raggio,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scala,
      );

      final testo = TextPainter(
        text: TextSpan(
          text: '${punto.numero}',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13 / scala,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      testo.paint(
        canvas,
        Offset(centro.dx - testo.width / 2, centro.dy - testo.height / 2),
      );
    }

    final segno = Paint()
      ..color = const Color(0xFFE65100)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 / scala;
    for (final aggancio in agganci) {
      final centro = Offset(aggancio.x * size.width, aggancio.y * size.height);
      final lato = 8 / scala;
      canvas.drawRect(
        Rect.fromCenter(center: centro, width: lato * 2, height: lato * 2),
        segno,
      );
    }

    canvas.restore();
  }

  void _disegnaTratto(
    Canvas canvas,
    Size size,
    List<PuntoLavagna> tratto,
    Paint penna,
  ) {
    if (tratto.length < 2) return;
    final percorso = Path()
      ..moveTo(tratto.first.x * size.width, tratto.first.y * size.height);
    for (final punto in tratto.skip(1)) {
      percorso.lineTo(punto.x * size.width, punto.y * size.height);
    }
    canvas.drawPath(percorso, penna);
  }

  @override
  bool shouldRepaint(covariant PittoreLavagna oldDelegate) => true;
}
