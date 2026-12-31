import 'dart:ui';

import 'package:calcolo_flutter/dati_lavagna.dart';
import 'package:calcolo_flutter/dxf_lavagna.dart';
import 'package:calcolo_flutter/pianta_metri.dart';
import 'package:flutter_test/flutter_test.dart';

DatiLavagna _rilievo({
  String distanza = '4,20',
  double? spessore,
}) {
  return DatiLavagna(
    tratti: [
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: spessore,
        punti: [
          PuntoLavagna(x: 0.10, y: 0.20),
          PuntoLavagna(x: 0.60, y: 0.20),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.linea,
        punti: [
          PuntoLavagna(x: 0.10, y: 0.40),
          PuntoLavagna(x: 0.40, y: 0.40),
        ],
      ),
    ],
    punti: [
      PuntoNumerato(numero: 1, x: 0.10, y: 0.20),
      PuntoNumerato(numero: 2, x: 0.60, y: 0.20),
    ],
    misure: [
      MisuraLavagna(punto: '1', altroPunto: '2', distanza: distanza),
    ],
    testi: [
      TestoLavagna(testo: 'Cucina', x: 0.20, y: 0.30),
    ],
    aperture: [
      AperturaLavagna(
        x1: 0.25,
        y1: 0.20,
        x2: 0.40,
        y2: 0.20,
        spessore: 18,
        tipo: 'F',
        larghezza: '1,20',
        altezza: '1,50',
        davanzale: '0,90',
      ),
    ],
  );
}

void main() {
  const area = Size(400, 400);

  test('senza misure il DXF non si può fare', () {
    final esito = ricostruisciPianta(
      dati: DatiLavagna(
        tratti: [
          TrattoLavagna(
            punti: [
              PuntoLavagna(x: 0.1, y: 0.1),
              PuntoLavagna(x: 0.4, y: 0.1),
            ],
          ),
        ],
      ),
      area: area,
    );
    expect(esito.pianta, isNull);
    expect(esito.errore, contains('misura'));
  });

  test('la misura vera decide la lunghezza del muro', () {
    final esito = ricostruisciPianta(
      dati: _rilievo(distanza: '4,20', spessore: 0.30),
      area: area,
    );
    final pianta = esito.pianta!;
    expect(esito.errore, isNull);
    expect((pianta.punti[2]! - pianta.punti[1]!).distance, closeTo(4.20, 0.02));
    expect(
      (pianta.muri.single.punti.last - pianta.muri.single.punti.first).distance,
      closeTo(4.20, 0.02),
    );
    expect(pianta.muri.single.spessore, closeTo(0.30, 0.0001));
    expect(
      (pianta.aperture.single.fine - pianta.aperture.single.inizio).distance,
      closeTo(1.20, 0.02),
    );
  });

  test('se manca lo spessore si usa quello proposto', () {
    final esito = ricostruisciPianta(dati: _rilievo(), area: area);
    expect(esito.pianta!.muri.single.spessore, closeTo(0.30, 0.0001));
  });

  test('il file DXF contiene muri, punti e misure in metri', () {
    final pianta = ricostruisciPianta(
      dati: _rilievo(spessore: 0.30),
      area: area,
    ).pianta!;
    final dxf = creaDxfLavagna(pianta);

    expect(dxf, contains('SECTION'));
    expect(dxf, contains('MURI'));
    expect(dxf, contains('LINEE'));
    expect(dxf, contains('APERTURE'));
    expect(dxf, contains('PUNTI'));
    expect(dxf, contains('TESTI'));
    expect(dxf, contains('MISURE'));
    expect(dxf, contains('Cucina'));
    expect(dxf, contains('4,20'));
    expect(dxf, contains('F1'));
    expect(dxf.trim().endsWith('EOF'), isTrue);
    expect(nomeFileDxf('Cucina'), 'Cucina.dxf');
    expect(nomeFileDxf('A/B'), 'A B.dxf');
  });

  test('la misura va da vertice interno a vertice interno', () {
    final pianta = ricostruisciPianta(
      dati: _stanza(),
      area: area,
      tuttiOrtogonali: true,
    ).pianta!;

    expect((pianta.punti[2]! - pianta.punti[1]!).distance, closeTo(4.00, 0.03));
    expect((pianta.punti[3]! - pianta.punti[2]!).distance, closeTo(3.00, 0.03));
    expect((pianta.punti[4]! - pianta.punti[3]!).distance, closeTo(4.00, 0.03));
    expect((pianta.punti[1]! - pianta.punti[4]!).distance, closeTo(3.00, 0.03));

    final alto = pianta.muri.first;
    expect(
      (alto.punti.last - alto.punti.first).distance,
      closeTo(4.30, 0.05),
    );
  });

  test('senza diagonali si possono mettere i muri in ortogonale', () {
    expect(ciSonoDiagonali(dati: _stanza(), area: area), isFalse);

    final storta = _stanza(storta: true);
    final dritta = ricostruisciPianta(
      dati: storta,
      area: area,
      tuttiOrtogonali: true,
    ).pianta!;
    final muro = dritta.muri.first;
    final delta = muro.punti.last - muro.punti.first;
    expect(delta.dy.abs() < 0.02 || delta.dx.abs() < 0.02, isTrue);
  });

  test('punti un po fuori dal muro non contano come diagonale', () {
    final dati = DatiLavagna(
      foglioLargo: 400,
      foglioAlto: 400,
      tratti: [
        TrattoLavagna(
          tipo: TipoTratto.muroEsterno,
          punti: [
            PuntoLavagna(x: 0.20, y: 0.20),
            PuntoLavagna(x: 0.70, y: 0.20),
          ],
        ),
      ],
      punti: [
        PuntoNumerato(numero: 1, x: 0.20, y: 0.27),
        PuntoNumerato(numero: 2, x: 0.70, y: 0.27),
      ],
      misure: [
        MisuraLavagna(punto: '1', altroPunto: '2', distanza: '4,20'),
      ],
    );
    expect(ciSonoDiagonali(dati: dati, area: area), isFalse);
  });

  test('una diagonale si riconosce, e i muri senza diagonale restano dritti', () {
    final dati = _stanzaConDiagonale();
    expect(ciSonoDiagonali(dati: dati, area: area), isTrue);

    final pianta = ricostruisciPianta(dati: dati, area: area).pianta!;
    // Il muro aggiunto non ha punti con diagonale: deve restare orizzontale.
    final extra = pianta.muri.last;
    final delta = extra.punti.last - extra.punti.first;
    expect(delta.dy.abs(), lessThan(0.03));
  });

  test('con muri interni e punti vicini il DXF resta in ortogonale', () {
    final pianta = ricostruisciPianta(
      dati: _rilievoConMuriInterni(),
      area: area,
      tuttiOrtogonali: true,
    ).pianta!;

    for (final muro in pianta.muri) {
      for (var i = 0; i < muro.punti.length - 1; i++) {
        final d = muro.punti[i + 1] - muro.punti[i];
        expect(d.dx.abs() < 0.03 || d.dy.abs() < 0.03, isTrue);
      }
    }
    expect((pianta.punti[8]! - pianta.punti[1]!).distance, greaterThan(0.05));
    expect((pianta.punti[11]! - pianta.punti[1]!).distance, closeTo(0.58, 0.03));
    expect((pianta.punti[13]! - pianta.punti[11]!).distance, closeTo(2.14, 0.03));
    expect(pianta.punti[1]!.dy, closeTo(pianta.punti[4]!.dy, 0.03));
    expect(pianta.punti[11]!.dx, closeTo(pianta.punti[13]!.dx, 0.03));
  });

  test('il rilievo con muri interni e punti vicini resta dritto nel DXF', () {
    final pianta = ricostruisciPianta(
      dati: _rilievoUtenteMuriInterni(),
      area: const Size(900, 700),
      tuttiOrtogonali: true,
    ).pianta!;

    for (final muro in pianta.muri) {
      for (var i = 0; i < muro.punti.length - 1; i++) {
        final d = muro.punti[i + 1] - muro.punti[i];
        expect(d.dx.abs() < 0.02 || d.dy.abs() < 0.02, isTrue);
      }
    }

    // I pezzi del muro alto restano sulla stessa riga e si toccano.
    expect(pianta.muri[0].punti.last.dy, closeTo(pianta.muri[1].punti.first.dy, 0.02));
    expect(pianta.muri[0].punti.last.dx, closeTo(pianta.muri[1].punti.first.dx, 0.02));
    expect(pianta.muri[1].punti.last.dx, closeTo(pianta.muri[2].punti.first.dx, 0.02));
    expect(pianta.muri[4].punti.first.dy, closeTo(pianta.muri[1].punti.first.dy, 0.02));
    expect(pianta.muri[5].punti.first.dy, closeTo(pianta.muri[0].punti.last.dy, 0.02));

    expect(pianta.punti[10]!.dx, greaterThan(pianta.punti[9]!.dx + 0.05));
    expect(pianta.punti[10]!.dx, lessThan(pianta.punti[4]!.dx));
    expect(pianta.punti[12]!.dx, greaterThan(pianta.punti[8]!.dx + 0.05));
    expect(pianta.punti[11]!.dx, closeTo(pianta.punti[9]!.dx, 0.03));
    expect(pianta.punti[11]!.dy, closeTo(pianta.muri[4].punti.last.dy, 0.03));
    expect(pianta.punti[14]!.dx, closeTo(pianta.punti[12]!.dx, 0.03));
    expect((pianta.punti[2]! - pianta.punti[1]!).distance, closeTo(2.00, 0.02));
    expect((pianta.punti[8]! - pianta.punti[1]!).distance, closeTo(1.50, 0.02));
    expect((pianta.punti[9]! - pianta.punti[3]!).distance, closeTo(2.42, 0.02));
    expect((pianta.punti[11]! - pianta.punti[9]!).distance, closeTo(2.11, 0.02));
    expect((pianta.punti[14]! - pianta.punti[12]!).distance, closeTo(3.00, 0.02));
    expect((pianta.punti[13]! - pianta.punti[14]!).distance, closeTo(2.57, 0.02));
    expect((pianta.punti[10]! - pianta.punti[9]!).distance, closeTo(0.10, 0.02));
    expect((pianta.punti[12]! - pianta.punti[8]!).distance, closeTo(0.10, 0.02));

    // F1 sta dentro il muro alto, e i punti 2 e 3 sono sui suoi vertici interni.
    final yMuro = pianta.muri[1].punti.first.dy;
    final f1 = pianta.aperture.first;
    expect(f1.inizio.dy, closeTo(yMuro, 0.02));
    expect(f1.fine.dy, closeTo(yMuro, 0.02));
    expect(pianta.punti[2]!.dy, closeTo(yMuro - 0.20, 0.03));
    expect(pianta.punti[3]!.dy, closeTo(yMuro - 0.20, 0.03));
    expect(f1.inizio.dx, closeTo(pianta.punti[2]!.dx, 0.03));
    expect(f1.fine.dx, closeTo(pianta.punti[3]!.dx, 0.03));

    final p1 = pianta.aperture[1];
    expect(p1.inizio.dx, closeTo(pianta.muri[3].punti.first.dx, 0.02));
    expect(pianta.punti[5]!.dx, closeTo(p1.inizio.dx - 0.20, 0.03));
    expect(pianta.punti[6]!.dx, closeTo(p1.inizio.dx - 0.20, 0.03));
  });
}

DatiLavagna _stanza({bool storta = false}) {
  final altoDestra = storta ? 0.62 : 0.60;
  final bassoDestraY = storta ? 0.58 : 0.60;
  return DatiLavagna(
    foglioLargo: 400,
    foglioAlto: 400,
    tratti: [
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: 0.20, y: 0.20),
          PuntoLavagna(x: altoDestra, y: 0.20),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: altoDestra, y: 0.20),
          PuntoLavagna(x: 0.60, y: bassoDestraY),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: 0.60, y: bassoDestraY),
          PuntoLavagna(x: 0.20, y: 0.60),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: 0.20, y: 0.60),
          PuntoLavagna(x: 0.20, y: 0.20),
        ],
      ),
    ],
    punti: [
      PuntoNumerato(numero: 1, x: 0.20, y: 0.20),
      PuntoNumerato(numero: 2, x: altoDestra, y: 0.20),
      PuntoNumerato(numero: 3, x: 0.60, y: bassoDestraY),
      PuntoNumerato(numero: 4, x: 0.20, y: 0.60),
    ],
    misure: [
      MisuraLavagna(punto: '1', altroPunto: '2', distanza: '4,00'),
      MisuraLavagna(punto: '2', altroPunto: '3', distanza: '3,00'),
      MisuraLavagna(punto: '3', altroPunto: '4', distanza: '4,00'),
      MisuraLavagna(punto: '4', altroPunto: '1', distanza: '3,00'),
    ],
  );
}

DatiLavagna _stanzaConDiagonale() {
  final dati = _stanza();
  dati.tratti[2] = TrattoLavagna(
    tipo: TipoTratto.muroEsterno,
    spessoreMetri: 0.30,
    punti: [
      PuntoLavagna(x: 0.60, y: 0.60),
      PuntoLavagna(x: 0.22, y: 0.63),
    ],
  );
  dati.punti[2] = PuntoNumerato(numero: 3, x: 0.60, y: 0.60);
  dati.punti[3] = PuntoNumerato(numero: 4, x: 0.22, y: 0.63);
  dati.misure.add(
    MisuraLavagna(punto: '1', altroPunto: '3', distanza: '5,00'),
  );
  dati.tratti.add(
    TrattoLavagna(
      tipo: TipoTratto.muroEsterno,
      spessoreMetri: 0.30,
      punti: [
        PuntoLavagna(x: 0.20, y: 0.80),
        PuntoLavagna(x: 0.50, y: 0.84),
      ],
    ),
  );
  dati.punti.addAll([
    PuntoNumerato(numero: 5, x: 0.20, y: 0.80),
    PuntoNumerato(numero: 6, x: 0.50, y: 0.84),
  ]);
  dati.misure.add(
    MisuraLavagna(punto: '5', altroPunto: '6', distanza: '2,00'),
  );
  return dati;
}

/// Stesso tipo di rilievo della prova: L esterno, muri interni e punti vicini.
DatiLavagna _rilievoConMuriInterni() {
  return DatiLavagna(
    foglioLargo: 400,
    foglioAlto: 400,
    tratti: [
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: 0.10, y: 0.20),
          PuntoLavagna(x: 0.85, y: 0.20),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.30,
        punti: [
          PuntoLavagna(x: 0.85, y: 0.20),
          PuntoLavagna(x: 0.85, y: 0.80),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.18, y: 0.20),
          PuntoLavagna(x: 0.18, y: 0.55),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.18, y: 0.55),
          PuntoLavagna(x: 0.48, y: 0.55),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.68, y: 0.20),
          PuntoLavagna(x: 0.68, y: 0.42),
        ],
      ),
    ],
    punti: [
      PuntoNumerato(numero: 1, x: 0.10, y: 0.20),
      PuntoNumerato(numero: 8, x: 0.12, y: 0.20),
      PuntoNumerato(numero: 9, x: 0.14, y: 0.20),
      PuntoNumerato(numero: 11, x: 0.18, y: 0.20),
      PuntoNumerato(numero: 2, x: 0.32, y: 0.20),
      PuntoNumerato(numero: 3, x: 0.42, y: 0.20),
      PuntoNumerato(numero: 10, x: 0.68, y: 0.20),
      PuntoNumerato(numero: 4, x: 0.85, y: 0.20),
      PuntoNumerato(numero: 5, x: 0.85, y: 0.38),
      PuntoNumerato(numero: 6, x: 0.85, y: 0.50),
      PuntoNumerato(numero: 7, x: 0.85, y: 0.80),
      PuntoNumerato(numero: 13, x: 0.18, y: 0.55),
      PuntoNumerato(numero: 14, x: 0.48, y: 0.55),
      PuntoNumerato(numero: 12, x: 0.68, y: 0.42),
    ],
    misure: [
      MisuraLavagna(punto: '1', altroPunto: '11', distanza: '0,58'),
      MisuraLavagna(punto: '11', altroPunto: '2', distanza: '2,00'),
      MisuraLavagna(punto: '2', altroPunto: '3', distanza: '1,80'),
      MisuraLavagna(punto: '3', altroPunto: '10', distanza: '2,67'),
      MisuraLavagna(punto: '10', altroPunto: '4', distanza: '1,00'),
      MisuraLavagna(punto: '4', altroPunto: '5', distanza: '1,32'),
      MisuraLavagna(punto: '5', altroPunto: '6', distanza: '0,90'),
      MisuraLavagna(punto: '6', altroPunto: '7', distanza: '1,52'),
      MisuraLavagna(punto: '11', altroPunto: '13', distanza: '2,14'),
      MisuraLavagna(punto: '13', altroPunto: '14', distanza: '3,23'),
      MisuraLavagna(punto: '10', altroPunto: '12', distanza: '1,23'),
    ],
  );
}

/// Rilievo vero: L esterno, due muri interni, punti vicini e un gruppo staccato.
DatiLavagna _rilievoUtenteMuriInterni() {
  return DatiLavagna(
    tratti: [
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.40,
        punti: [
          PuntoLavagna(x: 0.13952020202020202, y: 0.3026086956521739),
          PuntoLavagna(x: 0.20012626262626262, y: 0.3026086956521739),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.40,
        punti: [
          PuntoLavagna(x: 0.20012626262626262, y: 0.3026086956521739),
          PuntoLavagna(x: 0.4861111111111111, y: 0.3026086956521739),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.40,
        punti: [
          PuntoLavagna(x: 0.4861111111111111, y: 0.3026086956521739),
          PuntoLavagna(x: 0.6761363636363636, y: 0.3026086956521739),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroEsterno,
        spessoreMetri: 0.40,
        punti: [
          PuntoLavagna(x: 0.6761363636363636, y: 0.3026086956521739),
          PuntoLavagna(x: 0.6761363636363636, y: 0.7582608695652174),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.4861111111111111, y: 0.3026086956521739),
          PuntoLavagna(x: 0.4861111111111111, y: 0.568695652173913),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.20012626262626262, y: 0.3026086956521739),
          PuntoLavagna(x: 0.20012626262626262, y: 0.7373913043478261),
        ],
      ),
      TrattoLavagna(
        tipo: TipoTratto.muroInterno,
        spessoreMetri: 0.10,
        punti: [
          PuntoLavagna(x: 0.20012626262626262, y: 0.7373913043478261),
          PuntoLavagna(x: 0.3301767676767677, y: 0.7373913043478261),
        ],
      ),
    ],
    punti: [
      PuntoNumerato(numero: 1, x: 0.13952020202020202, y: 0.3182608695652174),
      PuntoNumerato(numero: 2, x: 0.27146464646464646, y: 0.3182608695652174),
      PuntoNumerato(numero: 3, x: 0.32575757575757575, y: 0.3182608695652174),
      PuntoNumerato(numero: 4, x: 0.6704545454545454, y: 0.3182608695652174),
      PuntoNumerato(numero: 5, x: 0.6704545454545454, y: 0.4817391304347826),
      PuntoNumerato(numero: 6, x: 0.6704545454545454, y: 0.5791304347826087),
      PuntoNumerato(numero: 7, x: 0.6704545454545454, y: 0.7582608695652174),
      PuntoNumerato(numero: 8, x: 0.19696969696969696, y: 0.3182434782608696),
      PuntoNumerato(numero: 9, x: 0.48295454545454547, y: 0.3182434782608696),
      PuntoNumerato(numero: 10, x: 0.48926767676767674, y: 0.3182434782608696),
      PuntoNumerato(numero: 11, x: 0.48295454545454547, y: 0.568695652173913),
      PuntoNumerato(numero: 12, x: 0.20327651515151515, y: 0.3182608695652174),
      PuntoNumerato(numero: 13, x: 0.3301767676767677, y: 0.7286956521739131),
      PuntoNumerato(numero: 14, x: 0.2032828282828283, y: 0.7286956521739131),
    ],
    misure: [
      MisuraLavagna(punto: '1', altroPunto: '2', distanza: '2.00'),
      MisuraLavagna(punto: '3', altroPunto: '4', distanza: '4'),
      MisuraLavagna(punto: '4', altroPunto: '5', distanza: '1.32'),
      MisuraLavagna(punto: '6', altroPunto: '7', distanza: '1.52'),
      MisuraLavagna(punto: '5', altroPunto: '6', distanza: '0.90'),
      MisuraLavagna(punto: '2', altroPunto: '3', distanza: '1.80'),
      MisuraLavagna(punto: '1', altroPunto: '8', distanza: '1.50'),
      MisuraLavagna(punto: '12', altroPunto: '14', distanza: '3.00'),
      MisuraLavagna(punto: '14', altroPunto: '13', distanza: '2.57'),
      MisuraLavagna(punto: '3', altroPunto: '9', distanza: '2.42'),
      MisuraLavagna(punto: '9', altroPunto: '11', distanza: '2.11'),
    ],
    aperture: [
      AperturaLavagna(
        x1: 0.27146464646464646,
        y1: 0.3026086956521739,
        x2: 0.32575757575757575,
        y2: 0.3026086956521739,
        spessore: 18,
        tipo: 'F',
        larghezza: '1.80',
        altezza: '1.50',
        davanzale: '1.00',
      ),
      AperturaLavagna(
        x1: 0.6761363636363636,
        y1: 0.4817391304347826,
        x2: 0.6761363636363636,
        y2: 0.5791304347826087,
        spessore: 18,
        tipo: 'P',
        larghezza: '0.90',
        altezza: '2.10',
        davanzale: '0.00',
      ),
    ],
  );
}
