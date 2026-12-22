import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// TB-66: one store file in the app's documents folder, holding work that may
/// exist nowhere else.
///
/// - A write goes to a temporary file, is flushed, and is then renamed over the
///   old one: whenever the app or the phone dies, the file is the old content
///   or the new, never a part of it.
/// - Reads, writes and deletes run one at a time, in the order they were
///   called, so the file ends as the last content saved. The order holds
///   within one isolate; a second isolate writing the same file needs its own
///   [temporary] name.
/// - A file that cannot be read is not simply overwritten: a copy stays beside
///   the store as `<name>.damaged-<time>` until [deleteLeftovers].
/// - A load never throws: without a readable file it returns nothing.
class SafeFile {
  SafeFile(
    this.name, {
    Future<Directory> Function()? directory,
    this.temporary = 'new',
  }) : _directory = directory ?? getApplicationDocumentsDirectory;

  final String name;
  final String temporary;
  final Future<Directory> Function() _directory;
  Future<void> _last = Future.value();

  /// Whether the last load found a file it could not read, or not all of it.
  bool get damaged => _damaged;
  bool _damaged = false;

  Future<T> _inTurn<T>(Future<T> Function(File file) action) {
    final result = _last.then(
      (_) async => action(File('${(await _directory()).path}/$name')),
    );
    // A failure belongs to its own caller, not to whoever is next in line.
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<T> _load<T>(T nothing, Future<T> Function(File file) read) async {
    _damaged = false;
    try {
      return await _inTurn(
        (file) async => await file.exists() ? await read(file) : nothing,
      );
    } catch (e) {
      debugPrint('[store] $name not loaded: $e');
      return nothing;
    }
  }

  Future<void> write(String content) =>
      _inTurn((file) => _replace(file, content));

  Future<void> delete() => _inTurn((file) async {
        if (await file.exists()) await file.delete();
      });

  Future<void> _replace(File file, String content) async {
    final next = File('${file.path}.$temporary');
    await next.writeAsString(content, flush: true);
    await next.rename(file.path);
  }

  /// The file as one JSON object; null when there is none, or when it cannot
  /// be read — it is then set aside and [damaged] is true.
  Future<T?> loadObject<T extends Object>(
    T Function(Map<String, dynamic> json) fromJson,
  ) =>
      _load(null, (file) async {
        try {
          return fromJson(
            jsonDecode(await file.readAsString()) as Map<String, dynamic>,
          );
        } catch (e) {
          _damaged = true;
          // The type only: a FormatException quotes the text it failed on.
          debugPrint('[store] $name cannot be read, set aside: '
              '${e.runtimeType}');
          await _setAside(file);
          return null;
        }
      });

  /// The file as a JSON list, entry by entry. When some of it cannot be read,
  /// the entries that can are returned and become the file's content, a copy
  /// of the damaged file is set aside, and [damaged] is true.
  Future<List<T>> loadList<T>(
    T Function(Map<String, dynamic> json) fromJson,
  ) =>
      _load(<T>[], (file) async {
        final List<int> bytes;
        try {
          bytes = await file.readAsBytes();
        } catch (e) {
          _damaged = true;
          debugPrint('[store] $name cannot be read, set aside: $e');
          await _setAside(file);
          return <T>[];
        }
        final read = readStoreList(bytes);
        final items = <T>[];
        final kept = <Object?>[];
        for (final entry in read.entries) {
          try {
            items.add(fromJson(entry as Map<String, dynamic>));
            kept.add(entry);
          } catch (_) {
            _damaged = true;
          }
        }
        _damaged = _damaged || !read.complete;
        if (!_damaged && !read.trailing) return items;
        debugPrint('[store] $name: ${items.length} entries read, '
            'damaged=$_damaged, older text after the list=${read.trailing}');
        try {
          // The copy first: until the last step the damaged file stays in
          // place, so an app killed here finds it again at the next start.
          if (_damaged) await _setAside(file, bytes);
          await _replace(file, encodeStoreList(kept));
        } catch (e) {
          debugPrint('[store] $name not repaired: $e');
        }
        return items;
      });

  /// Copies [bytes] beside the store or, without them, moves the file itself.
  Future<void> _setAside(File file, [List<int>? bytes]) async {
    final aside =
        '${file.path}.damaged-${DateTime.now().microsecondsSinceEpoch}';
    if (bytes == null) {
      await file.rename(aside);
    } else if (bytes.isNotEmpty) {
      await File(aside).writeAsBytes(bytes, flush: true);
    }
  }

  /// Deletes what a damaged file or an interrupted write left beside the store
  /// (logout: it is the person's data as much as the store itself). Never
  /// throws: it must not stop a logout.
  Future<void> deleteLeftovers() async {
    try {
      await _inTurn((file) async {
        await for (final entry in file.parent.list()) {
          if (entry is File && entry.path.startsWith('${file.path}.')) {
            await entry.delete();
          }
        }
      });
    } catch (e) {
      debugPrint('[store] $name: leftovers not deleted: $e');
    }
  }
}

/// The format both list stores have always been written in. [readStoreList]
/// relies on its line layout.
String encodeStoreList(List<Object?> entries) =>
    const JsonEncoder.withIndent('  ').convert(entries);

/// What can be read of a stored list.
///
/// `complete` is false when an entry or the end of the list is missing.
/// `trailing` is true when the list is whole and followed by the end of an
/// older one. Versions before TB-66 left that when two saves overlapped, or a
/// logout and a save. What follows is dropped: nothing in the file tells a
/// record that was never sent from one the person deleted or signed out of.
@visibleForTesting
({List<Object?> entries, bool complete, bool trailing}) readStoreList(
  List<int> bytes,
) {
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is List) {
      return (entries: decoded, complete: true, trailing: false);
    }
  } on FormatException {
    // Read line by line below.
  }
  // Each entry opens and closes on a line of its own, indented by two. A line
  // break inside a text is escaped, so no text can look like one.
  final lines =
      const LineSplitter().convert(utf8.decode(bytes, allowMalformed: true));
  final entries = <Object?>[];
  // `[]` written over the start of a longer list: `[`, a line break, `  {`.
  if (lines.isNotEmpty && lines.first == '[]  {') {
    return (entries: entries, complete: true, trailing: true);
  }
  var complete = lines.isNotEmpty && lines.first == '[';
  StringBuffer? open;
  for (final line in lines.skip(1)) {
    if (line.startsWith(']')) {
      return (
        entries: entries,
        complete: complete && open == null,
        trailing: true,
      );
    }
    if (line == '  {') {
      if (open != null) complete = false;
      open = StringBuffer();
    }
    if (open == null) {
      complete = false;
    } else if (line == '  }' || line == '  },') {
      open.write('}');
      try {
        entries.add(jsonDecode(open.toString()));
      } on FormatException {
        complete = false;
      }
      open = null;
    } else {
      open.writeln(line);
    }
  }
  return (entries: entries, complete: false, trailing: false);
}
