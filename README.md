# Gesture Synth

Play chords and melodies with your hands, using only a webcam. No hardware needed.

**Live app:** https://gesture-synth-847291.web.app

## Features
- Hand tracking with MediaPipe (one or two hands)
- Chords for the chosen key, picked by finger count
- Touch mode for testing without a camera
- Web build and an Android build

## Run locally
    flutter pub get
    flutter run -d chrome --web-port 8080

## Deploy
    flutter build web --release
    firebase deploy --only hosting
