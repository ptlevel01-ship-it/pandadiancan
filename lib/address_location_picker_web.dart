import 'dart:async';
import 'dart:html' as html;
import 'dart:js_interop' as js_interop;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

int _addressPickerViewId = 0;

Widget addressLocationPicker({
  required String mapKey,
  required String initialCoordinates,
  required ValueChanged<Map<String, dynamic>> onLocationSelected,
}) => _TencentAddressPicker(
  mapKey: mapKey,
  initialCoordinates: initialCoordinates,
  onLocationSelected: onLocationSelected,
);

class _TencentAddressPicker extends StatefulWidget {
  const _TencentAddressPicker({
    required this.mapKey,
    required this.initialCoordinates,
    required this.onLocationSelected,
  });

  final String mapKey;
  final String initialCoordinates;
  final ValueChanged<Map<String, dynamic>> onLocationSelected;

  @override
  State<_TencentAddressPicker> createState() => _TencentAddressPickerState();
}

class _TencentAddressPickerState extends State<_TencentAddressPicker> {
  late final String viewType;
  late final html.IFrameElement frame;
  StreamSubscription<html.MessageEvent>? messageSubscription;

  @override
  void initState() {
    super.initState();
    viewType = 'yunbei-address-picker-${_addressPickerViewId++}';
    final locator = Uri.parse(
      'https://apis.map.qq.com/tools/locpicker'
      '?search=1&type=1'
      '&key=${Uri.encodeQueryComponent(widget.mapKey)}'
      '&referer=ybwmV3app'
      '${widget.initialCoordinates.trim().isNotEmpty ? '&coord=${widget.initialCoordinates.trim()}' : ''}',
    );
    frame = html.IFrameElement()
      ..src = locator.toString()
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => frame);
    messageSubscription = html.window.onMessage.listen(_onMessage);
  }

  void _onMessage(html.MessageEvent event) {
    if (event.origin != 'https://apis.map.qq.com') return;
    // The picker can emit an initial empty message while its iframe loads.
    // Guard it before converting from JS to Dart so it cannot crash the page.
    final data = event.data;
    if (data == null) return;
    final value = (data as js_interop.JSAny).dartify();
    if (value is! Map || value['module'] != 'locationPicker') return;
    final point = value['latlng'];
    final coordinates = point is Map ? point : const <String, dynamic>{};
    if (coordinates['lat'] == null || coordinates['lng'] == null) return;
    widget.onLocationSelected({
      'address': '${value['poiaddress'] ?? ''}',
      'name': '${value['poiname'] ?? ''}',
      'lat': '${coordinates['lat'] ?? ''}',
      'lng': '${coordinates['lng'] ?? ''}',
    });
  }

  @override
  void dispose() {
    messageSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: viewType);
}
