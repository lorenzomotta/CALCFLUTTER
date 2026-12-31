import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:printing/printing.dart';

/// Lato più lungo dell'immagine in memoria. Basta per leggere una pianta
/// ingrandita, senza riempire la memoria del telefono.
const int latoMassimoSfondo = 3000;

/// Precisione delle anteprime delle pagine PDF.
const double _dpiAnteprima = 24;

/// Errore con un messaggio già pronto per l'utente.
class ErroreSfondo implements Exception {
  const ErroreSfondo(this.messaggio);

  final String messaggio;
}

const _tipiAccettati = XTypeGroup(
  label: 'Immagini e PDF',
  extensions: ['jpg', 'jpeg', 'png', 'pdf'],
  mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
  uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'com.adobe.pdf'],
);

/// Apre la scelta del file. Restituisce null se si annulla.
/// È una variabile, così nei test si può sostituire.
Future<Uint8List?> Function() scegliFileSfondo = _apriSceltaFile;

Future<Uint8List?> _apriSceltaFile() async {
  final file = await openFile(acceptedTypeGroups: const [_tipiAccettati]);
  return file?.readAsBytes();
}

/// Il tipo si riconosce dai primi byte: il nome del file può ingannare.
bool ePdf(Uint8List bytes) {
  final inizio = String.fromCharCodes(bytes.take(1024));
  return inizio.contains('%PDF-');
}

bool eImmagine(Uint8List bytes) {
  bool iniziaCon(List<int> firma) {
    if (bytes.length < firma.length) return false;
    for (var i = 0; i < firma.length; i++) {
      if (bytes[i] != firma[i]) return false;
    }
    return true;
  }

  return iniziaCon(const [0xFF, 0xD8, 0xFF]) ||
      iniziaCon(const [0x89, 0x50, 0x4E, 0x47]);
}

/// Una pagina del PDF, con una piccola anteprima.
class PaginaPdf {
  const PaginaPdf({
    required this.indice,
    required this.latoPollici,
    required this.anteprima,
  });

  final int indice;
  final double latoPollici;
  final Uint8List anteprima;
}

/// Prepara le anteprime delle prime 30 pagine.
Future<List<PaginaPdf>> pagineDelPdf(Uint8List documento) async {
  final pagine = <PaginaPdf>[];
  await for (final foglio in Printing.raster(documento, dpi: _dpiAnteprima)) {
    pagine.add(
      PaginaPdf(
        indice: pagine.length,
        latoPollici: math.max(foglio.width, foglio.height) / _dpiAnteprima,
        anteprima: await foglio.toPng(),
      ),
    );
    if (pagine.length >= 30) break;
  }
  return pagine;
}

/// Trasforma una pagina del PDF in un'immagine PNG nitida.
/// Un foglio grande usa meno punti per pollice, così la memoria basta.
Future<Uint8List> immagineDaPagina(Uint8List documento, PaginaPdf pagina) async {
  final dpi = math.min(300.0, latoMassimoSfondo / pagina.latoPollici);
  final foglio = await Printing.raster(
    documento,
    pages: [pagina.indice],
    dpi: dpi,
  ).first;
  return foglio.toPng();
}

/// Legge JPG o PNG e lo rimpicciolisce solo se è molto grande.
Future<ui.Image> decodificaSfondo(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (larga, alta) {
      if (math.max(larga, alta) <= latoMassimoSfondo) {
        return const ui.TargetImageSize();
      }
      return larga >= alta
          ? const ui.TargetImageSize(width: latoMassimoSfondo)
          : const ui.TargetImageSize(height: latoMassimoSfondo);
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// Mette l'immagine al centro del foglio, intera e senza deformarla.
ui.Rect posizioneSfondo({required ui.Size immagine, required ui.Size foglio}) {
  const bordo = 8.0;
  final fattore = math.min(
    (foglio.width - bordo * 2) / immagine.width,
    (foglio.height - bordo * 2) / immagine.height,
  );
  return ui.Rect.fromCenter(
    center: foglio.center(ui.Offset.zero),
    width: immagine.width * fattore,
    height: immagine.height * fattore,
  );
}
