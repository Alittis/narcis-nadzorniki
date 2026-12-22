import 'dart:convert';
import 'dart:io';

import 'package:narcis_nadzorniki/data/safe_file.dart';
import 'package:narcis_nadzorniki/models/walk.dart';

/// Persistent storage for walk-around (obhod) records on the phone.
///
/// Two separate files:
/// - `walks_store.json` — completed walks (server-confirmed or queued for
///   push). Points are stripped from this file once the walk has been
///   pushed; they live server-side and are lazy-fetched on detail-view.
/// - `active_walk.json` — the in-progress walk and its growing point
///   buffer. Saved on every tick so an app kill mid-walk doesn't lose
///   captured data. Deleted on `endWalk` (the row is moved into
///   `walks_store.json` with `pendingSync=true`).
class WalksLocalStore {
  WalksLocalStore({Future<Directory> Function()? directory})
      : _walks = SafeFile('walks_store.json', directory: directory),
        _active = SafeFile(activeFile, directory: directory);

  /// Written by the walk recorder's isolate too, see `WalkTaskHandler`.
  static const activeFile = 'active_walk.json';

  final SafeFile _walks;
  final SafeFile _active;

  /// Whether the last [load] could not read everything (TB-66).
  bool get damaged => _walks.damaged;

  /// Whether the last [loadActive] found a walk it could not read (TB-66).
  bool get activeDamaged => _active.damaged;

  Future<List<Walk>> load() => _walks.loadList(Walk.fromJson);

  Future<void> save(List<Walk> items) => _walks.write(
        encodeStoreList(items.map((item) => item.toJson()).toList()),
      );

  /// Reads the in-progress walk if one is on disk. Returns null when no
  /// active walk file exists or it's malformed (don't fail the app on a
  /// corrupted snapshot — set it aside and start fresh).
  Future<Walk?> loadActive() => _active.loadObject(Walk.fromJson);

  Future<void> saveActive(Walk walk) =>
      _active.write(jsonEncode(walk.toJson()));

  Future<void> clearActive() => _active.delete();

  /// Deletes set-aside and temporary files, for a logout.
  Future<void> deleteLeftovers() async {
    await _walks.deleteLeftovers();
    await _active.deleteLeftovers();
  }
}
