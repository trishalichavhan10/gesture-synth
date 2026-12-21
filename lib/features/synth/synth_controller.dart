import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../audio/chords.dart';
import '../audio/presets.dart';
import '../audio/scales.dart';
import '../audio/synth_engine.dart';
import '../audio/waveforms.dart';
import '../gestures/hand_role_assigner.dart';
import '../gestures/synth_params.dart';
import '../gestures/two_hand_mapper.dart';
import '../tracking/hand_frame.dart';
import '../tracking/hand_tracker.dart';
import '../tracking/hands_frame.dart';
import '../tracking/mediapipe_tracker.dart';
import '../tracking/touch_tracker.dart';
import '../tracking/web_hand_tracker.dart';
import 'synth_state.dart';

final touchTrackerProvider = Provider<TouchTracker>((ref) {
  final tracker = TouchTracker();
  ref.onDispose(tracker.dispose);
  return tracker;
});

final mediaPipeTrackerProvider = Provider<MediaPipeTracker>((ref) {
  return MediaPipeTracker();
});

final webHandTrackerProvider = Provider<WebHandTracker>((ref) {
  final tracker = WebHandTracker();
  ref.onDispose(tracker.dispose);
  return tracker;
});

final synthEngineProvider = Provider<SynthEngine>((ref) {
  final engine = SynthEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final synthControllerProvider = NotifierProvider<SynthController, SynthState>(
  SynthController.new,
);

class SynthController extends Notifier<SynthState> {
  static const Duration _tickInterval = Duration(milliseconds: 16);

  late TwoHandMapper _twoHandMapper;
  late HandRoleAssigner _roleAssigner;
  StreamSubscription<dynamic>? _frameSub;
  Timer? _tickTimer;
  List<HandFrame> _lastRawHands = const [];
  HandTracker? _activeTracker;

  // Dual-hand touch test state (left half = chord hand, right half = melody hand).
  HandFrame? _touchLeftHand;
  HandFrame? _touchRightHand;
  int? _touchChordDegree;
  double? _touchMelodyX;
  double? _touchBrightness;
  double? _touchVibrato;
  double _wavePhase = 0.0;

  @override
  SynthState build() {
    _twoHandMapper = TwoHandMapper();
    _roleAssigner = HandRoleAssigner();
    ref.onDispose(_cancelLoops);
    return const SynthState(
      inputMode: kIsWeb ? InputMode.webcam : InputMode.touch,
    );
  }

  Future<void> start() async {
    if (state.isRunning) return;
    final engine = ref.read(synthEngineProvider);

    try {
      await engine.init(
        waveform: state.waveform,
        preset: state.preset,
      );
      _twoHandMapper.key = state.musicalKey;
      _twoHandMapper.preset = state.preset;
      _twoHandMapper.reset();
      _roleAssigner.reset();
      _clearHands();

      var mode = state.inputMode;
      var permissionDenied = false;
      String? fallbackError;

      if (mode == InputMode.camera) {
        if (kIsWeb) {
          mode = InputMode.touch;
          fallbackError = 'Camera mode is Android only. Use Webcam on browser.';
        } else {
          final granted = await _ensureCameraPermission();
          if (!granted.ok) {
            mode = InputMode.touch;
            permissionDenied = true;
            fallbackError = granted.message;
          }
        }
      } else if (mode == InputMode.webcam && !kIsWeb) {
        mode = InputMode.touch;
        fallbackError = 'Webcam mode is web only. Use Camera on Android.';
      }

      if (mode == InputMode.webcam) {
        try {
          await _attachAndStartTracker(ref.read(webHandTrackerProvider));
        } catch (e) {
          mode = InputMode.touch;
          fallbackError = 'Webcam failed: $e. Falling back to touch.';
          await _attachAndStartTracker(ref.read(touchTrackerProvider));
        }
      } else if (mode == InputMode.camera) {
        try {
          await _attachAndStartTracker(ref.read(mediaPipeTrackerProvider));
        } catch (e) {
          mode = InputMode.touch;
          fallbackError = 'Camera tracker failed: $e. Falling back to touch.';
          await _attachAndStartTracker(ref.read(touchTrackerProvider));
        }
      } else {
        await _attachAndStartTracker(ref.read(touchTrackerProvider));
      }

      _tickTimer = Timer.periodic(_tickInterval, (_) => _onTick(engine));
      state = state.copyWith(
        isRunning: true,
        inputMode: mode,
        cameraPermissionDenied: permissionDenied,
        errorMessage: fallbackError,
        clearError: fallbackError == null,
      );
    } catch (e) {
      await _stopInternal();
      state = state.copyWith(
        isRunning: false,
        errorMessage: 'Audio start failed: $e',
      );
    }
  }

  Future<void> stop() async {
    if (!state.isRunning && _tickTimer == null && _frameSub == null) return;
    await _stopInternal();
    state = state.copyWith(
      isRunning: false,
      params: const SynthParams.silent(),
      vibratoDepth: 0.0,
      isArpeggio: false,
      fingerCount: 0,
      detectedHandCount: 0,
      clearCurrentFrame: true,
      clearSecondaryFrame: true,
      clearChordHand: true,
      clearMelodyHand: true,
    );
  }

  /// Updates the dual-hand touch test state from normalized pointer coordinates.
  ///
  /// Left half (`x < 0.5`) = chord hand (Y selects degree 1..6; fist mode = 0).
  /// Right half (`x >= 0.5`) = melody hand (X = pitch in key, Y = filter brightness).
  void updateTouchHands({
    Point<double>? leftPalm,
    Point<double>? rightPalm,
  }) {
    if (leftPalm != null) {
      final degree = state.fistMode
          ? 0
          : (1 + (leftPalm.y.clamp(0.0, 0.999) * 6).floor()).clamp(1, 6);
      _touchChordDegree = degree;
      _touchLeftHand = syntheticHandWithFingers(
        leftPalm,
        extendedFingers: degree,
      );
    } else {
      _touchChordDegree = null;
      _touchLeftHand = null;
    }

    if (rightPalm != null) {
      final melodyX = ((rightPalm.x - 0.5) * 2.0).clamp(0.0, 1.0);
      final brightness = (1.0 - rightPalm.y.clamp(0.0, 1.0));
      _touchMelodyX = melodyX;
      _touchBrightness = brightness;
      _touchVibrato = (1.0 - brightness) * 0.6;
      _touchRightHand = syntheticHandWithFingers(
        rightPalm,
        extendedFingers: state.fistMode ? 0 : 2,
        pinchAmount: 1.0 - brightness,
      );
    } else {
      _touchMelodyX = null;
      _touchBrightness = null;
      _touchVibrato = null;
      _touchRightHand = null;
    }
  }

  void clearTouchHands() {
    _touchLeftHand = null;
    _touchRightHand = null;
    _touchChordDegree = null;
    _touchMelodyX = null;
    _touchBrightness = null;
    _touchVibrato = null;
  }

  Future<void> setInputMode(InputMode mode) async {
    if (mode == state.inputMode) return;
    clearTouchHands();
    _roleAssigner.reset();

    if (mode == InputMode.touch) {
      state = state.copyWith(
        inputMode: InputMode.touch,
        cameraPermissionDenied: false,
        detectedHandCount: 0,
        clearError: true,
        clearCurrentFrame: true,
        clearSecondaryFrame: true,
        clearChordHand: true,
        clearMelodyHand: true,
      );
      if (state.isRunning) {
        await _switchActiveTracker(ref.read(touchTrackerProvider));
      }
      return;
    }

    if (mode == InputMode.webcam) {
      if (!kIsWeb) {
        state = state.copyWith(
          inputMode: InputMode.touch,
          cameraPermissionDenied: false,
          errorMessage: 'Webcam mode is web only. Use Camera on Android.',
        );
        return;
      }
      state = state.copyWith(
        inputMode: InputMode.webcam,
        cameraPermissionDenied: false,
        clearError: true,
      );
      if (state.isRunning) {
        try {
          await _switchActiveTracker(ref.read(webHandTrackerProvider));
        } catch (e) {
          await _fallbackToTouch('Webcam failed: $e. Falling back to touch.');
        }
      }
      return;
    }

    if (kIsWeb) {
      state = state.copyWith(
        inputMode: InputMode.touch,
        cameraPermissionDenied: false,
        errorMessage: 'Camera mode is Android only. Use Webcam on browser.',
      );
      return;
    }

    final check = await _ensureCameraPermission();
    if (!check.ok) {
      state = state.copyWith(
        inputMode: InputMode.touch,
        cameraPermissionDenied: true,
        errorMessage: check.message,
      );
      return;
    }

    state = state.copyWith(
      inputMode: InputMode.camera,
      cameraPermissionDenied: false,
      clearError: true,
    );

    if (state.isRunning) {
      try {
        await _switchActiveTracker(ref.read(mediaPipeTrackerProvider));
      } catch (e) {
        await _fallbackToTouch(
          'Camera tracker failed: $e. Falling back to touch.',
        );
      }
    }
  }

  Future<void> openCameraSettings() async {
    await openAppSettings();
  }

  void setMusicalKey(MusicalKey key) {
    _twoHandMapper.key = key;
    final chord = _twoHandMapper.chords.first;
    state = state.copyWith(
      musicalKey: key,
      chordLabel: chord.displayLabel,
    );
  }

  void setPreset(SynthPreset preset) {
    _twoHandMapper.preset = preset;
    state = state.copyWith(
      preset: preset,
      waveform: preset.waveform,
    );
    if (state.isRunning) {
      ref.read(synthEngineProvider).applyPreset(preset);
    }
  }

  void setScale(MusicalScale scale) {
    state = state.copyWith(scale: scale);
  }

  void setWaveform(SynthWaveform waveform) {
    state = state.copyWith(waveform: waveform);
    if (state.isRunning) {
      ref.read(synthEngineProvider).setWaveform(waveform);
    }
  }

  void setFistMode(bool enabled) {
    state = state.copyWith(fistMode: enabled);
    if (enabled && state.inputMode == InputMode.touch && _touchLeftHand != null) {
      _touchChordDegree = 0;
      _touchLeftHand = syntheticHandWithFingers(
        _touchLeftHand!.pts[HandFrame.palmCentreIndex],
        extendedFingers: 0,
      );
    }
  }

  Future<({bool ok, String? message})> _ensureCameraPermission() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      return (ok: true, message: null);
    }
    final msg = status.isPermanentlyDenied
        ? 'Camera permission denied permanently. Open settings to enable it.'
        : 'Camera permission is required for camera mode.';
    return (ok: false, message: msg);
  }

  Future<void> _attachAndStartTracker(HandTracker tracker) async {
    _activeTracker = tracker;

    void onStreamError(Object error) {
      unawaited(
        _fallbackToTouch('Tracking error: $error. Falling back to touch.'),
      );
    }

    if (tracker is WebHandTracker) {
      _frameSub = tracker.rawHandsFrames.listen(
        (hands) => _lastRawHands = hands,
        onError: onStreamError,
      );
    } else if (tracker is MediaPipeTracker) {
      _frameSub = tracker.rawHandsFrames.listen(
        (hands) => _lastRawHands = hands,
        onError: onStreamError,
      );
    } else {
      _frameSub = tracker.frames.listen(
        (frame) => _lastRawHands = frame == null ? const [] : [frame],
        onError: onStreamError,
      );
    }

    try {
      await tracker.start();
    } catch (_) {
      await _frameSub?.cancel();
      _frameSub = null;
      _activeTracker = null;
      rethrow;
    }
  }

  Future<void> _switchActiveTracker(HandTracker nextTracker) async {
    final previous = _activeTracker;
    await _frameSub?.cancel();
    _frameSub = null;
    _lastRawHands = const [];
    _roleAssigner.reset();
    _activeTracker = null;
    if (previous != null) {
      await previous.stop();
    }
    await _attachAndStartTracker(nextTracker);
  }

  Future<void> _fallbackToTouch(String message) async {
    clearTouchHands();
    _roleAssigner.reset();
    state = state.copyWith(
      inputMode: InputMode.touch,
      errorMessage: message,
      cameraPermissionDenied: false,
      detectedHandCount: 0,
      clearCurrentFrame: true,
      clearSecondaryFrame: true,
      clearChordHand: true,
      clearMelodyHand: true,
    );
    if (state.isRunning) {
      await _switchActiveTracker(ref.read(touchTrackerProvider));
    }
  }

  void _onTick(SynthEngine engine) {
    final isTouch = state.inputMode == InputMode.touch;
    final HandsFrame handsFrame;
    int? chordOverride;
    double? melodyXOverride;
    double? brightnessOverride;
    double? vibratoOverride;

    if (isTouch) {
      final tracked = <TrackedHand>[];
      if (_touchLeftHand != null) {
        tracked.add(TrackedHand(frame: _touchLeftHand!, role: HandRole.chord));
        chordOverride = _touchChordDegree;
      }
      if (_touchRightHand != null) {
        tracked.add(
          TrackedHand(frame: _touchRightHand!, role: HandRole.melody),
        );
        melodyXOverride = _touchMelodyX;
        brightnessOverride = _touchBrightness;
        vibratoOverride = _touchVibrato;
      }
      handsFrame = HandsFrame(tracked);
    } else {
      handsFrame = _roleAssigner.assign(_lastRawHands);
    }

    final result = _twoHandMapper.mapHandsFrame(
      handsFrame,
      chordDegreeOverride: chordOverride,
      melodyXOverride: melodyXOverride,
      brightnessOverride: brightnessOverride,
      vibratoOverride: vibratoOverride,
    );

    engine.updateVoices(
      freqs: result.freqs,
      volumes: result.volumes,
      cutoffHz: result.cutoffHz,
    );

    final overallVol = result.overallVolume;
    if (result.gate) {
      _wavePhase = (_wavePhase + 0.14) % (2.0 * pi);
    }

    final chordFrame = handsFrame.chordHand;
    final melodyFrame = handsFrame.melodyHand;

    state = state.copyWith(
      params: SynthParams(
        freq: result.freqs[3],
        noteFreq: result.melodyFreq,
        volume: overallVol,
        openness: result.fingerCount / 6.0,
        vibratoDepth: result.vibratoDepth,
        gate: result.gate,
      ),
      chordLabel: result.chord.displayLabel,
      filterBrightness: result.filterBrightness,
      vibratoDepth: result.vibratoDepth,
      isArpeggio: result.isArpeggio,
      fingerCount: result.fingerCount,
      wavePhase: _wavePhase,
      currentFrame: chordFrame ?? melodyFrame,
      clearCurrentFrame: handsFrame.isEmpty,
      secondaryFrame: chordFrame != null ? melodyFrame : null,
      clearSecondaryFrame: chordFrame == null || melodyFrame == null,
      chordHand: chordFrame,
      clearChordHand: chordFrame == null,
      melodyHand: melodyFrame,
      clearMelodyHand: melodyFrame == null,
      detectedHandCount: handsFrame.count,
    );
  }

  void _clearHands() {
    _lastRawHands = const [];
    clearTouchHands();
  }

  Future<void> _stopInternal() async {
    _cancelLoops();
    _clearHands();
    _roleAssigner.reset();
    final tracker = _activeTracker;
    _activeTracker = null;
    if (tracker != null) {
      await tracker.stop();
    }
    final engine = ref.read(synthEngineProvider);
    await engine.dispose();
  }

  void _cancelLoops() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _frameSub?.cancel();
    _frameSub = null;
  }
}
