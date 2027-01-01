import 'package:video_player/video_player.dart';

import '../storage/ikredme_storage.dart';
import 'video_controller_factory_io.dart'
    if (dart.library.js_interop) 'video_controller_factory_web.dart'
    as impl;

Future<VideoPlayerController> createOfflineVideoController(
  IkRedMeStorageSource storage,
  String relativePath,
) {
  return impl.createOfflineVideoController(storage, relativePath);
}
