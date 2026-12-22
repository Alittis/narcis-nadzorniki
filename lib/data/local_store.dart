import 'dart:io';

import 'package:narcis_nadzorniki/data/safe_file.dart';
import 'package:narcis_nadzorniki/models/disturbance.dart';

/// The records on the phone, unsent ones included (see [SafeFile]).
class LocalStore {
  LocalStore({Future<Directory> Function()? directory})
      : _file = SafeFile('motenj_store.json', directory: directory);

  final SafeFile _file;

  /// Whether the last [load] could not read everything (TB-66).
  bool get damaged => _file.damaged;

  Future<List<Disturbance>> load() => _file.loadList(Disturbance.fromJson);

  Future<void> save(List<Disturbance> items) => _file.write(
        encodeStoreList(items.map((item) => item.toJson()).toList()),
      );

  /// Deletes set-aside and temporary files, for a logout.
  Future<void> deleteLeftovers() => _file.deleteLeftovers();
}
