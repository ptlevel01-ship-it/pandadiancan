import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

int _sourceVideoId = 0;

Widget sourceVideo({
  required String url,
  required String poster,
  required double height,
  required bool autoplay,
  required bool loop,
  bool controls = true,
}) => _SourceVideo(
  key: ValueKey('$url|$poster|$autoplay|$loop'),
  url: url,
  poster: poster,
  height: height,
  autoplay: autoplay,
  loop: loop,
  controls: controls,
);

void openExternalUrl(String url) {
  html.window.open(url, '_blank');
}

class _SourceVideo extends StatefulWidget {
  const _SourceVideo({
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
  State<_SourceVideo> createState() => _SourceVideoState();
}

class _SourceVideoState extends State<_SourceVideo> {
  late final String viewType;

  @override
  void initState() {
    super.initState();
    viewType = 'yunbei-source-video-${_sourceVideoId++}';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final video = html.VideoElement()
        ..src = widget.url
        ..poster = widget.poster
        ..controls = widget.controls
        ..autoplay = widget.autoplay
        ..loop = widget.loop
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = 'cover';
      return video;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: HtmlElementView(viewType: viewType),
  );
}
