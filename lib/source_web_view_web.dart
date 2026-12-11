import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

int _sourceWebViewId = 0;

Widget sourceWebView({required String url}) => _SourceWebView(url: url);

class _SourceWebView extends StatefulWidget {
  const _SourceWebView({required this.url});

  final String url;

  @override
  State<_SourceWebView> createState() => _SourceWebViewState();
}

class _SourceWebViewState extends State<_SourceWebView> {
  late final String viewType;
  late final html.IFrameElement frame;

  @override
  void initState() {
    super.initState();
    viewType = 'yunbei-source-web-view-${_sourceWebViewId++}';
    frame = html.IFrameElement()
      ..src = widget.url
      ..title = 'Embedded web page'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => frame);
  }

  @override
  void didUpdateWidget(covariant _SourceWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) frame.src = widget.url;
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox.expand(child: HtmlElementView(viewType: viewType));
}
