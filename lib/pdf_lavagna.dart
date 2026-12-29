import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'dati_lavagna.dart';

/// Nome del file PDF, senza caratteri che il telefono non accetta.
String nomeFilePdf(String nome) {
  final pulito = nome.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  return '${pulito.isEmpty ? 'Lavagna' : pulito}.pdf';
}

/// Crea un foglio A4 verticale: 2/3 lavagna e 1/3 misure.
Future<Uint8List> creaPdfLavagna({
  required String nome,
  required DatiLavagna dati,
}) async {
  final regolare = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
  );
  final medio = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Medium.ttf'),
  );

  const margine = 20.0;
  final altezzaPagina = PdfPageFormat.a4.height - margine * 2;
  const altezzaTitolo = 18.0;
  const spazioTitolo = 6.0;
  const spazioSezioni = 8.0;
  final resto = altezzaPagina - altezzaTitolo - spazioTitolo - spazioSezioni;
  final altezzaLavagna = resto * 2 / 3;
  final altezzaMisure = resto / 3;

  final righe = dati.misure
      .where(
        (misura) =>
            misura.punto.trim().isNotEmpty ||
            misura.altroPunto.trim().isNotEmpty ||
            misura.distanza.trim().isNotEmpty,
      )
      .toList();

  final altezzaRiga = _altezzaRiga(righe.length, altezzaMisure);
  final righePrimaPagina = _quanteRighe(altezzaMisure, altezzaRiga);
  final prime = righe.take(righePrimaPagina).toList();
  final altre = righe.skip(righePrimaPagina).toList();

  final documento = pw.Document();
  documento.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(margine),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.SizedBox(
              height: altezzaTitolo,
              child: pw.Text(
                nome,
                style: pw.TextStyle(font: medio, fontSize: 14),
              ),
            ),
            pw.SizedBox(height: spazioTitolo),
            pw.Container(
              height: altezzaLavagna,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.blue800, width: 1.2),
              ),
              child: pw.CustomPaint(
                painter: (canvas, size) {
                  _disegnaLavagna(
                    canvas,
                    size,
                    dati,
                    medio.getFont(context),
                  );
                },
              ),
            ),
            pw.SizedBox(height: spazioSezioni),
            pw.SizedBox(
              height: altezzaMisure,
              child: _tabellaMisure(
                righe: prime,
                regolare: regolare,
                medio: medio,
                altezzaRiga: altezzaRiga,
                continua: false,
              ),
            ),
          ],
        );
      },
    ),
  );

  var inizio = 0;
  while (inizio < altre.length) {
    final quante = _quanteRighe(altezzaPagina - 8, 16);
    final fetta = altre.skip(inizio).take(quante).toList();
    documento.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(margine),
        build: (context) {
          return _tabellaMisure(
            righe: fetta,
            regolare: regolare,
            medio: medio,
            altezzaRiga: 16,
            continua: true,
          );
        },
      ),
    );
    inizio += fetta.length;
  }

  return documento.save();
}

double _altezzaRiga(int quante, double altezzaMisure) {
  if (quante == 0) return 16;
  final disponibile = altezzaMisure - 36;
  final serve = disponibile / (quante + 1);
  return serve.clamp(11, 16);
}

int _quanteRighe(double altezza, double altezzaRiga) {
  final disponibile = altezza - 36;
  return math.max(1, (disponibile / altezzaRiga).floor() - 1);
}

pw.Widget _tabellaMisure({
  required List<MisuraLavagna> righe,
  required pw.Font regolare,
  required pw.Font medio,
  required double altezzaRiga,
  required bool continua,
}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Text(
        continua ? 'Misure, continua' : 'Misure',
        style: pw.TextStyle(font: medio, fontSize: 12, color: PdfColors.blue800),
      ),
      pw.SizedBox(height: 4),
      if (righe.isEmpty)
        pw.Text(
          'Nessuna misura scritta.',
          style: pw.TextStyle(font: regolare, fontSize: 10),
        )
      else ...[
        _rigaTabella(
          punto: 'Punto',
          altro: 'Altro punto',
          distanza: 'Distanza',
          font: medio,
          altezza: altezzaRiga,
          titolo: true,
        ),
        for (final misura in righe)
          _rigaTabella(
            punto: misura.punto,
            altro: misura.altroPunto,
            distanza: misura.distanza,
            font: regolare,
            altezza: altezzaRiga,
            titolo: false,
          ),
      ],
    ],
  );
}

pw.Widget _rigaTabella({
  required String punto,
  required String altro,
  required String distanza,
  required pw.Font font,
  required double altezza,
  required bool titolo,
}) {
  final stile = pw.TextStyle(font: font, fontSize: titolo ? 9 : 10);
  return pw.Container(
    height: altezza,
    decoration: pw.BoxDecoration(
      border: pw.Border(
        bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.4),
      ),
      color: titolo ? PdfColors.blue50 : null,
    ),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(punto, textAlign: pw.TextAlign.center, style: stile),
        ),
        pw.Expanded(
          child: pw.Text(altro, textAlign: pw.TextAlign.center, style: stile),
        ),
        pw.Expanded(
          child: pw.Text(distanza, textAlign: pw.TextAlign.center, style: stile),
        ),
      ],
    ),
  );
}

class _Riquadro {
  const _Riquadro({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get larghezza => math.max(maxX - minX, 0.12);
  double get altezza => math.max(maxY - minY, 0.12);
}

_Riquadro _riquadro(DatiLavagna dati) {
  double? minX;
  double? minY;
  double? maxX;
  double? maxY;

  void aggiungi(double x, double y) {
    minX = minX == null ? x : math.min(minX!, x);
    minY = minY == null ? y : math.min(minY!, y);
    maxX = maxX == null ? x : math.max(maxX!, x);
    maxY = maxY == null ? y : math.max(maxY!, y);
  }

  for (final tratto in dati.tratti) {
    for (final punto in tratto) {
      aggiungi(punto.x, punto.y);
    }
  }
  for (final punto in dati.punti) {
    aggiungi(punto.x, punto.y);
  }

  if (minX == null) {
    return const _Riquadro(minX: 0, minY: 0, maxX: 1, maxY: 1);
  }

  final margine = math.max(maxX! - minX!, maxY! - minY!) * 0.08 + 0.03;
  return _Riquadro(
    minX: minX! - margine,
    minY: minY! - margine,
    maxX: maxX! + margine,
    maxY: maxY! + margine,
  );
}

void _disegnaLavagna(
  PdfGraphics canvas,
  PdfPoint size,
  DatiLavagna dati,
  PdfFont font,
) {
  final riquadro = _riquadro(dati);
  const bordo = 8.0;
  final areaLarga = size.x - bordo * 2;
  final areaAlta = size.y - bordo * 2;
  final scala = math.min(
    areaLarga / riquadro.larghezza,
    areaAlta / riquadro.altezza,
  );
  final disegnoLargo = riquadro.larghezza * scala;
  final disegnoAlto = riquadro.altezza * scala;
  final sinistra = (size.x - disegnoLargo) / 2;
  final alto = (size.y - disegnoAlto) / 2;

  PdfPoint punto(double x, double y) {
    final sx = sinistra + (x - riquadro.minX) * scala;
    final syAlto = alto + (y - riquadro.minY) * scala;
    // Nel PDF l'origine è in basso: si ribalta la y della lavagna.
    return PdfPoint(sx, size.y - syAlto);
  }

  canvas
    ..setStrokeColor(PdfColors.black)
    ..setLineWidth(1.6)
    ..setLineCap(PdfLineCap.round)
    ..setLineJoin(PdfLineJoin.round);

  for (final tratto in dati.tratti) {
    if (tratto.length < 2) continue;
    final primo = punto(tratto.first.x, tratto.first.y);
    canvas.moveTo(primo.x, primo.y);
    for (final pezzo in tratto.skip(1)) {
      final prossimo = punto(pezzo.x, pezzo.y);
      canvas.lineTo(prossimo.x, prossimo.y);
    }
    canvas.strokePath();
  }

  const raggio = 9.0;
  for (final puntoLavagna in dati.punti) {
    final centro = punto(puntoLavagna.x, puntoLavagna.y);
    canvas
      ..setFillColor(PdfColors.blue800)
      ..drawEllipse(centro.x, centro.y, raggio, raggio)
      ..fillPath()
      ..setStrokeColor(PdfColors.white)
      ..setLineWidth(1.2)
      ..drawEllipse(centro.x, centro.y, raggio, raggio)
      ..strokePath();

    final testo = '${puntoLavagna.numero}';
    final corpo = testo.length > 2 ? 7.0 : 9.0;
    final metriche = font.stringMetrics(testo);
    final larghezza = metriche.advanceWidth * corpo;
    canvas
      ..setFillColor(PdfColors.white)
      ..drawString(
        font,
        corpo,
        testo,
        centro.x - larghezza / 2,
        centro.y - corpo * 0.35,
      );
  }
}
