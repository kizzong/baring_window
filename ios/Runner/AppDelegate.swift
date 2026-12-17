import Flutter
import UIKit
import UserNotifications
import AVFoundation
import EventKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // MethodChannel 설정
    let channel = FlutterMethodChannel(
      name: "com.baring/settings",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] (call, result) in
      switch call.method {
      case "openAppSettings":
        if let url = URL(string: UIApplication.openSettingsURLString) {
          DispatchQueue.main.async {
            UIApplication.shared.open(url, completionHandler: { success in
              result(success)
            })
          }
        } else {
          result(false)
        }

      case "checkPermissions":
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let camera = (cameraStatus == .authorized)

        let ekStatus = EKEventStore.authorizationStatus(for: .event)
        let calendar = (ekStatus == .authorized) || {
          if #available(iOS 17.0, *) {
            return ekStatus == .fullAccess
          }
          return false
        }()

        UNUserNotificationCenter.current().getNotificationSettings { settings in
          let notification = (settings.authorizationStatus == .authorized)
          DispatchQueue.main.async {
            result([
              "camera": camera,
              "notification": notification,
              "calendar": calendar
            ])
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
