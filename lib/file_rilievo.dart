import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

import 'dati_lavagna.dart';

/// Segno dentro il file, per capire che è un rilievo di questa app.
const String tipoFileRilievo = 'rilievo-calcoloflutter';

/// Errore con un messaggio già pronto per l'utente.
class ErroreRilievo implements Exception {
  const ErroreRilievo(this.messaggio);

  final String messaggio;
}

/// Un rilievo letto dal file, con l'eventuale immagine di sfondo.
class RilievoImportato {
  const RilievoImportato({
    required this.nome,
    required this.dati,
    this.sfondoBytes,
  });

  final String nome;
  final DatiLavagna dati;
  final Uint8List? sfondoBytes;
}

/// Nome del file, senza caratteri che il telefono non accetta.
String nomeFileRilievo(String nome) {
  final pulito = nome.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  return '${pulito.isEmpty ? 'Lavagna' : pulito}.rilievo';
}

/// Prepara il testo del file: disegno, misure e, se c'è, la pianta.
String creaFileRilievo({
  required String nome,
  required DatiLavagna dati,
  Uint8List? sfondoBytes,
}) {
  return jsonEncode({
    'tipo': tipoFileRilievo,
    'versione': 1,
    'nome': nome,
    'dati': dati.toJson(),
    if (sfondoBytes != null) 'sfondoFile': base64Encode(sfondoBytes),
  });
}

/// Legge i byte del file. Se non è un rilievo, avvisa.
RilievoImportato leggiFileRilievoBytes(Uint8List bytes) {
  try {
    return leggiFileRilievo(utf8.decode(bytes));
  } on ErroreRilievo {
    rethrow;
  } catch (_) {
    throw const ErroreRilievo('Non riesco a leggere questo file.');
  }
}

/// Legge un file salvato prima. Se non è un rilievo, avvisa.
RilievoImportato leggiFileRilievo(String testo) {
  try {
    final letto = jsonDecode(testo);
    if (letto is! Map) {
      throw const ErroreRilievo('Questo file non è un rilievo.');
    }
    final json = Map<String, dynamic>.from(letto);
    if (json['tipo'] != tipoFileRilievo) {
      throw const ErroreRilievo('Questo file non è un rilievo.');
    }
    final datiLetti = json['dati'];
    if (datiLetti is! Map) {
      throw const ErroreRilievo('Questo file non è un rilievo.');
    }

    Uint8List? sfondoBytes;
    final sfondoFile = json['sfondoFile'];
    if (sfondoFile is String && sfondoFile.isNotEmpty) {
      sfondoBytes = Uint8List.fromList(base64Decode(sfondoFile));
    }

    final nome = (json['nome'] as String?)?.trim() ?? '';
    return RilievoImportato(
      nome: nome.isEmpty ? 'Lavagna' : nome,
      dati: DatiLavagna.fromJson(Map<String, dynamic>.from(datiLetti)),
      sfondoBytes: sfondoBytes,
    );
  } on ErroreRilievo {
    rethrow;
  } catch (_) {
    throw const ErroreRilievo('Non riesco a leggere questo file.');
  }
}

const _tipiRilievo = XTypeGroup(
  label: 'Rilievo',
  extensions: ['rilievo', 'json'],
  mimeTypes: [
    'application/json',
    'application/octet-stream',
    'text/plain',
  ],
);

/// Apre la scelta del file. Restituisce null se si annulla.
/// Nei test si può sostituire.
Future<Uint8List?> Function() scegliFileRilievo = _apriSceltaRilievo;

Future<Uint8List?> _apriSceltaRilievo() async {
  final file = await openFile(acceptedTypeGroups: const [_tipiRilievo]);
  return file?.readAsBytes();
}

/// Nei test si può sostituire, così non si apre la finestra di condivisione.
Future<void> Function(String nomeFile, String contenuto) condividiRilievo =
    _condividiRilievoVero;

Future<void> _condividiRilievoVero(String nomeFile, String contenuto) async {
  final bytes = Uint8List.fromList(utf8.encode(contenuto));
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/json',
          name: nomeFile,
        ),
      ],
      fileNameOverrides: [nomeFile],
      downloadFallbackEnabled: true,
    ),
  );
}
