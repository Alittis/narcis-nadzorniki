// TB-66: what the app does at start-up with a store file it cannot read in
// full, on the real stores. The mock server refuses a record whose walk it has
// not received, as the real one does (`motnja_obhod_id_fkey`, a 500).

import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:narcis_nadzorniki/data/dataset_generation_store.dart';
import 'package:narcis_nadzorniki/data/hotspots_store.dart';
import 'package:narcis_nadzorniki/data/local_store.dart';
import 'package:narcis_nadzorniki/data/remote_api.dart';
import 'package:narcis_nadzorniki/data/tezave_store.dart';
import 'package:narcis_nadzorniki/data/walks_local_store.dart';
import 'package:narcis_nadzorniki/models/disturbance.dart';
import 'package:narcis_nadzorniki/models/walk.dart';
import 'package:narcis_nadzorniki/services/auth_service.dart';
import 'package:narcis_nadzorniki/services/photo_storage.dart';
import 'package:narcis_nadzorniki/state/app_state.dart';
import 'package:narcis_nadzorniki/widgets/damaged_stores_dialog.dart';

const _fgs = MethodChannel('flutter_foreground_task/methods');

Walk _walk(String id) => Walk(
      id: id,
      startedAt: DateTime.utc(2026, 12, 20, 9),
      endedAt: DateTime.utc(2026, 12, 20, 10),
      pendingSync: true,
      createdBy: 'warden@gov.si',
    );

Disturbance _record(String id, {String? obhodId}) => Disturbance(
      id: id,
      latitude: 45.79,
      longitude: 14.36,
      locationAccuracy: 'Natančna',
      observedAt: DateTime.utc(2026, 12, 20, 9, 15),
      types: const [],
      description: 'opis',
      photos: const [],
      observers: const [],
      actionTaken: 'Brez ukrepa',
      caseStatus: 'Odprto',
      pendingSync: true,
      createdAt: DateTime.utc(2026, 12, 20, 9, 15),
      createdBy: 'warden@gov.si',
      obhodId: obhodId,
    );

class _FakeAuth extends AuthService {
  @override
  Future<StoredSession?> readStoredSession() async =>
      const StoredSession(email: 'warden@gov.si', token: 'tok');
  @override
  Future<void> clearCache() async {}
  @override
  Future<void> revokeToken(String token) async {}
}

class _Connectivity implements Connectivity {
  _Connectivity(this.online);
  final bool online;
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      [online ? ConnectivityResult.wifi : ConnectivityResult.none];
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  final accepted = <String, String?>{};
  final serverWalks = <String>{};
  var refused = 0;

  File inDir(String name) => File('${dir.path}/$name');
  void cut(String name, int by) {
    final text = inDir(name).readAsStringSync();
    inDir(name).writeAsStringSync(text.substring(0, text.length - by));
  }

  LocalStore records() => LocalStore(directory: () async => dir);
  WalksLocalStore walks() => WalksLocalStore(directory: () async => dir);

  Future<AppState> boot({required bool online}) async {
    final client = MockClient((req) async {
      final path = req.url.path;
      if (req.method == 'POST' && path.endsWith('/walks')) {
        serverWalks.add((jsonDecode(req.body) as Map)['id'] as String);
        return http.Response('', 201);
      }
      if (req.method == 'POST' && path.endsWith('/disturbances')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final walk = body['obhodId'] as String?;
        if (walk != null && !serverWalks.contains(walk)) {
          refused++;
          return http.Response('{"error":"motnja_obhod_id_fkey"}', 500);
        }
        accepted[body['id'] as String] = walk;
        return http.Response('', 201);
      }
      return http.Response(
        jsonEncode(path.contains('/walks') ? {'walks': []} : {'records': []}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final state = AppState(
      localStore: records(),
      walksStore: walks(),
      remoteApi: RemoteApi(client: client),
      connectivity: _Connectivity(online),
      authService: _FakeAuth(),
      photoStorage: PhotoStorage(
        rootResolver: () => Directory('${dir.path}/disturbance_photos'),
      ),
      generationStore: DatasetGenerationStore(directory: () async => dir),
      tezaveStore: TezaveStore(directory: () async => dir),
      hotspotsStore: HotspotsStore(directory: () async => dir),
    );
    await state.init();
    return state;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tb66app');
    accepted.clear();
    serverWalks.clear();
    refused = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            _fgs, (call) async => call.method == 'isRunningService' ? false : null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_fgs, null);
    dir.deleteSync(recursive: true);
  });

  test('a damaged record store: what is readable is shown and sent, and the '
      'user is told once', () async {
    await records().save([for (final i in [1, 2, 3]) _record('m$i')]);
    cut('motenj_store.json', 40);

    final state = await boot(online: true);
    expect(accepted.keys, unorderedEquals(['m1', 'm2']));
    final damaged = state.takeDamagedStores();
    expect(
      [damaged.records, damaged.walks, damaged.activeWalk],
      [true, false, false],
    );
    expect(state.takeDamagedStores().isEmpty, isTrue, reason: 'only once');
    expect((await boot(online: false)).takeDamagedStores().isEmpty, isTrue,
        reason: 'nor at the next start');
  });

  test('healthy stores and a fresh install say nothing', () async {
    expect((await boot(online: false)).takeDamagedStores().isEmpty, isTrue);
    await records().save([_record('m1')]);
    await walks().save([_walk('w1')]);
    await walks().saveActive(_walk('w2').copyWith(pausedAt: DateTime.now()));
    final state = await boot(online: false);
    expect(state.takeDamagedStores().isEmpty, isTrue);
    expect(state.activeWalk?.id, 'w2');
  });

  test('records of a walk that cannot be read go without it, others keep '
      'theirs', () async {
    await records().save([
      _record('m1', obhodId: 'lost'),
      _record('m2', obhodId: 'w1'),
      _record('m3'),
    ]);
    await walks().save([_walk('w1')]);
    await walks().saveActive(_walk('lost').copyWith(pausedAt: DateTime.now()));
    cut('active_walk.json', 10);

    final state = await boot(online: true);
    expect(state.takeDamagedStores().activeWalk, isTrue);
    expect(state.activeWalk, isNull);
    expect(accepted, {'m1': null, 'm2': 'w1', 'm3': null});
    expect(refused, 0);
    expect(state.pendingPushCount, 0);
  });

  test('the same for a finished walk the damage took, with the active one kept',
      () async {
    await records().save([
      _record('m1', obhodId: 'lost'),
      _record('m2', obhodId: 'active'),
    ]);
    await walks().save([_walk('w1'), _walk('lost')]);
    await walks()
        .saveActive(_walk('active').copyWith(pausedAt: DateTime.now()));
    cut('walks_store.json', 40);

    final state = await boot(online: false);
    expect(state.takeDamagedStores().walks, isTrue);
    expect(
      {for (final r in state.records) r.id: r.obhodId},
      {'m1': null, 'm2': 'active'},
    );
  });

  test('a logout deletes the set-aside copies too', () async {
    await records().save([_record('m1'), _record('m2')]);
    await walks().saveActive(_walk('w1'));
    cut('motenj_store.json', 40);
    cut('active_walk.json', 10);
    final state = await boot(online: false);
    bool leftovers() => dir.listSync().any((f) => f.path.contains('.json.'));
    expect(leftovers(), isTrue);

    await state.logout();
    expect(leftovers(), isFalse);
    expect(state.takeDamagedStores().isEmpty, isTrue);
    expect(inDir('motenj_store.json').readAsStringSync(), '[]');
  });

  testWidgets('a damaged walk alone: the records are said to be safe',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDamagedStoresDialog(
              context, const DamagedStores(activeWalk: true)),
          child: const Text('odpri'),
        ),
      ),
    ));
    await tester.tap(find.text('odpri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('so ohranjeni'), findsOneWidget);
  });

  testWidgets('the notice names what was damaged, and fits a small phone with '
      'large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show(DamagedStores damaged) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDamagedStoresDialog(context, damaged),
              child: const Text('odpri'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('odpri'));
      await tester.pumpAndSettle();
    }

    await show(const DamagedStores(records: true));
    expect(find.textContaining('Nekaterih zapisov'), findsOneWidget);
    expect(find.textContaining('obhod'), findsNothing);
    await tester.tap(find.text('Razumem'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await show(
      const DamagedStores(records: true, walks: true, activeWalk: true),
    );
    expect(find.textContaining('Obhoda, ki se je snemal'), findsOneWidget);
    expect(find.textContaining('so ohranjeni'), findsNothing,
        reason: 'not when records were damaged too');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Razumem'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
