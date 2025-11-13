import 'package:flutter/material.dart';

class KJInsets {
  static const double gap8 = 8.0;
  static const double gap12 = 12.0;
  static const double gap16 = 16.0;
  static const double gap24 = 24.0;
  static const double gap26 = 26.0;
  static const double gap32 = 32.0;
  static const double gap38 = 38.0;
  static const double gap40 = 40.0;
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(horizontal: 16);
  static const EdgeInsets horizontal20 = EdgeInsets.symmetric(horizontal: 20);
  static const EdgeInsets horizontal16 = EdgeInsets.symmetric(horizontal: 16);
  static const EdgeInsets horizontal32 = EdgeInsets.symmetric(horizontal: 32);
  static const EdgeInsets zero = EdgeInsets.zero;
  static EdgeInsets only({
    double top = 0,
    double left = 0,
    double right = 0,
    double bottom = 0,
  }) => EdgeInsets.only(top: top, left: left, right: right, bottom: bottom);
}
