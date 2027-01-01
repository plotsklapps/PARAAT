import 'dart:io';

import 'package:video_player/video_player.dart';

import '../storage/demo_storage_source.dart';
import '../storage/ikredme_storage.dart';

Future<VideoPlayerController> createOfflineVideoController(
  IkRedMeStorageSource storage,
  String relativePath,
) async {
  if (storage.isDemo) {
    return VideoPlayerController.asset(
      DemoStorageSource.assetPath(relativePath),
    );
  }

  final nativePath = await storage.resolveNativeFilePath(relativePath);
  if (nativePath == null) {
    throw StateError('Kon lokaal videobestand niet vinden: $relativePath');
  }
  return VideoPlayerController.file(File(nativePath));
}
