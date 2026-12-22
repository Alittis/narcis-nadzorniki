import 'package:flutter/material.dart';
import 'package:narcis_nadzorniki/state/app_state.dart';

/// TB-66: tells the user, once, that data saved on the phone could not be read
/// in full, and what to check: sent work comes back by itself, unsent does not.
Future<void> showDamagedStoresDialog(
  BuildContext context,
  DamagedStores damaged,
) {
  final paragraphs = [
    if (damaged.records)
      'Nekaterih zapisov ni bilo mogoče prebrati. Že poslani se vrnejo ob '
          'sinhronizaciji. Preverite, ali manjka kak zapis, ki še ni bil '
          'poslan, in ga vnesite znova.',
    if (damaged.walks)
      'Nekaterih obhodov ni bilo mogoče prebrati. Že poslani se vrnejo ob '
          'sinhronizaciji. Obhoda, ki še ni bil poslan, ni mogoče obnoviti.',
    if (damaged.activeWalk)
      'Obhoda, ki se je snemal, ni bilo mogoče prebrati, zato je snemanje '
          'končano. Njegove sledi ni mogoče obnoviti.'
          '${damaged.records ? '' : ' Zapisi, narejeni med obhodom, so '
              'ohranjeni.'}',
  ];

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: const Text('Shranjeni podatki so bili poškodovani'),
      content: Text(paragraphs.join('\n\n')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Razumem'),
        ),
      ],
    ),
  );
}
