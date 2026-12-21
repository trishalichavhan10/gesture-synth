import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';

import 'hand_frame.dart';
import 'hand_tracker.dart';

/// Talks to the Java code in android/ via platform channels.
///
/// Accepts either a single flat 42-double list (legacy) or a nested list of
/// up to 2 hands (each 42 doubles) from `HandTrackerPlugin.java`.
class MediaPipeTracker implements HandTracker {
  static const _method = MethodChannel('gesture_synth/tracker');
  static const _events = EventChannel('gesture_synth/landmarks');

  @override
  Stream<HandFrame?> get frames =>
      rawHandsFrames.map((hands) => hands.isEmpty ? null : hands.first);

  Stream<List<HandFrame>> get rawHandsFrames =>
      _events.receiveBroadcastStream().map((raw) {
        if (raw == null || raw is! List || raw.isEmpty) return const [];
        if (raw.first is num) {
          final hand = _parseHand(raw);
          return hand == null ? const [] : [hand];
        }
        final hands = <HandFrame>[];
        for (final entry in raw) {
          if (entry is List) {
            final hand = _parseHand(entry);
            if (hand != null) hands.add(hand);
          }
          if (hands.length >= 2) break;
        }
        return hands;
      });

  HandFrame? _parseHand(List<dynamic> raw) {
    if (raw.length != HandFrame.landmarkCount * 2) return null;
    final pts = <Point<double>>[
      for (var i = 0; i < raw.length; i += 2)
        Point<double>(
          (raw[i] as num).toDouble(),
          (raw[i + 1] as num).toDouble(),
        ),
    ];
    return HandFrame(pts);
  }

  @override
  Future<void> start() => _method.invokeMethod<void>('start');

  @override
  Future<void> stop() => _method.invokeMethod<void>('stop');
}
