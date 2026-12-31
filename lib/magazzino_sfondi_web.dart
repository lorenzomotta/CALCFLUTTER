import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

/// Versione per la webapp: le immagini stanno nell'archivio del browser.
const _tabella = 'sfondi';

Future<Database>? _archivio;

Future<Database> _apri() {
  return _archivio ??= idbFactoryBrowser.open(
    'lavagna_sfondi',
    version: 1,
    onUpgradeNeeded: (evento) {
      evento.database.createObjectStore(_tabella);
    },
  );
}

Future<void> salvaSfondo(String id, Uint8List bytes) async {
  final archivio = await _apri();
  final operazione = archivio.transaction(_tabella, idbModeReadWrite);
  await operazione.objectStore(_tabella).put(bytes, id);
  await operazione.completed;
}

Future<Uint8List?> leggiSfondo(String id) async {
  final archivio = await _apri();
  final operazione = archivio.transaction(_tabella, idbModeReadOnly);
  final dati = await operazione.objectStore(_tabella).getObject(id);
  await operazione.completed;
  if (dati is Uint8List) return dati;
  if (dati is List) return Uint8List.fromList(dati.cast<int>());
  return null;
}

Future<void> eliminaSfondo(String id) async {
  final archivio = await _apri();
  final operazione = archivio.transaction(_tabella, idbModeReadWrite);
  await operazione.objectStore(_tabella).delete(id);
  await operazione.completed;
}
