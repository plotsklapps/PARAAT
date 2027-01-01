import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../utils/formatters.dart';
import 'file_random_access_source.dart';
import 'paraat_storage.dart';
import 'random_access_source.dart';

String get platformStickHint {
  if (Platform.isAndroid || Platform.isIOS) {
    return 'Sluit je IkRedMe USB-C stick aan en selecteer de IkRedMe-map via de bestandenkiezer.';
  }
  return 'Sluit je IkRedMe USB-stick aan en kies de schijf of map waarin paraat.json staat.';
}

Future<StickPickerResult> pickParaatStick() async {
  try {
    final selectedUri = await FilePicker.pickDirectory(
      dialogTitle: 'Selecteer IkRedMe USB-stick of map',
    );
    if (selectedUri == null) {
      return const StickPickerResult(cancelled: true);
    }

    final selectedDir = selectedUri.scheme == 'file'
        ? selectedUri.toFilePath()
        : selectedUri.path;
    if (selectedDir.trim().isEmpty) {
      return const StickPickerResult(cancelled: true);
    }

    final resolved = await _resolveStickRoot(selectedDir);
    if (resolved == null) {
      return const StickPickerResult(
        message: 'Geen paraat.json gevonden in de gekozen map. Kies de hoofdmap van je IkRedMe USB-stick.',
      );
    }

    return StickPickerResult(source: LocalDirectoryStorageSource(resolved));
  } catch (e) {
    return StickPickerResult(message: 'Kon map niet openen: $e');
  }
}

Future<ParaatStorageSource?> openPersistedStick(String path) async {
  final resolved = await _resolveStickRoot(path);
  if (resolved == null) return null;
  return LocalDirectoryStorageSource(resolved);
}

Future<String?> _resolveStickRoot(String candidatePath) async {
  final direct = File(p.join(candidatePath, 'paraat.json'));
  if (await direct.exists()) return candidatePath;

  final nestedIkRedMe = File(p.join(candidatePath, 'IkRedMe', 'paraat.json'));
  if (await nestedIkRedMe.exists()) return p.join(candidatePath, 'IkRedMe');

  final nested = File(p.join(candidatePath, 'PARAAT', 'paraat.json'));
  if (await nested.exists()) return p.join(candidatePath, 'PARAAT');

  return null;
}

class LocalDirectoryStorageSource extends ParaatStorageSource {
  LocalDirectoryStorageSource(this.rootDirectory);

  final String rootDirectory;

  @override
  String get sourceName => p.basename(rootDirectory).isEmpty
      ? rootDirectory
      : p.basename(rootDirectory);

  @override
  bool get isDemo => false;

  @override
  String? get persistedPath => rootDirectory;

  File _resolveFile(String relativePath) {
    final segments = normalizeRelativePath(relativePath)
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    return File(p.joinAll([rootDirectory, ...segments]));
  }

  @override
  Future<bool> exists(String relativePath) {
    return _resolveFile(relativePath).exists();
  }

  @override
  Future<String> readText(String relativePath) {
    return _resolveFile(relativePath).readAsString();
  }

  @override
  Future<Uint8List> readBytes(String relativePath) {
    return _resolveFile(relativePath).readAsBytes();
  }

  @override
  Future<RandomAccessByteSource> openRandomAccess(String relativePath) async {
    final file = _resolveFile(relativePath);
    final raf = await file.open();
    return FileRandomAccessSource(raf);
  }

  @override
  Future<String?> resolveNativeFilePath(String relativePath) async {
    final file = _resolveFile(relativePath);
    if (await file.exists()) {
      return file.path;
    }
    return null;
  }
}
