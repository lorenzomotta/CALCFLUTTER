import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

// Sul telefono e sul PC l'immagine diventa un file.
// Nella webapp i file non ci sono: si usa l'archivio del browser.
import 'magazzino_sfondi_io.dart'
    if (dart.library.js_interop) 'magazzino_sfondi_web.dart'
    as disco;

/// Conserva le immagini di sfondo, separate dai dati della lavagna.
/// Sono troppo pesanti per stare insieme a muri e punti.
class MagazzinoSfondi {
  /// Nei test le immagini restano in memoria.
  @visibleForTesting
  static Map<String, Uint8List>? memoria;

  static Future<void> salva(String id, Uint8List bytes) async {
    final prova = memoria;
    if (prova != null) {
      prova[id] = bytes;
      return;
    }
    await disco.salvaSfondo(id, bytes);
  }

  /// Restituisce null se l'immagine non c'è più.
  static Future<Uint8List?> leggi(String id) async {
    final prova = memoria;
    if (prova != null) return prova[id];
    return disco.leggiSfondo(id);
  }

  static Future<void> elimina(String id) async {
    final prova = memoria;
    if (prova != null) {
      prova.remove(id);
      return;
    }
    try {
      await disco.eliminaSfondo(id);
    } catch (_) {
      // Se resta un file inutile, l'app funziona lo stesso.
    }
  }
}
