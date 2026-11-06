import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

Widget sourceVideo({
  required String url,
  required String poster,
  required double height,
  required bool autoplay,
  required bool loop,
  bool controls = true,
}) => _NativeSourceVideo(
  key: ValueKey('$url|$poster|$autoplay|$loop|$controls'),
  url: url,
  poster: poster,
  height: height,
  autoplay: autoplay,
  loop: loop,
  controls: controls,
);

Future<void> openExternalUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class _NativeSourceVideo extends StatefulWidget {
  const _NativeSourceVideo({
    super.key,
    required this.url,
    required this.poster,
    required this.height,
    required this.autoplay,
    required this.loop,
    required this.controls,
  });

  final String url;
  final String poster;
  final double height;
  final bool autoplay;
  final bool loop;
  final bool controls;

  @override
  State<_NativeSourceVideo> createState() => _NativeSourceVideoState();
}

class _NativeSourceVideoState extends State<_NativeSourceVideo> {
  VideoPlayerController? controller;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (widget.url.isEmpty) return;
    final player = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    controller = player;
    try {
      await player.initialize();
      await player.setLooping(widget.loop);
      if (widget.autoplay) await player.play();
      if (mounted && identical(controller, player)) setState(() {});
    } catch (_) {
      if (mounted && identical(controller, player)) {
        setState(() => failed = true);
      }
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  Widget _poster() => Stack(
    alignment: Alignment.center,
    children: [
      if (widget.poster.isNotEmpty)
        Image.network(
          widget.poster,
          width: double.infinity,
          height: widget.height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      if (widget.controls && !failed)
        const Icon(Icons.play_circle_outline, size: 54, color: Colors.white),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final player = controller;
    if (player == null || !player.value.isInitialized || failed) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: _poster(),
      );
    }
    final size = player.value.size;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: VideoPlayer(player),
                ),
              ),
            ),
          ),
          if (widget.controls)
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: player,
              builder: (context, value, _) => IconButton.filledTonal(
                onPressed: () =>
                    value.isPlaying ? player.pause() : player.play(),
                iconSize: 36,
                icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
              ),
            ),
        ],
      ),
    );
  }
}
