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

  final objectUrl = await storage.resolveWebObjectUrl(
    relativePath,
    mimeType: 'video/mp4',
  );
  if (objectUrl == null) {
    throw StateError('Kon videobestand niet openen vanuit browser-USB.');
  }
  return VideoPlayerController.networkUrl(Uri.parse(objectUrl));
}
