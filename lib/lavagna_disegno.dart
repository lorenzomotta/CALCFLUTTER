import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';
import 'raccordi_muri.dart';

/// Prepara il testo libero. La grandezza resta quella della lavagna:
/// dopo lo zoom il testo diventa più grande o più piccolo.
TextPainter preparaTestoLavagna(
  String testo, {
  Color colore = Colors.black,
}) {
  return TextPainter(
    text: TextSpan(
      text: testo,
      style: TextStyle(
        color: colore,
        fontSize: corpoTestoLavagna,
        fontWeight: FontWeight.w600,
        height: 1.15,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

/// Prepara l'etichetta dell'apertura, per esempio F1.
TextPainter preparaSiglaApertura(String sigla, {Color colore = Colors.black}) {
  return TextPainter(
    text: TextSpan(
      text: sigla,
      style: TextStyle(
        color: colore,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

/// Disegna linee, muri, punti numerati e testi liberi sulla lavagna.
class PittoreLavagna extends CustomPainter {
  PittoreLavagna({
    required this.tratti,
    required this.punti,
    required this.trattoInCorso,
    required this.scala,
    required this.spostamento,
    this.testi = const [],
    this.aperture = const [],
    this.tipoInCorso = TipoTratto.linea,
    this.puntoSelezionato,
    this.testoSelezionato,
    this.aperturaSelezionata,
    this.lineaEvidenziata,
    this.agganci = const [],
    this.maniglie = const [],
    this.puntiCollegati = const {},
    this.sfondo,
    this.immagineSfondo,
    this.foglio,
  });

  /// Pianta sotto il disegno, con la sua immagine già caricata.
  final SfondoLavagna? sfondo;
  final ui.Image? immagineSfondo;

  /// Misura fissa del foglio. Se manca, vale la grandezza dello schermo.
  final Size? foglio;

  final List<TrattoLavagna> tratti;
  final List<PuntoNumerato> punti;
  final List<TestoLavagna> testi;
  final List<AperturaLavagna> aperture;
  final List<PuntoLavagna> trattoInCorso;
  final TipoTratto tipoInCorso;
  final double scala;
  final Offset spostamento;
  final int? puntoSelezionato;
  final TestoLavagna? testoSelezionato;
  final AperturaLavagna? aperturaSelezionata;
  final int? lineaEvidenziata;
  final List<PuntoLavagna> agganci;

  /// Vertici del muro scelto, da trascinare con il dito.
  final List<PuntoLavagna> maniglie;
  final Set<int> puntiCollegati;

  @override
  void paint(Canvas canvas, Size schermo) {
    final size = foglio ?? schermo;
    canvas.save();
    canvas.clipRect(Offset.zero & schermo);
    canvas.translate(spostamento.dx, spostamento.dy);
    canvas.scale(scala);
    // Lo sfondo passa dallo stesso zoom dei muri, quindi restano allineati.
    _disegnaSfondo(canvas, size);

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
      if (tratti[i].tipo != TipoTratto.linea) continue;
      _disegnaTratto(
        canvas,
        size,
        tratti[i],
        evidenziato: i == lineaEvidenziata,
        penna: penna,
        pennaEvidenziata: pennaEvidenziata,
      );
    }
    if (trattoInCorso.isNotEmpty && tipoInCorso == TipoTratto.linea) {
      _disegnaTratto(
        canvas,
        size,
        TrattoLavagna(punti: trattoInCorso, tipo: tipoInCorso),
        evidenziato: false,
        penna: penna,
        pennaEvidenziata: pennaEvidenziata,
      );
    }

    final contorno = contornoMuri(
      tratti: tratti,
      area: size,
      evidenziato: lineaEvidenziata,
      inCorso: trattoInCorso,
      tipoInCorso: tipoInCorso,
    );
    for (final pezzo in contorno) {
      canvas.drawLine(
        pezzo.a,
        pezzo.b,
        Paint()
          ..color = pezzo.evidenziato ? const Color(0xFFE65100) : Colors.black
          ..strokeWidth = 1.6 / scala
          ..strokeCap = StrokeCap.butt
          ..style = PaintingStyle.stroke,
      );
    }

    for (var i = 0; i < aperture.length; i++) {
      _disegnaApertura(canvas, size, aperture[i], siglaApertura(aperture, i));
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

    for (final testo in testi) {
      final pittore = preparaTestoLavagna(
        testo.testo,
        colore: identical(testo, testoSelezionato)
            ? const Color(0xFFE65100)
            : Colors.black,
      );
      pittore.paint(
        canvas,
        Offset(testo.x * size.width, testo.y * size.height),
      );
    }

    for (final maniglia in maniglie) {
      final centro = Offset(maniglia.x * size.width, maniglia.y * size.height);
      canvas.drawCircle(centro, 9 / scala, Paint()..color = Colors.white);
      canvas.drawCircle(
        centro,
        9 / scala,
        Paint()
          ..color = const Color(0xFFE65100)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 / scala,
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

  void _disegnaSfondo(Canvas canvas, Size size) {
    final dati = sfondo;
    final immagine = immagineSfondo;
    if (dati == null || immagine == null) return;
    canvas.drawImageRect(
      immagine,
      Offset.zero & Size(immagine.width.toDouble(), immagine.height.toDouble()),
      rettangoloSfondo(dati, size),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, dati.opacita.clamp(0.0, 1.0))
        ..filterQuality = FilterQuality.medium,
    );
  }

  void _disegnaTratto(
    Canvas canvas,
    Size size,
    TrattoLavagna tratto, {
    required bool evidenziato,
    required Paint penna,
    required Paint pennaEvidenziata,
  }) {
    if (tratto.punti.length < 2) return;

    final percorso = Path()
      ..moveTo(
        tratto.punti.first.x * size.width,
        tratto.punti.first.y * size.height,
      );
    for (final punto in tratto.punti.skip(1)) {
      percorso.lineTo(punto.x * size.width, punto.y * size.height);
    }
    canvas.drawPath(percorso, evidenziato ? pennaEvidenziata : penna);
  }

  /// Rettangolo dentro lo spessore del muro, con la sigla al centro.
  void _disegnaApertura(
    Canvas canvas,
    Size size,
    AperturaLavagna apertura,
    String sigla,
  ) {
    final inizio = Offset(apertura.x1 * size.width, apertura.y1 * size.height);
    final fine = Offset(apertura.x2 * size.width, apertura.y2 * size.height);
    final direzione = fine - inizio;
    final lunghezza = direzione.distance;
    if (lunghezza == 0) return;

    final normale =
        Offset(-direzione.dy, direzione.dx) / lunghezza * (apertura.spessore / 2);
    final rettangolo = Path()
      ..moveTo(inizio.dx + normale.dx, inizio.dy + normale.dy)
      ..lineTo(fine.dx + normale.dx, fine.dy + normale.dy)
      ..lineTo(fine.dx - normale.dx, fine.dy - normale.dy)
      ..lineTo(inizio.dx - normale.dx, inizio.dy - normale.dy)
      ..close();

    final colore = identical(apertura, aperturaSelezionata)
        ? const Color(0xFFE65100)
        : Colors.black;
    canvas.drawPath(rettangolo, Paint()..color = Colors.white);
    canvas.drawPath(
      rettangolo,
      Paint()
        ..color = colore
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 / scala,
    );

    final centro = Offset(
      (inizio.dx + fine.dx) / 2,
      (inizio.dy + fine.dy) / 2,
    );
    final testo = preparaSiglaApertura(sigla, colore: colore);
    testo.paint(
      canvas,
      Offset(centro.dx - testo.width / 2, centro.dy - testo.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant PittoreLavagna oldDelegate) => true;
}
