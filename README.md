# Gesture Synth

Flutter (Dart) app + Java Android code for hand tracking.

## Setup
1. flutter create --org com.example --android-language java .
   (run inside this folder; it fills in android/ ios/ pubspec.yaml)
2. Copy android_java_overlay/app/src/main/java/... into android/app/src/main/java/
   (replace the generated MainActivity.java)
3. Add lines from android_java_overlay/app/build.gradle.snippet to android/app/build.gradle
4. Run commands in pubspec_dependencies.txt
5. Download hand_landmarker.task from the MediaPipe docs into assets/models/
6. Add CAMERA permission to AndroidManifest.xml, minSdkVersion 24
7. flutter run
