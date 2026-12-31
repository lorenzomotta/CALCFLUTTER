import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Versione per telefono, tablet e PC: un file per ogni immagine.
Future<File> _file(String id) async {
  final base = await getApplicationSupportDirectory();
  return File('${base.path}/sfondi/$id.img');
}

Future<void> salvaSfondo(String id, Uint8List bytes) async {
  final file = await _file(id);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

Future<Uint8List?> leggiSfondo(String id) async {
  final file = await _file(id);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<void> eliminaSfondo(String id) async {
  final file = await _file(id);
  if (await file.exists()) await file.delete();
}
