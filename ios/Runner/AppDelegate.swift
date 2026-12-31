import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Shows review reminders while the app is open, and tells it of taps.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    FlutterMethodChannel(
      name: "dictionary/scan", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      guard call.method == "read", let path = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let answer = readWords(path)
        DispatchQueue.main.async { result(answer) }
      }
    }
  }
}

/// The words in a picture, each with its left, top, right and bottom edge as
/// parts of the width and height, or an error.
private func readWords(_ path: String) -> Any {
  let request = VNRecognizeTextRequest()
  request.recognitionLevel = .accurate
  request.recognitionLanguages = ["en-US"]
  do {
    try VNImageRequestHandler(url: URL(fileURLWithPath: path), options: [:]).perform([request])
  } catch {
    return FlutterError(code: "unreadable", message: error.localizedDescription, details: nil)
  }
  var words: [[Any]] = []
  for line in request.results ?? [] {
    guard let text = line.topCandidates(1).first else { continue }
    for word in text.string.split(whereSeparator: { $0.isWhitespace }) {
      guard let box = try? text.boundingBox(for: word.startIndex..<word.endIndex)?.boundingBox
      else { continue }
      // Vision measures from the bottom of the picture.
      words.append([String(word), box.minX, 1 - box.maxY, box.maxX, 1 - box.minY])
    }
  }
  return words
}
