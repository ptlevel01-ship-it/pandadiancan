import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:js_interop' as js_interop;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

int _storeMapViewId = 0;

Widget storeMapView({
  required String mapKey,
  required String latitude,
  required String longitude,
  required List<dynamic> stores,
  required ValueChanged<int> onMarkerTap,
  required String unavailableText,
  required String loadErrorText,
}) => _TencentStoreMap(
  mapKey: mapKey,
  latitude: latitude,
  longitude: longitude,
  stores: stores,
  onMarkerTap: onMarkerTap,
  unavailableText: unavailableText,
  loadErrorText: loadErrorText,
);

class _TencentStoreMap extends StatefulWidget {
  const _TencentStoreMap({
    required this.mapKey,
    required this.latitude,
    required this.longitude,
    required this.stores,
    required this.onMarkerTap,
    required this.unavailableText,
    required this.loadErrorText,
  });

  final String mapKey;
  final String latitude;
  final String longitude;
  final List<dynamic> stores;
  final ValueChanged<int> onMarkerTap;
  final String unavailableText;
  final String loadErrorText;

  @override
  State<_TencentStoreMap> createState() => _TencentStoreMapState();
}

class _TencentStoreMapState extends State<_TencentStoreMap> {
  late final String viewType;
  late final html.IFrameElement frame;
  StreamSubscription<html.MessageEvent>? messageSubscription;

  @override
  void initState() {
    super.initState();
    viewType = 'yunbei-store-map-${_storeMapViewId++}';
    frame = html.IFrameElement()
      ..srcdoc = _document()
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => frame);
    messageSubscription = html.window.onMessage.listen(_onMessage);
  }

  String _document() {
    final markers = <Map<String, dynamic>>[];
    for (var i = 0; i < widget.stores.length; i++) {
      final raw = widget.stores[i];
      if (raw is! Map) continue;
      final store = Map<String, dynamic>.from(raw);
      final lat = double.tryParse('${store['lat'] ?? store['latitude'] ?? ''}');
      final lng = double.tryParse(
        '${store['lng'] ?? store['longitude'] ?? ''}',
      );
      if (lat == null || lng == null) continue;
      markers.add({
        'index': i,
        'lat': lat,
        'lng': lng,
        'name': '${store['name'] ?? ''}',
        'icon': '${store['icon'] ?? ''}',
      });
    }
    final safeJson = jsonEncode(markers).replaceAll('<', r'\u003c');
    final centerLat = double.tryParse(widget.latitude) ?? 39.909;
    final centerLng = double.tryParse(widget.longitude) ?? 116.39742;
    final key = Uri.encodeQueryComponent(widget.mapKey);
    final loadErrorText = jsonEncode(widget.loadErrorText);
    return '''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1"><style>*{box-sizing:border-box}html,body,#map{height:100%;width:100%;margin:0;overflow:hidden}body{font:14px sans-serif}</style><script src="https://map.qq.com/api/gljs?v=1.exp&key=$key"></script></head><body><div id="map"></div><script>
const stores=$safeJson;
try {
 const center=new TMap.LatLng($centerLat,$centerLng);
 const map=new TMap.Map(document.getElementById('map'),{center,zoom:12});
 const styles={};
 const geometries=stores.map(s=>{const styleId='shop_'+s.index;styles[styleId]=new TMap.MarkerStyle({width:25,height:25,anchor:{x:12,y:25},src:s.icon||'https://mapapi.qq.com/web/lbs/javascriptGL/demo/img/markerDefault.png'});return {id:String(s.index),styleId,position:new TMap.LatLng(s.lat,s.lng),properties:{title:s.name}};});
 if(geometries.length){
  const layer=new TMap.MultiMarker({map,styles,geometries});
  layer.on('click',e=>{const index=Number(e.geometry.id);window.parent.postMessage({type:'storeMarker',index},'*');});
 }
} catch(e) {const message=document.createElement('div');message.style.cssText='padding:16px;color:#777';message.textContent=$loadErrorText;document.getElementById('map').replaceChildren(message);}
</script></body></html>''';
  }

  void _onMessage(html.MessageEvent event) {
    if (event.source != frame.contentWindow) return;
    final value = (event.data as js_interop.JSAny).dartify();
    if (value is Map && value['type'] == 'storeMarker') {
      final index = int.tryParse('${value['index']}');
      if (index != null) widget.onMarkerTap(index);
    }
  }

  @override
  void didUpdateWidget(covariant _TencentStoreMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mapKey != widget.mapKey ||
        oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.stores != widget.stores ||
        oldWidget.unavailableText != widget.unavailableText ||
        oldWidget.loadErrorText != widget.loadErrorText) {
      frame.srcdoc = _document();
    }
  }

  @override
  void dispose() {
    messageSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.mapKey.isEmpty
      ? ColoredBox(
          color: Color(0xfff2f3f5),
          child: Center(child: Text(widget.unavailableText)),
        )
      : HtmlElementView(viewType: viewType);
}
