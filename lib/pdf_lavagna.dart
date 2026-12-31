import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'dati_lavagna.dart';
import 'geometria_lavagna.dart';
import 'raccordi_linee.dart';
import 'raccordi_muri.dart';

/// Nome del file PDF, senza caratteri che il telefono non accetta.
String nomeFilePdf(String nome) {
  final pulito = nome.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  return '${pulito.isEmpty ? 'Lavagna' : pulito}.pdf';
}

/// Grandezza del pallino di un punto nel PDF.
/// Se il rilievo è grande, [scala] è piccola e il punto si rimpicciolisce
/// insieme al disegno, così non copre muri e linee. Resta comunque leggibile.
double raggioPuntoPdf(double scala) => (scala * 0.018).clamp(4.5, 9.0).toDouble();

/// Crea un foglio A4 verticale: 2/3 lavagna e 1/3 misure.
/// [area] è la misura della lavagna sullo schermo: serve a tenere le stesse
/// proporzioni anche nel PDF.
/// [immagineSfondo] è il file JPG o PNG della pianta, se c'è.
Future<Uint8List> creaPdfLavagna({
  required String nome,
  required DatiLavagna dati,
  required Size area,
  Uint8List? immagineSfondo,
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
        final sfondo = immagineSfondo == null || dati.sfondo == null
            ? null
            : PdfImage.file(context.document, bytes: immagineSfondo);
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
                    area,
                    medio.getFont(context),
                    sfondo,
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

  if (dati.aperture.isNotEmpty) {
    final aperture = dati.aperture;
    var da = 0;
    while (da < aperture.length) {
      final quante = _quanteRighe(altezzaPagina - 8, 16);
      final fino = math.min(da + quante, aperture.length);
      final fetta = <int>[for (var i = da; i < fino; i++) i];
      documento.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(margine),
          build: (context) {
            return _tabellaAperture(
              aperture: aperture,
              indici: fetta,
              regolare: regolare,
              medio: medio,
            );
          },
        ),
      );
      da = fino;
    }
  }

  return documento.save();
}

pw.Widget _tabellaAperture({
  required List<AperturaLavagna> aperture,
  required List<int> indici,
  required pw.Font regolare,
  required pw.Font medio,
}) {
  pw.Widget cella(String testo, pw.Font font, {bool titolo = false}) {
    return pw.Expanded(
      child: pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: pw.Text(
          testo,
          style: pw.TextStyle(font: font, fontSize: titolo ? 9 : 10),
        ),
      ),
    );
  }

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Text(
        'Aperture',
        style: pw.TextStyle(font: medio, fontSize: 12, color: PdfColors.blue800),
      ),
      pw.SizedBox(height: 4),
      pw.Container(
        color: PdfColors.blue50,
        child: pw.Row(
          children: [
            cella('Sigla', medio, titolo: true),
            cella('Tipo', medio, titolo: true),
            cella('Larghezza', medio, titolo: true),
            cella('Altezza', medio, titolo: true),
            cella('Davanzale', medio, titolo: true),
          ],
        ),
      ),
      for (final indice in indici)
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.4),
            ),
          ),
          child: pw.Row(
            children: [
              cella(siglaApertura(aperture, indice), regolare),
              cella(aperture[indice].tipo, regolare),
              cella(aperture[indice].larghezza, regolare),
              cella(aperture[indice].altezza, regolare),
              cella(aperture[indice].davanzale, regolare),
            ],
          ),
        ),
    ],
  );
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

/// Rapporto tra altezza e larghezza della lavagna: serve a non deformarla.
/// Il foglio fisso, se c'è, vale più della misura dello schermo.
double _aspetto(DatiLavagna dati, Size area) {
  final foglio = foglioLavagna(dati) ?? area;
  return foglio.isEmpty ? 1 : foglio.height / foglio.width;
}

_Riquadro _riquadro(DatiLavagna dati, double aspetto) {
  double? minX;
  double? minY;
  double? maxX;
  double? maxY;

  void aggiungi(double x, double yFoglio) {
    final y = yFoglio * aspetto;
    minX = minX == null ? x : math.min(minX!, x);
    minY = minY == null ? y : math.min(minY!, y);
    maxX = maxX == null ? x : math.max(maxX!, x);
    maxY = maxY == null ? y : math.max(maxY!, y);
  }

  for (final tratto in dati.tratti) {
    for (final punto in tratto.punti) {
      aggiungi(punto.x, punto.y);
    }
  }
  for (final punto in dati.punti) {
    aggiungi(punto.x, punto.y);
  }
  for (final testo in dati.testi) {
    aggiungi(testo.x, testo.y);
    // Un piccolo spazio a destra e in basso, così il testo entra nel foglio.
    aggiungi(testo.x + 0.16, testo.y + 0.05);
  }
  for (final apertura in dati.aperture) {
    aggiungi(apertura.x1, apertura.y1);
    aggiungi(apertura.x2, apertura.y2);
  }

  final sfondo = dati.sfondo;
  if (sfondo != null) {
    aggiungi(sfondo.x, sfondo.y);
    aggiungi(sfondo.x + sfondo.larghezza, sfondo.y + sfondo.altezza);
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
  Size area,
  PdfFont font,
  PdfImage? immagineSfondo,
) {
  final aspetto = _aspetto(dati, area);
  final foglio = foglioLavagna(dati);
  final riquadro = _riquadro(dati, aspetto);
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
    final syAlto = alto + (y * aspetto - riquadro.minY) * scala;
    // Nel PDF l'origine è in basso: si ribalta la y della lavagna.
    return PdfPoint(sx, size.y - syAlto);
  }

  /// Con un foglio fisso il muro ha lo stesso spessore che si vede
  /// sulla pianta. Altrimenti resta quello solito del PDF.
  double spessoreMuro(double sulloSchermo) {
    if (foglio == null) return sulloSchermo >= 14 ? 7.0 : 4.0;
    return sulloSchermo * scala / foglio.width;
  }

  final sfondo = dati.sfondo;
  if (sfondo != null && immagineSfondo != null) {
    final bassoSinistra = punto(sfondo.x, sfondo.y + sfondo.altezza);
    final altoDestra = punto(sfondo.x + sfondo.larghezza, sfondo.y);
    canvas
      ..saveContext()
      ..setGraphicState(PdfGraphicState(opacity: sfondo.opacita))
      ..drawImage(
        immagineSfondo,
        bassoSinistra.x,
        bassoSinistra.y,
        altoDestra.x - bassoSinistra.x,
        altoDestra.y - bassoSinistra.y,
      )
      ..restoreContext();
  }

  canvas
    ..setLineCap(PdfLineCap.butt)
    ..setLineJoin(PdfLineJoin.miter);

  canvas
    ..setStrokeColor(PdfColors.black)
    ..setLineWidth(1.2);

  final trattiLinea = <TrattoLavagna>[];
  final segmentiLinea = <({Offset inizio, Offset fine, bool evidenziato})>[];
  for (final tratto in dati.tratti) {
    if (tratto.tipo != TipoTratto.linea || tratto.punti.length < 2) continue;
    trattiLinea.add(tratto);
    for (var i = 0; i < tratto.punti.length - 1; i++) {
      final a = punto(tratto.punti[i].x, tratto.punti[i].y);
      final b = punto(tratto.punti[i + 1].x, tratto.punti[i + 1].y);
      segmentiLinea.add((
        inizio: Offset(a.x, a.y),
        fine: Offset(b.x, b.y),
        evidenziato: false,
      ));
    }
  }
  canvas.setLineWidth(1.6);
  // Nel PDF le linee si uniscono come sullo schermo.
  final lineePronte = raccordaSegmentiLinea(segmentiLinea, portataMinima: 10);
  var indiceLinea = 0;
  for (final tratto in trattiLinea) {
    final pezzi = tratto.punti.length - 1;
    final primo = lineePronte[indiceLinea].a;
    canvas.moveTo(primo.dx, primo.dy);
    for (var i = 0; i < pezzi; i++) {
      final fine = lineePronte[indiceLinea + i].b;
      canvas.lineTo(fine.dx, fine.dy);
    }
    canvas.strokePath();
    indiceLinea += pezzi;
  }

  final segmentiMuro = <({Offset inizio, Offset fine, double spessore})>[];
  for (final tratto in dati.tratti) {
    if (tratto.tipo == TipoTratto.linea || tratto.punti.length < 2) continue;
    final spesso = spessoreMuro(spessoreTratto(tratto.tipo));
    for (var i = 0; i < tratto.punti.length - 1; i++) {
      final a = punto(tratto.punti[i].x, tratto.punti[i].y);
      final b = punto(tratto.punti[i + 1].x, tratto.punti[i + 1].y);
      segmentiMuro.add((
        inizio: Offset(a.x, a.y),
        fine: Offset(b.x, b.y),
        spessore: spesso,
      ));
    }
  }
  canvas
    ..setStrokeColor(PdfColors.black)
    ..setLineWidth(1.2);
  // Nel PDF i muri sono più sottili: serve una portata minima per unirli.
  for (final pezzo in contornoMuriDaSegmenti(segmentiMuro, portataMinima: 10)) {
    canvas
      ..moveTo(pezzo.a.dx, pezzo.a.dy)
      ..lineTo(pezzo.b.dx, pezzo.b.dy)
      ..strokePath();
  }

  for (var i = 0; i < dati.aperture.length; i++) {
    final apertura = dati.aperture[i];
    final spesso = spessoreMuro(apertura.spessore);
    _disegnaAperturaPdf(
      canvas,
      punto(apertura.x1, apertura.y1),
      punto(apertura.x2, apertura.y2),
      spesso,
      siglaApertura(dati.aperture, i),
      font,
    );
  }

  final raggio = raggioPuntoPdf(scala);
  for (final puntoLavagna in dati.punti) {
    final centro = punto(puntoLavagna.x, puntoLavagna.y);
    canvas
      ..setFillColor(PdfColors.blue800)
      ..drawEllipse(centro.x, centro.y, raggio, raggio)
      ..fillPath()
      ..setStrokeColor(PdfColors.white)
      ..setLineWidth(math.max(0.6, raggio * 0.13))
      ..drawEllipse(centro.x, centro.y, raggio, raggio)
      ..strokePath();

    final testo = '${puntoLavagna.numero}';
    // Il numero sta dentro il pallino, anche quando il punto è piccolo.
    final corpo = testo.length > 2 ? raggio * 0.78 : raggio;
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

  const corpoTesto = 10.0;
  for (final testoLibero in dati.testi) {
    final origine = punto(testoLibero.x, testoLibero.y);
    final righe = testoLibero.testo.split('\n');
    canvas.setFillColor(PdfColors.black);
    for (var i = 0; i < righe.length; i++) {
      canvas.drawString(
        font,
        corpoTesto,
        righe[i],
        origine.x,
        origine.y - corpoTesto * (0.8 + i * 1.15),
      );
    }
  }
}

/// Rettangolo dell'apertura, con la sigla al centro.
void _disegnaAperturaPdf(
  PdfGraphics canvas,
  PdfPoint inizio,
  PdfPoint fine,
  double spessore,
  String sigla,
  PdfFont font,
) {
  final dx = fine.x - inizio.x;
  final dy = fine.y - inizio.y;
  final lunghezza = math.sqrt(dx * dx + dy * dy);
  if (lunghezza == 0) return;

  final nx = -dy / lunghezza * spessore / 2;
  final ny = dx / lunghezza * spessore / 2;
  canvas
    ..setFillColor(PdfColors.white)
    ..moveTo(inizio.x + nx, inizio.y + ny)
    ..lineTo(fine.x + nx, fine.y + ny)
    ..lineTo(fine.x - nx, fine.y - ny)
    ..lineTo(inizio.x - nx, inizio.y - ny)
    ..closePath()
    ..fillPath()
    ..setStrokeColor(PdfColors.black)
    ..setLineWidth(1.1)
    ..moveTo(inizio.x + nx, inizio.y + ny)
    ..lineTo(fine.x + nx, fine.y + ny)
    ..lineTo(fine.x - nx, fine.y - ny)
    ..lineTo(inizio.x - nx, inizio.y - ny)
    ..closePath()
    ..strokePath();

  const corpo = 7.0;
  final metriche = font.stringMetrics(sigla);
  final larghezza = metriche.advanceWidth * corpo;
  final centroX = (inizio.x + fine.x) / 2;
  final centroY = (inizio.y + fine.y) / 2;
  canvas
    ..setFillColor(PdfColors.black)
    ..drawString(
      font,
      corpo,
      sigla,
      centroX - larghezza / 2,
      centroY - corpo * 0.35,
    );
}

