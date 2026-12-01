# InsidePics ML

[![expo-apple-ml](https://img.shields.io/npm/v/expo-apple-ml.svg?label=expo-apple-ml)](https://www.npmjs.com/package/expo-apple-ml)
[![expo-ml-kit](https://img.shields.io/npm/v/expo-ml-kit.svg?label=expo-ml-kit)](https://www.npmjs.com/package/expo-ml-kit)
[![expo-image-ml-tools](https://img.shields.io/npm/v/expo-image-ml-tools.svg?label=expo-image-ml-tools)](https://www.npmjs.com/package/expo-image-ml-tools)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**On-device ML for Expo and React Native.** Apple Intelligence's on-device
LLM, Apple Vision and Google ML Kit, plus the tools to feed your own models,
as small native modules that share one decoded image. Everything runs on the
phone: no server, no API key, nothing sent over the network.

```ts
import AppleML from 'expo-apple-ml';

if (AppleML.isFoundationModelAvailable()) {
  const reply = await AppleML.generateText(
    'Suggest a title for a photo of a foggy harbour.'
  );
}
```

| Package                                               | What                                                                                                   | Platforms                                 |
| ----------------------------------------------------- | ------------------------------------------------------------------------------------------------------ | ----------------------------------------- |
| [`expo-apple-ml`](packages/expo-apple-ml)             | Apple Foundation Models (on-device LLM), Apple Vision, SpeechAnalyzer                                  | iOS                                       |
| [`expo-ml-kit`](packages/expo-ml-kit)                 | Google ML Kit: text, labels, barcodes, faces, poses, objects, translation, Smart Reply, Gemini Nano, … | Android, iOS (devices, not the simulator) |
| [`expo-image-ml-tools`](packages/expo-image-ml-tools) | Inputs for your own models: tensors, face alignment, sharpness, histograms                             | Android, iOS                              |

## Why

Most React Native ML libraries each take their own image (a URI, a base64
string, a camera frame), decode it again, and stop at the model's output.
Running several models over one photo means paying for that decode each time.
These packages instead:

- **One image, every model.** Decode a photo once into an Expo image handle
  and pass it to Apple Vision, ML Kit and your own model. The pixels stay
  native and never cross into JavaScript.
- **Same results shape on both platforms.** ML Kit's faces come back in Apple
  Vision's `FaceObservation` shape, so one face pipeline handles both
  detectors.
- **Your own models, same inputs on both platforms.** `toTensor`, `warp` and
  friends do the resize, crop, normalization and face alignment natively,
  with the same arithmetic on Android and iOS (checked bit for bit against a
  recorded reference).
- **Apple Intelligence from Expo.** Foundation Models and SpeechAnalyzer,
  availability-gated: on older iOS or unsupported hardware they resolve to
  `null` instead of throwing.
- **Opt-in ML Kit.** A config plugin links only the ML Kit features you list,
  so you don't ship models you don't use.

## Install

```sh
npx expo install expo-apple-ml expo-ml-kit expo-image-ml-tools expo-image-manipulator
```

Install only the packages you need. They are native modules, so they need a
[development build](https://docs.expo.dev/develop/development-builds/introduction/)
and don't run in Expo Go. `expo-ml-kit` also takes a config plugin entry
naming its features; see [its README](packages/expo-ml-kit#install).

Requirements: Expo SDK 57; iOS 16.4+ (Foundation Models and SpeechAnalyzer
need iOS 26 and Apple Intelligence hardware); Android `minSdkVersion` 26
(the ML Kit plugin sets it).

## One image, every model

```ts
import { ImageManipulator } from 'expo-image-manipulator';
import AppleML from 'expo-apple-ml';
import * as MlKit from 'expo-ml-kit';
import { toTensor } from 'expo-image-ml-tools';

// Decode once, upright. Every module below reads the same native pixels.
const photo = await ImageManipulator.manipulate(uri).renderAsync();
try {
  const lines = await AppleML.recognizeText(photo); // Apple Vision OCR
  const faces = await MlKit.detectFaces(photo); // Google ML Kit, in Vision's face shape
  const input = await toTensor(photo, {
    width: 224,
    height: 224,
    mean: [0.485, 0.456, 0.406],
    std: [0.229, 0.224, 0.225],
  }); // Float32Array, NCHW, ready for your own model

  const text = lines.map((line) => line.candidates[0]?.string).join(' ');
  const caption = await AppleML.generateText(
    `Write a one-line caption for a photo with ${faces.length} people and the text "${text}".`
  ); // null where Apple Intelligence is unavailable
} finally {
  photo.release();
}
```

Each package's README has its full API: [`expo-apple-ml`](packages/expo-apple-ml),
[`expo-ml-kit`](packages/expo-ml-kit),
[`expo-image-ml-tools`](packages/expo-image-ml-tools).

## Tested on real devices

Simulators can't run ML Kit or the Neural Engine, so every pull request that
touches native code runs each package's XCTests on a physical iPhone and its
instrumented tests on an Android emulator, against shared photo fixtures with
recorded expected results. A release can't publish without those passing.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Status

All three packages are 0.x: the API may still change between minor versions,
and breaking changes are marked in the commit history.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) covers the gates, device test runs and
releases.

## Licence

MIT © INSP LLC, except `fixtures/`, whose files keep their own licences (see
[`fixtures/FIXTURES.md`](fixtures/FIXTURES.md)).
