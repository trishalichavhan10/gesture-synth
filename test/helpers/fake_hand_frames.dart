import 'dart:math';

import 'package:gesture_synth/features/tracking/hand_frame.dart';

HandFrame openHandAt(double x, double y) =>
    HandFrame.synthetic(Point<double>(x, y), open: true);

HandFrame fistAt(double x, double y) =>
    HandFrame.synthetic(Point<double>(x, y), open: false);
