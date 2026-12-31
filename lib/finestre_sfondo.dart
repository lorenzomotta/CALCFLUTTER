import 'package:material_ui/material_ui.dart';

import 'importa_sfondo.dart';

enum SceltaSfondo { cambia, togli }

/// Pannello in basso con trasparenza, cambio e rimozione dello sfondo.
/// Lo schermo non si scurisce, così si vede subito l'effetto.
Future<SceltaSfondo?> mostraOpzioniSfondo({
  required BuildContext context,
  required double opacita,
  required ValueChanged<double> onOpacita,
}) {
  var valore = opacita.clamp(0.1, 1.0);
  return showModalBottomSheet<SceltaSfondo>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, aggiorna) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Visibilità dello sfondo',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0066CC),
                    ),
                  ),
                  Slider(
                    value: valore,
                    min: 0.1,
                    max: 1,
                    onChanged: (nuovo) {
                      aggiorna(() => valore = nuovo);
                      onOpacita(nuovo);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.image_search),
                    title: const Text('Cambia immagine'),
                    onTap: () => Navigator.pop(context, SceltaSfondo.cambia),
                  ),
                  ListTile(
                    leading: const Icon(Icons.hide_image_outlined),
                    title: const Text('Togli sfondo'),
                    onTap: () => Navigator.pop(context, SceltaSfondo.togli),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<bool> confermaTogliSfondo(BuildContext context) async {
  final conferma = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Togli sfondo'),
        content: const Text(
          'Vuoi togliere l\'immagine? Muri, punti e aperture restano.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sì'),
          ),
        ],
      );
    },
  );
  return conferma == true;
}

/// Se il PDF ha più pagine, si sceglie quella con la pianta.
Future<PaginaPdf?> scegliPaginaPdf({
  required BuildContext context,
  required List<PaginaPdf> pagine,
}) {
  return showDialog<PaginaPdf>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Quale pagina?'),
        content: SizedBox(
          width: double.maxFinite,
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.8,
            ),
            itemCount: pagine.length,
            itemBuilder: (context, indice) {
              final pagina = pagine[indice];
              return InkWell(
                onTap: () => Navigator.pop(context, pagina),
                child: Column(
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFC9D6E5)),
                        ),
                        child: Image.memory(
                          pagina.anteprima,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Pagina ${pagina.indice + 1}'),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
        ],
      );
    },
  );
}
