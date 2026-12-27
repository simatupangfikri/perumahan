import Flutter
import UIKit
import UniformTypeIdentifiers
import UserNotifications

class LinkSceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    let url = connectionOptions.userActivities.compactMap { $0.webpageURL }.first
    (UIApplication.shared.delegate as? AppDelegate)?.receiveLink(url)
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    super.scene(scene, continue: userActivity)
    (UIApplication.shared.delegate as? AppDelegate)?.receiveLink(userActivity.webpageURL)
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var linkChannel: FlutterMethodChannel?
  private var pendingLink: String?
  private var listening = false

  func receiveLink(_ url: URL?) {
    guard let url = url, url.scheme == "https" else { return }
    if listening {
      linkChannel?.invokeMethod("open", arguments: url.absoluteString)
    } else {
      pendingLink = url.absoluteString
    }
  }

  private var fileResult: FlutterResult?
  private var exportDir: URL?
  private var registration: FlutterResult?
  private var registrationID = 0

  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    registration?(token)
    registration = nil
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    registration?(nil)
    registration = nil
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    listening = false
    linkChannel = FlutterMethodChannel(name: "perumahan/links",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    linkChannel?.setMethodCallHandler { [weak self] call, reply in
      guard call.method == "take", let self = self else { reply(FlutterMethodNotImplemented); return }
      self.listening = true
      reply(self.pendingLink)
      self.pendingLink = nil
    }
    let documents = FlutterMethodChannel(name: "perumahan/documents",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    documents.setMethodCallHandler { [weak self] call, reply in
      guard let self = self, self.fileResult == nil,
        let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController,
        root.presentedViewController == nil else {
        reply(FlutterError(code: "busy", message: "Pemilih file belum siap.", details: nil))
        return
      }
      let picker: UIDocumentPickerViewController
      if call.method == "saveReceipt", let args = call.arguments as? [String:Any],
        let bytes = args["bytes"] as? FlutterStandardTypedData, let number = args["number"] as? Int {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let prefix = (args["letter"] as? Bool) == true ? "surat" : ((args["part"] as? Bool) == true ? "kuitansi-BAG" : "kuitansi")
        let url = folder.appendingPathComponent("\(prefix)-\(number).pdf")
        do {
          try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
          try bytes.data.write(to: url, options: [.atomic,.completeFileProtection])
          self.exportDir = folder
        } catch {
          try? FileManager.default.removeItem(at: folder)
          reply(FlutterError(code: "document", message: "Gagal menyimpan PDF.", details: nil))
          return
        }
        picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
      } else if call.method == "pickProof" {
        picker = UIDocumentPickerViewController(forOpeningContentTypes: [.jpeg, .png], asCopy: true)
      } else {
        reply(FlutterMethodNotImplemented)
        return
      }
      picker.delegate = self
      self.fileResult = reply
      root.present(picker, animated: true)
    }
    let channel = FlutterMethodChannel(name: "perumahan/notifications",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "registerApple":
        guard self.registration == nil else { result(nil); return }
        self.registration = result
        self.registrationID += 1
        let attempt = self.registrationID
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async {
            guard self.registrationID == attempt, self.registration != nil else { return }
            if granted {
              UIApplication.shared.registerForRemoteNotifications()
            } else {
              self.registration?(nil)
              self.registration = nil
            }
          }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 40) {
          if self.registrationID == attempt {
            self.registration?(nil)
            self.registration = nil
          }
        }
      case "unpair":
        self.registrationID += 1
        self.registration?(nil)
        self.registration = nil
        UIApplication.shared.unregisterForRemoteNotifications()
        center.removeAllDeliveredNotifications()
        result(true)
      case "enable":
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case "show":
        guard let args = call.arguments as? [String: Any],
              let id = args["id"] as? Int,
              let message = args["message"] as? String else { result(false); return }
        let content = UNMutableNotificationContent()
        content.title = "Perumahan"
        content.body = message
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "event-\(id)", content: content, trigger: nil)) { error in
          DispatchQueue.main.async { result(error == nil) }
        }
      case "clear":
        center.removeAllDeliveredNotifications()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter,
      willPresent notification: UNNotification,
      withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }
}

extension AppDelegate: UIDocumentPickerDelegate {
  private func finishDocument(_ value: Any?) {
    let callback = fileResult
    fileResult = nil
    if let folder = exportDir { try? FileManager.default.removeItem(at: folder) }
    exportDir = nil
    callback?(value)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finishDocument(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else { finishDocument(nil); return }
    if exportDir != nil { finishDocument(true); return }
    // The picker supplies a temporary local copy, never a writable source document.
    guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
      size <= 2 * 1024 * 1024, let data = try? Data(contentsOf: url) else {
      finishDocument(FlutterError(code: "document", message: "Periksa file, maksimal 2 MB.", details: nil))
      return
    }
    finishDocument(FlutterStandardTypedData(bytes: data))
  }
}
