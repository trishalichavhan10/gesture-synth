import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'hand_frame.dart';
import 'hand_tracker.dart';

@JS('gestureSynthWebcam')
external _GestureSynthWebcamBridge? get _webcamBridge;

extension type _GestureSynthWebcamBridge(JSObject _) implements JSObject {
  external JSPromise<JSAny?> start(JSFunction onLandmarks, JSFunction onError);
  external void stop();
}

/// Web [HandTracker] bridged to MediaPipe Tasks Vision JS via `dart:js_interop`.
///
/// Supports up to 2 hands; landmarks emitted from JavaScript are already
/// X-mirrored for selfie view.
class WebHandTracker implements HandTracker {
  final StreamController<List<HandFrame>> _handsController =
      StreamController<List<HandFrame>>.broadcast();

  bool _running = false;

  @override
  Stream<HandFrame?> get frames =>
      _handsController.stream.map((hands) => hands.isEmpty ? null : hands.first);

  /// Emits 0, 1, or 2 mirrored [HandFrame] instances per video frame.
  Stream<List<HandFrame>> get rawHandsFrames => _handsController.stream;

  @override
  Future<void> start() async {
    if (_running) return;
    final bridge = _webcamBridge;
    if (bridge == null) {
      throw StateError(
        'MediaPipe webcam bridge is not loaded. Check web/index.html.',
      );
    }

    final onLandmarks = ((JSAny? raw) {
      if (_handsController.isClosed) return;
      if (raw == null) {
        _handsController.add(const []);
        return;
      }

      final outer = (raw as JSArray<JSAny?>).toDart;
      if (outer.isEmpty) {
        _handsController.add(const []);
        return;
      }

      // Legacy single-hand flat array of 42 numbers.
      if (outer.first.isA<JSNumber>()) {
        final hand = _parseFlatHand(raw as JSArray<JSNumber>);
        _handsController.add(hand == null ? const [] : [hand]);
        return;
      }

      // Multi-hand nested array: up to 2 hands, each 42 numbers.
      final hands = <HandFrame>[];
      for (final item in outer) {
        if (item == null || !item.isA<JSArray>()) continue;
        final hand = _parseFlatHand(item as JSArray<JSNumber>);
        if (hand != null) {
          hands.add(hand);
        }
        if (hands.length >= 2) break;
      }
      _handsController.add(hands);
    }).toJS;

    final onError = ((JSString message) {
      if (!_handsController.isClosed) {
        _handsController.addError(StateError(message.toDart));
      }
    }).toJS;

    await bridge.start(onLandmarks, onError).toDart;
    _running = true;
  }

  HandFrame? _parseFlatHand(JSArray<JSNumber> jsList) {
    final list = jsList.toDart;
    if (list.length != HandFrame.landmarkCount * 2) return null;
    final pts = <Point<double>>[
      for (var i = 0; i < list.length; i += 2)
        Point<double>(list[i].toDartDouble, list[i + 1].toDartDouble),
    ];
    return HandFrame(pts);
  }

  @override
  Future<void> stop() async {
    _running = false;
    _webcamBridge?.stop();
    if (!_handsController.isClosed) {
      _handsController.add(const []);
    }
  }

  Future<void> dispose() async {
    await stop();
    await _handsController.close();
  }
}
