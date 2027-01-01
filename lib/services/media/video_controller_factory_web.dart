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

  final objectUrl = await storage.resolveWebObjectUrl(
    relativePath,
    mimeType: 'video/mp4',
  );
  if (objectUrl == null) {
    throw StateError('Kon videobestand niet openen vanuit browser-USB.');
  }
  return VideoPlayerController.networkUrl(Uri.parse(objectUrl));
}
