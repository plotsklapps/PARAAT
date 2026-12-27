import 'dart:io';

import 'package:video_player/video_player.dart';

import '../storage/paraat_storage.dart';

Future<VideoPlayerController> createOfflineVideoController(
  ParaatStorageSource storage,
  String relativePath,
) async {
  if (storage.isDemo) {
    final cleaned = relativePath.replaceFirst(RegExp(r'^/+'), '');
    return VideoPlayerController.asset('assets/demo_stick/$cleaned');
  }

  final nativePath = await storage.resolveNativeFilePath(relativePath);
  if (nativePath == null) {
    throw StateError('Kon lokaal videobestand niet vinden: $relativePath');
  }
  return VideoPlayerController.file(File(nativePath));
}
