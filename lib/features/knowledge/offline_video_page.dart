import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../app/app_state.dart';
import '../../core/media/video_controller_factory.dart';
import '../../core/models/paraat_models.dart';

class OfflineVideoPage extends StatefulWidget {
  const OfflineVideoPage({super.key, required this.video});

  final ParaatVideo video;

  @override
  State<OfflineVideoPage> createState() => _OfflineVideoPageState();
}

class _OfflineVideoPageState extends State<OfflineVideoPage> {
  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null && _loading && _error == null) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    try {
      final storage = ParaatScope.of(context).storage;
      final controller = await createOfflineVideoController(
        storage,
        widget.video.relativePath,
      );
      await controller.initialize();
      await controller.setLooping(true);
      controller.addListener(_onVideoTick);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
      });
      await controller.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Video kan op dit platform niet direct afgespeeld worden: $e';
      });
    }
  }

  void _onVideoTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.video.title),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: Colors.black,
                  constraints: const BoxConstraints(minHeight: 220),
                  child: _loading
                      ? const AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : _error != null || controller == null
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.videocam_off_rounded,
                                      size: 48, color: scheme.error),
                                  const SizedBox(height: 12),
                                  Text(
                                    _error ?? 'Kon video niet laden.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tip: op desktop kun je het bestand ook direct openen vanaf de USB-stick: ${widget.video.relativePath}',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: controller.value.aspectRatio > 0
                                  ? controller.value.aspectRatio
                                  : 16 / 9,
                              child: VideoPlayer(controller),
                            ),
                ),
              ),
              if (controller != null && controller.value.isInitialized) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        VideoProgressIndicator(
                          controller,
                          allowScrubbing: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: () {
                                if (controller.value.isPlaying) {
                                  controller.pause();
                                } else {
                                  controller.play();
                                }
                              },
                              icon: Icon(
                                controller.value.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(
                                controller.value.isPlaying
                                    ? 'Pauzeren'
                                    : 'Afspelen',
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () {
                                controller.seekTo(Duration.zero);
                                controller.play();
                              },
                              icon: const Icon(Icons.replay_rounded),
                              label: const Text('Opnieuw'),
                            ),
                            const Spacer(),
                            Text(
                              '${_formatDuration(controller.value.position)} / '
                              '${_formatDuration(controller.value.duration)}',
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.video.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.video.summary,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bestand op stick: ${widget.video.relativePath}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
