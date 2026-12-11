import 'package:flutter/material.dart';

Widget storeMapView({
  required String mapKey,
  required String latitude,
  required String longitude,
  required List<dynamic> stores,
  required ValueChanged<int> onMarkerTap,
  required String unavailableText,
  required String loadErrorText,
}) => const ColoredBox(
  color: Color(0xfff2f3f5),
  child: Center(
    child: Icon(Icons.map_outlined, color: Colors.black38, size: 36),
  ),
);
