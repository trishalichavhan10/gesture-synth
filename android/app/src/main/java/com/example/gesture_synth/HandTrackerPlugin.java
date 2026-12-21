package com.example.gesture_synth;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Matrix;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import androidx.annotation.NonNull;
import androidx.camera.core.CameraSelector;
import androidx.camera.core.ImageAnalysis;
import androidx.camera.core.ImageProxy;
import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.core.content.ContextCompat;
import androidx.lifecycle.LifecycleOwner;
import com.google.common.util.concurrent.ListenableFuture;
import com.google.mediapipe.framework.image.BitmapImageBuilder;
import com.google.mediapipe.framework.image.MPImage;
import com.google.mediapipe.tasks.components.containers.NormalizedLandmark;
import com.google.mediapipe.tasks.core.BaseOptions;
import com.google.mediapipe.tasks.vision.core.RunningMode;
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker;
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Bridge between Flutter (Dart) and CameraX 1.3.4 + MediaPipe Hand Landmarker
 * (tasks-vision 0.10.14).
 *
 * Flutter calls start/stop on "gesture_synth/tracker"; Java streams landmarks
 * back on "gesture_synth/landmarks" as a List<Double> of 42 values
 * (x0,y0,...,x20,y20), or null when no hand is detected.
 */
public class HandTrackerPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler,
        EventChannel.StreamHandler {

    private static final String MODEL_ASSET = "assets/models/hand_landmarker.task";
    private static final String METHOD_CHANNEL = "gesture_synth/tracker";
    private static final String EVENT_CHANNEL = "gesture_synth/landmarks";
    private static final int EXPECTED_LANDMARKS = 21;

    private final Context context;
    private final LifecycleOwner lifecycleOwner;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final Object landmarkerLock = new Object();

    private FlutterAssets flutterAssets;
    private MethodChannel methodChannel;
    private EventChannel eventChannel;
    private EventChannel.EventSink sink;

    private HandLandmarker handLandmarker;
    private ProcessCameraProvider cameraProvider;
    private ExecutorService cameraExecutor;
    private volatile boolean isFrontCamera = true;
    private long lastTimestampMs = 0L;
    private volatile boolean isRunning = false;

    public HandTrackerPlugin(@NonNull Context context, @NonNull LifecycleOwner lifecycleOwner) {
        this.context = context;
        this.lifecycleOwner = lifecycleOwner;
    }

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        flutterAssets = binding.getFlutterAssets();
        methodChannel = new MethodChannel(binding.getBinaryMessenger(), METHOD_CHANNEL);
        methodChannel.setMethodCallHandler(this);
        eventChannel = new EventChannel(binding.getBinaryMessenger(), EVENT_CHANNEL);
        eventChannel.setStreamHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        stopTracking();
        if (methodChannel != null) {
            methodChannel.setMethodCallHandler(null);
            methodChannel = null;
        }
        if (eventChannel != null) {
            eventChannel.setStreamHandler(null);
            eventChannel = null;
        }
        sink = null;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "start":
                startTracking(result);
                break;
            case "stop":
                stopTracking();
                result.success(null);
                break;
            default:
                result.notImplemented();
        }
    }

    private void startTracking(@NonNull MethodChannel.Result result) {
        if (isRunning) {
            result.success(null);
            return;
        }

        if (flutterAssets == null) {
            result.error("not_attached", "Flutter assets are not available.", null);
            return;
        }

        try {
            String modelPath = flutterAssets.getAssetFilePathBySubpath(MODEL_ASSET);
            BaseOptions baseOptions = BaseOptions.builder()
                    .setModelAssetPath(modelPath)
                    .build();

            HandLandmarker.HandLandmarkerOptions options =
                    HandLandmarker.HandLandmarkerOptions.builder()
                            .setBaseOptions(baseOptions)
                            .setRunningMode(RunningMode.LIVE_STREAM)
                            .setNumHands(2)
                            .setResultListener(this::handleResult)
                            .setErrorListener(this::handleError)
                            .build();

            synchronized (landmarkerLock) {
                handLandmarker = HandLandmarker.createFromOptions(context, options);
                lastTimestampMs = 0L;
            }
            cameraExecutor = Executors.newSingleThreadExecutor();
            isRunning = true;
        } catch (Exception e) {
            stopTracking();
            result.error("mediapipe_init_error", e.getMessage(), null);
            return;
        }

        final AtomicBoolean replied = new AtomicBoolean(false);
        final ListenableFuture<ProcessCameraProvider> cameraProviderFuture =
                ProcessCameraProvider.getInstance(context);

        cameraProviderFuture.addListener(() -> {
            if (!isRunning) {
                if (replied.compareAndSet(false, true)) {
                    result.success(null);
                }
                return;
            }

            try {
                ProcessCameraProvider provider = cameraProviderFuture.get();
                cameraProvider = provider;

                CameraSelector selector;
                if (provider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)) {
                    selector = CameraSelector.DEFAULT_FRONT_CAMERA;
                    isFrontCamera = true;
                } else {
                    selector = CameraSelector.DEFAULT_BACK_CAMERA;
                    isFrontCamera = false;
                }

                ImageAnalysis imageAnalysis = new ImageAnalysis.Builder()
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                        .build();

                imageAnalysis.setAnalyzer(cameraExecutor, this::analyzeImage);

                provider.unbindAll();
                provider.bindToLifecycle(lifecycleOwner, selector, imageAnalysis);

                if (replied.compareAndSet(false, true)) {
                    result.success(null);
                }
            } catch (Exception e) {
                stopTracking();
                if (replied.compareAndSet(false, true)) {
                    result.error("camera_start_error", e.getMessage(), null);
                }
            }
        }, ContextCompat.getMainExecutor(context));
    }

    private void analyzeImage(@NonNull ImageProxy imageProxy) {
        try {
            if (!isRunning) {
                return;
            }

            Bitmap rawBitmap = imageProxy.toBitmap();
            int rotationDegrees = imageProxy.getImageInfo().getRotationDegrees();
            Bitmap uprightBitmap = transformBitmap(rawBitmap, rotationDegrees, isFrontCamera);
            if (uprightBitmap != rawBitmap) {
                rawBitmap.recycle();
            }

            MPImage mpImage = new BitmapImageBuilder(uprightBitmap).build();

            synchronized (landmarkerLock) {
                if (handLandmarker == null || !isRunning) {
                    return;
                }
                long now = SystemClock.uptimeMillis();
                long timestampMs = Math.max(now, lastTimestampMs + 1L);
                lastTimestampMs = timestampMs;
                handLandmarker.detectAsync(mpImage, timestampMs);
            }
        } catch (Exception e) {
            handleError(new RuntimeException("Frame analysis failed: " + e.getMessage(), e));
        } finally {
            imageProxy.close();
        }
    }

    @NonNull
    private Bitmap transformBitmap(@NonNull Bitmap source, int rotationDegrees, boolean mirror) {
        if (rotationDegrees == 0 && !mirror) {
            return source;
        }
        Matrix matrix = new Matrix();
        matrix.postRotate(rotationDegrees);
        if (mirror) {
            // Mirror horizontally after rotation so palm X right matches the user.
            matrix.postScale(-1f, 1f);
        }
        return Bitmap.createBitmap(
                source,
                0,
                0,
                source.getWidth(),
                source.getHeight(),
                matrix,
                true
        );
    }

    private void handleResult(@NonNull HandLandmarkerResult result, @NonNull MPImage inputImage) {
        if (!isRunning) {
            return;
        }
        List<List<NormalizedLandmark>> allHands = result.landmarks();
        if (allHands == null || allHands.isEmpty()) {
            emitHands(null);
            return;
        }
        List<List<Double>> handsPayload = new ArrayList<>();
        int maxHands = Math.min(2, allHands.size());
        for (int h = 0; h < maxHands; h++) {
            List<NormalizedLandmark> hand = allHands.get(h);
            if (hand.size() < EXPECTED_LANDMARKS) {
                continue;
            }
            List<Double> xy = new ArrayList<>(EXPECTED_LANDMARKS * 2);
            for (int i = 0; i < EXPECTED_LANDMARKS; i++) {
                NormalizedLandmark lm = hand.get(i);
                xy.add((double) lm.x());
                xy.add((double) lm.y());
            }
            handsPayload.add(xy);
        }
        emitHands(handsPayload.isEmpty() ? null : handsPayload);
    }

    private void handleError(@NonNull RuntimeException error) {
        mainHandler.post(() -> {
            if (sink != null) {
                sink.error("mediapipe_error", error.getMessage(), null);
            }
        });
    }

    private void stopTracking() {
        isRunning = false;
        final ProcessCameraProvider provider = cameraProvider;
        cameraProvider = null;
        if (provider != null) {
            if (Looper.myLooper() == Looper.getMainLooper()) {
                provider.unbindAll();
            } else {
                mainHandler.post(provider::unbindAll);
            }
        }
        if (cameraExecutor != null) {
            cameraExecutor.shutdownNow();
            cameraExecutor = null;
        }
        synchronized (landmarkerLock) {
            if (handLandmarker != null) {
                handLandmarker.close();
                handLandmarker = null;
            }
            lastTimestampMs = 0L;
        }
        emitLandmarks(null);
    }

    /** Sends up to 2 hands as List<List<Double>> (each 42 values), or null, on the main thread. */
    void emitHands(List<List<Double>> payload) {
        mainHandler.post(() -> {
            if (sink != null) {
                sink.success(payload);
            }
        });
    }

    /** Sends a single hand (42 floats) as List<Double>, or null, on the main thread. */
    void emitLandmarks(float[] xy) {
        final List<Double> payload;
        if (xy == null) {
            payload = null;
        } else {
            payload = new ArrayList<>(xy.length);
            for (float v : xy) {
                payload.add((double) v);
            }
        }
        mainHandler.post(() -> {
            if (sink != null) {
                sink.success(payload);
            }
        });
    }

    @Override
    public void onListen(Object args, EventChannel.EventSink events) {
        sink = events;
    }

    @Override
    public void onCancel(Object args) {
        sink = null;
    }
}
