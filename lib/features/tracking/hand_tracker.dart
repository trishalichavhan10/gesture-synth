import 'hand_frame.dart';

abstract class HandTracker {
  Stream<HandFrame?> get frames; // null = no hand
  Future<void> start();
  Future<void> stop();
}
