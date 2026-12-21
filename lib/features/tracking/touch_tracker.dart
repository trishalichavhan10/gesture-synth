import 'dart:async';
import 'dart:math';

import 'hand_frame.dart';
import 'hand_tracker.dart';

/// Emits synthetic [HandFrame] events from normalized touch coordinates.
class TouchTracker implements HandTracker {
  final StreamController<HandFrame?> _controller =
      StreamController<HandFrame?>.broadcast();

  bool _running = false;

  @override
  Stream<HandFrame?> get frames => _controller.stream;

  @override
  Future<void> start() async {
    _running = true;
  }

  @override
  Future<void> stop() async {
    _running = false;
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  /// Emits a synthetic hand at [normalized] (clamped to 0..1).
  void touch(Point<double> normalized, {bool open = true}) {
    if (!_running || _controller.isClosed) return;
    final clamped = Point<double>(
      normalized.x.clamp(0.0, 1.0),
      normalized.y.clamp(0.0, 1.0),
    );
    _controller.add(HandFrame.synthetic(clamped, open: open));
  }

  /// Signals that the hand/touch has been lifted.
  void release() {
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  Future<void> dispose() => _controller.close();
}
