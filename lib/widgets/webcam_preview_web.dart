import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';

@JS('gestureSynthWebcam')
external _GestureSynthWebcamViewBridge? get _webcamViewBridge;

extension type _GestureSynthWebcamViewBridge(JSObject _) implements JSObject {
  external void attachVideo(JSObject element);
}

/// Renders the live mirrored webcam `<video>` element behind the hand overlay.
class WebcamPreview extends StatelessWidget {
  const WebcamPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'video',
      onElementCreated: (Object element) {
        _webcamViewBridge?.attachVideo(element as JSObject);
      },
    );
  }
}
