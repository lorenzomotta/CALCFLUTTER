import 'dart:convert';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/lavagna_disegno.dart';
import 'package:calcolo_flutter/main.dart';
import 'package:calcolo_flutter/modifica_muro.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const area = Size(200, 200);

TrattoLavagna muro(double x1, double y1, double x2, double y2) {
  return TrattoLavagna(
    tipo: TipoTratto.muroEsterno,
    punti: [
      PuntoLavagna(x: x1 / 200, y: y1 / 200),
      PuntoLavagna(x: x2 / 200, y: y2 / 200),
    ],
  );
}

({Offset punto, bool agganciato}) proponi(
  ModificaVertice modifica,
  Offset dito,
  List<TrattoLavagna> tratti, {
  bool mantieniDirezione = true,
}) {
  return modifica.proponi(
    dito: dito,
    mantieniDirezione: mantieniDirezione,
    aggancia: true,
    tratti: tratti,
    punti: const [],
    sogliaVertice: 28,
    sogliaLinea: 22,
  );
}

void main() {
  test('il muro si allunga dritto e si aggancia al muro vicino', () {
    final scelto = muro(20, 100, 100, 100);
    final tratti = [scelto, muro(150, 20, 150, 180)];
    final modifica = ModificaVertice.inizia(
      tratto: scelto,
      primo: false,
      aperture: const [],
      area: area,
    )!;

    final proposta = proponi(modifica, const Offset(140, 108), tratti);
    expect(proposta.agganciato, isTrue);
    expect(proposta.punto.dx, closeTo(150, 0.001));
    expect(proposta.punto.dy, closeTo(100, 0.001));
  });

  test('senza muri vicini si accorcia dove sta il dito', () {
    final scelto = muro(20, 100, 180, 100);
    final modifica = ModificaVertice.inizia(
      tratto: scelto,
      primo: false,
      aperture: const [],
      area: area,
    )!;

    final proposta = proponi(modifica, const Offset(90, 120), [scelto]);
    expect(proposta.agganciato, isFalse);
    expect(proposta.punto.dx, closeTo(90, 0.001));
    expect(proposta.punto.dy, closeTo(100, 0.001));
  });

  test('l apertura resta nel muro e annulla rimette tutto a posto', () {
    final scelto = muro(20, 100, 180, 100);
    final apertura = AperturaLavagna(
      x1: 0.3,
      y1: 0.5,
      x2: 0.5,
      y2: 0.5,
      spessore: 18,
      tipo: 'F',
      larghezza: '',
      altezza: '',
      davanzale: '',
    );
    final modifica = ModificaVertice.inizia(
      tratto: scelto,
      primo: false,
      aperture: [apertura],
      area: area,
    )!;

    // L'apertura finisce a x = 100: il muro non si accorcia oltre.
    final corto = proponi(modifica, const Offset(40, 100), [scelto]);
    expect(corto.punto.dx, closeTo(100, 0.001));

    // Il muro gira in verticale e l'apertura lo segue.
    modifica.sposta(const Offset(20, 190));
    expect(apertura.x1, closeTo(0.1, 0.001));
    expect(apertura.y1, closeTo(0.7, 0.001));

    modifica.annulla();
    expect(scelto.punti.last.x, closeTo(0.9, 0.001));
    expect(scelto.punti.last.y, closeTo(0.5, 0.001));
    expect(apertura.x1, 0.3);
    expect(apertura.y1, 0.5);
  });

  testWidgets('si sceglie un muro, si trascina il vertice e si annulla', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final angolo = tester.getRect(tela).topLeft;
    final larga = tester.getRect(tela).width;

    await tester.tap(find.byTooltip('Muro esterno'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      angolo + const Offset(40, 60),
      const Offset(160, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    Future<List> trattiSalvati() async {
      final prefs = await SharedPreferences.getInstance();
      final archivio =
          jsonDecode(prefs.getString('lavagne_rilievo')!)
              as Map<String, dynamic>;
      final scheda = (archivio['lavagne'] as List).first as Map;
      return (scheda['dati'] as Map)['tratti'] as List;
    }

    Future<double> xFinale() async {
      final punti = ((await trattiSalvati()).single as Map)['punti'] as List;
      return ((punti.last as Map)['x'] as num).toDouble() * larga;
    }

    expect(await xFinale(), closeTo(200, 1));

    await tester.tap(find.byTooltip('Modifica'));
    await tester.pumpAndSettle();
    expect(find.text('Tocca la linea o il muro da modificare.'), findsOneWidget);
    await tester.tapAt(angolo + const Offset(120, 60));
    await tester.pumpAndSettle();
    expect(find.textContaining('Trascina un cerchio'), findsOneWidget);

    await tester.timedDragFrom(
      angolo + const Offset(200, 60),
      const Offset(100, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect(await xFinale(), closeTo(300, 1));

    await tester.tap(find.byTooltip('Annulla'));
    await tester.pumpAndSettle();
    expect(await trattiSalvati(), hasLength(1));
    expect(await xFinale(), closeTo(200, 1));
  });

  testWidgets('si sceglie una linea, si trascina il vertice e si annulla', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AppCalcolatrice());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RILIEVO'));
    await tester.pumpAndSettle();

    final tela = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is PittoreLavagna,
    );
    final angolo = tester.getRect(tela).topLeft;
    final larga = tester.getRect(tela).width;

    await tester.tap(find.byTooltip('Disegna'));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      angolo + const Offset(40, 60),
      const Offset(160, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    Future<List> trattiSalvati() async {
      final prefs = await SharedPreferences.getInstance();
      final archivio =
          jsonDecode(prefs.getString('lavagne_rilievo')!)
              as Map<String, dynamic>;
      final scheda = (archivio['lavagne'] as List).first as Map;
      return (scheda['dati'] as Map)['tratti'] as List;
    }

    Future<double> xFinale() async {
      final punti = ((await trattiSalvati()).single as Map)['punti'] as List;
      return ((punti.last as Map)['x'] as num).toDouble() * larga;
    }

    expect(await xFinale(), closeTo(200, 1));

    await tester.tap(find.byTooltip('Modifica'));
    await tester.pumpAndSettle();
    await tester.tapAt(angolo + const Offset(120, 60));
    await tester.pumpAndSettle();
    expect(find.textContaining('Trascina un cerchio'), findsOneWidget);

    await tester.timedDragFrom(
      angolo + const Offset(200, 60),
      const Offset(100, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect(await xFinale(), closeTo(300, 1));

    await tester.tap(find.byTooltip('Annulla'));
    await tester.pumpAndSettle();
    expect(await trattiSalvati(), hasLength(1));
    expect(await xFinale(), closeTo(200, 1));
  });
}
