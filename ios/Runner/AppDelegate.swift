import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Anahtar Info.plist'teki GMSApiKey'den, o da git'e girmeyen
    // ios/Flutter/Secrets.xcconfig'deki MAPS_API_KEY'den gelir.
    // Anahtar yoksa da SDK başlatılmalı: başlatılmamış SDK ile harita
    // açılırsa uygulama çöker. Geçersiz anahtarla yalnızca harita gri kalır.
    let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? ""
    GMSServices.provideAPIKey(key.isEmpty ? "MAPS_API_KEY_MISSING" : key)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
