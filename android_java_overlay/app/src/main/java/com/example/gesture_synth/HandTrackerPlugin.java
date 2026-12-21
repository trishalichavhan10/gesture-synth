package com.example.gesture_synth;

import android.content.Context;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.ArrayList;
import java.util.List;

/**
 * Bridge between Flutter (Dart) and MediaPipe Hand Landmarker (Java).
 * Flutter calls start/stop; Java streams landmarks back as a List<Double>
 * of 42 values (x0,y0,...,x20,y20), or null when no hand is seen.
 */
public class HandTrackerPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler,
        EventChannel.StreamHandler {

    private final Context context;
    private EventChannel.EventSink sink;

    public HandTrackerPlugin(Context context) { this.context = context; }

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        new MethodChannel(b.getBinaryMessenger(), "gesture_synth/tracker")
                .setMethodCallHandler(this);
        new EventChannel(b.getBinaryMessenger(), "gesture_synth/landmarks")
                .setStreamHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {}

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "start":
                // TODO: create HandLandmarker from assets/models/hand_landmarker.task,
                // open CameraX ImageAnalysis, feed frames to the landmarker.
                result.success(null);
                break;
            case "stop":
                // TODO: close camera and landmarker
                result.success(null);
                break;
            default:
                result.notImplemented();
        }
    }

    /** Call this from the MediaPipe result listener. */
    void emitLandmarks(float[] xy) {
        if (sink == null) return;
        if (xy == null) { sink.success(null); return; }
        List<Double> out = new ArrayList<>();
        for (float v : xy) out.add((double) v);
        sink.success(out);
    }

    @Override public void onListen(Object args, EventChannel.EventSink events) { sink = events; }
    @Override public void onCancel(Object args) { sink = null; }
}
