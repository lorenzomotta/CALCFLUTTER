import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'pianta_metri.dart';
import 'raccordi_muri.dart';

/// Nome del file DXF, senza caratteri che il telefono non accetta.
String nomeFileDxf(String nome) {
  final pulito = nome.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  return '${pulito.isEmpty ? 'Lavagna' : pulito}.dxf';
}

/// Crea il testo del file DXF, in metri.
String creaDxfLavagna(PiantaMetri pianta) {
  final dxf = _ScrittoreDxf();

  // I muri si uniscono come sullo schermo. Si lavora in centimetri,
  // così i pezzi corti non spariscono.
  final segmenti = <({Offset inizio, Offset fine, double spessore})>[];
  for (final muro in pianta.muri) {
    for (var i = 0; i < muro.punti.length - 1; i++) {
      segmenti.add((
        inizio: muro.punti[i] * 100,
        fine: muro.punti[i + 1] * 100,
        spessore: muro.spessore * 100,
      ));
    }
  }
  for (final pezzo in contornoMuriDaSegmenti(segmenti, portataMinima: 8)) {
    dxf.linea('MURI', pezzo.a / 100, pezzo.b / 100);
  }

  for (final linea in pianta.linee) {
    for (var i = 0; i < linea.punti.length - 1; i++) {
      dxf.linea('LINEE', linea.punti[i], linea.punti[i + 1]);
    }
  }

  for (final apertura in pianta.aperture) {
    _disegnaApertura(dxf, apertura);
  }

  for (final voce in pianta.punti.entries) {
    dxf.cerchio('PUNTI', voce.value, 0.08);
    dxf.testo('PUNTI', voce.value + const Offset(0.10, 0.10), '${voce.key}', 0.12);
  }

  for (final testo in pianta.testi) {
    dxf.testo('TESTI', testo.punto, testo.testo, 0.16);
  }

  for (final misura in pianta.misure) {
    final centro = Offset(
      (misura.inizio.dx + misura.fine.dx) / 2,
      (misura.inizio.dy + misura.fine.dy) / 2,
    );
    dxf.testo('MISURE', centro + const Offset(0, 0.08), misura.testo, 0.12);
  }

  return dxf.chiudi();
}

void _disegnaApertura(_ScrittoreDxf dxf, AperturaMetri apertura) {
  final delta = apertura.fine - apertura.inizio;
  final lunghezza = delta.distance;
  if (lunghezza < 0.001) return;
  final verso = delta / lunghezza;
  final lato = Offset(-verso.dy, verso.dx) * (apertura.spessore / 2);
  final a = apertura.inizio + lato;
  final b = apertura.fine + lato;
  final c = apertura.fine - lato;
  final d = apertura.inizio - lato;
  dxf.linea('APERTURE', a, b);
  dxf.linea('APERTURE', b, c);
  dxf.linea('APERTURE', c, d);
  dxf.linea('APERTURE', d, a);
  final centro = Offset(
    (apertura.inizio.dx + apertura.fine.dx) / 2,
    (apertura.inizio.dy + apertura.fine.dy) / 2,
  );
  dxf.testo('APERTURE', centro, apertura.sigla, 0.10);
}

/// Nei test si può sostituire, così non si apre la finestra di condivisione.
Future<void> Function(String nomeFile, String contenuto) condividiDxf =
    _condividiDxfVero;

Future<void> _condividiDxfVero(String nomeFile, String contenuto) async {
  final bytes = Uint8List.fromList(utf8.encode(contenuto));
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/dxf',
          name: nomeFile,
        ),
      ],
      fileNameOverrides: [nomeFile],
      downloadFallbackEnabled: true,
    ),
  );
}

/// Scrive un DXF di testo, semplice da aprire nei programmi CAD.
class _ScrittoreDxf {
  final StringBuffer _testo = StringBuffer();

  _ScrittoreDxf() {
    _coppia(0, 'SECTION');
    _coppia(2, 'HEADER');
    _coppia(9, r'$ACADVER');
    _coppia(1, 'AC1009');
    _coppia(9, r'$INSUNITS');
    _coppia(70, '6');
    _coppia(0, 'ENDSEC');
    _coppia(0, 'SECTION');
    _coppia(2, 'TABLES');
    _coppia(0, 'TABLE');
    _coppia(2, 'LAYER');
    _coppia(70, '6');
    _layer('MURI', 7);
    _layer('LINEE', 8);
    _layer('APERTURE', 1);
    _layer('PUNTI', 5);
    _layer('TESTI', 7);
    _layer('MISURE', 3);
    _coppia(0, 'ENDTAB');
    _coppia(0, 'ENDSEC');
    _coppia(0, 'SECTION');
    _coppia(2, 'ENTITIES');
  }

  void linea(String layer, Offset a, Offset b) {
    _coppia(0, 'LINE');
    _coppia(8, layer);
    _punto(10, 20, 30, a);
    _punto(11, 21, 31, b);
  }

  void cerchio(String layer, Offset centro, double raggio) {
    _coppia(0, 'CIRCLE');
    _coppia(8, layer);
    _punto(10, 20, 30, centro);
    _coppia(40, _numero(raggio));
  }

  void testo(String layer, Offset punto, String testo, double altezza) {
    final pulito = testo.replaceAll('\n', ' ').trim();
    if (pulito.isEmpty) return;
    _coppia(0, 'TEXT');
    _coppia(8, layer);
    _punto(10, 20, 30, punto);
    _coppia(40, _numero(altezza));
    _coppia(1, pulito);
  }

  String chiudi() {
    _coppia(0, 'ENDSEC');
    _coppia(0, 'EOF');
    return _testo.toString();
  }

  void _layer(String nome, int colore) {
    _coppia(0, 'LAYER');
    _coppia(2, nome);
    _coppia(70, '0');
    _coppia(62, '$colore');
    _coppia(6, 'CONTINUOUS');
  }

  void _punto(int x, int y, int z, Offset punto) {
    _coppia(x, _numero(punto.dx));
    _coppia(y, _numero(punto.dy));
    _coppia(z, '0.0');
  }

  void _coppia(int codice, String valore) {
    _testo.writeln(codice);
    _testo.writeln(valore);
  }

  String _numero(double valore) {
    if (valore.isNaN || valore.isInfinite) return '0.0';
    return valore.toStringAsFixed(4);
  }
}
