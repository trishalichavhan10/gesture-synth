import 'hand_frame.dart';
import 'hand_tracker.dart';

/// Non-web stub for [WebHandTracker].
class WebHandTracker implements HandTracker {
  @override
  Stream<HandFrame?> get frames => const Stream<HandFrame?>.empty();

  Stream<List<HandFrame>> get rawHandsFrames =>
      const Stream<List<HandFrame>>.empty();

  @override
  Future<void> start() {
    throw UnsupportedError('WebHandTracker is only available on Flutter web.');
  }

  @override
  Future<void> stop() async {}

  Future<void> dispose() async {}
}
