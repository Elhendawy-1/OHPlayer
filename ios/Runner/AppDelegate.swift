import AVFoundation
import AVKit
import Flutter
import MediaPlayer
import Photos
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterStreamHandler, PHPhotoLibraryChangeObserver {
  private let methodChannelName = "com.ohplayer.app/platform"
  private let eventChannelName = "com.ohplayer.app/events"
  private var eventSink: FlutterEventSink?
  private var initialExternalUri: String?
  private var isSecureScreenEnabled = false
  private var isForceSdrEnabled = false
  private var isKidsLockActive = false
  private var lockedOutputVolume: Float = 0.5
  private var volumeObservation: NSKeyValueObservation?
  private var hiddenVolumeView: MPVolumeView?
  private var isRestoringKidsLockVolume = false
  private var channelsConfigured = false
  private weak var activeSceneWindow: UIWindow?
  private var privacyOverlay: UIVisualEffectView?
  private var secureField: UITextField?
  private weak var securedWindow: UIWindow?
  private var isPhotoObserverRegistered = false
  private let mediaScanner = IosMediaScanner()
  private let thumbnailEngine = IosThumbnailEngine()
  private let silenceAnalyzer = IosSilenceAnalyzer()
  private let clipExporter = IosClipExporter()
  private let ioQueue = DispatchQueue(label: "com.ohplayer.app.io", qos: .userInitiated, attributes: .concurrent)

  deinit {
    silenceAnalyzer.cancelAll()
    volumeObservation?.invalidate()
    volumeObservation = nil
    if isPhotoObserverRegistered {
      PHPhotoLibrary.shared().unregisterChangeObserver(self)
      isPhotoObserverRegistered = false
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    configureAudioSession()
    configureRemoteCommands()
    observeScreenCapture()
    cleanupStaleOpenInFiles()
    registerPhotoLibraryObserverIfAuthorized()

    if let controller = window?.rootViewController as? FlutterViewController {
      configureChannels(for: controller)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func configureChannels(for controller: FlutterViewController) {
    guard !channelsConfigured else { return }
    channelsConfigured = true

    let methodChannel = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: controller.binaryMessenger
    )
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call: call, result: result)
    }

    let eventChannel = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: controller.binaryMessenger
    )
    eventChannel.setStreamHandler(self)
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    if let pending = initialExternalUri {
      initialExternalUri = nil
      events(["type": "externalUri", "uri": pending])
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  // MARK: - MethodChannel

  private func handleMethodCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "getDeviceCapabilities":
      result(readDeviceCapabilities())
    case "setSecureScreen":
      isSecureScreenEnabled = args?["enabled"] as? Bool ?? false
      updateSecureLayer()
      updatePrivacyOverlay()
      result(nil)
    case "setKidsLock":
      let enabled = args?["enabled"] as? Bool ?? false
      setKidsLock(enabled: enabled)
      result(nil)
    case "getAudioOutputName":
      let portName = AVAudioSession.sharedInstance().currentRoute.outputs.first?.portName
      result((portName?.isEmpty == false) ? portName! : "Speaker")
    case "setHdrMode":
      // libmpv applies tone-mapping properties directly; track state for symmetry.
      isForceSdrEnabled = args?["forceSdr"] as? Bool ?? false
      result(nil)
    case "enterPip":
      // libmpv renders via Metal/OpenGL texture; gracefully use in-app mini-player + BG audio.
      result(["supported": false, "fallback": "in_app_mini_player"])
    case "setAutoPip":
      result(nil)
    case "startBackgroundAudio", "updateNowPlaying":
      let title = args?["title"] as? String ?? "OH Player"
      let isPlaying = args?["isPlaying"] as? Bool ?? true
      let positionMs = args?["positionMs"] as? Int ?? 0
      let durationMs = args?["durationMs"] as? Int ?? 0
      try? AVAudioSession.sharedInstance().setActive(true)
      updateNowPlaying(title: title, isPlaying: isPlaying, positionMs: positionMs, durationMs: durationMs)
      result(nil)
    case "stopBackgroundAudio":
      MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
      result(nil)
    case "getInitialExternalUri":
      result(initialExternalUri)
      initialExternalUri = nil
    case "resolveUriDisplayName":
      let rawUri = args?["uri"] as? String ?? ""
      if rawUri.isEmpty {
        result(nil)
      } else if rawUri.hasPrefix("ph://") {
        let localId = String(rawUri.dropFirst(5))
        ioQueue.async {
          let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localId], options: nil)
          var filename: String?
          if let asset = fetch.firstObject {
            filename = PHAssetResource.assetResources(for: asset).first?.originalFilename
          }
          DispatchQueue.main.async {
            result((filename?.isEmpty == false) ? filename : nil)
          }
        }
      } else if let url = URL(string: rawUri) ?? Optional(URL(fileURLWithPath: rawUri)) {
        let last = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
        result(last.isEmpty ? nil : last)
      } else {
        result(nil)
      }
    case "getIosDocumentsDirectory":
      let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        .first?.standardizedFileURL.resolvingSymlinksInPath()
      result(docs?.path)
    case "getIosPhotosSizes":
      let ids = args?["ids"] as? [String] ?? []
      ioQueue.async { [weak self] in
        let sizes = self?.mediaScanner.getIosPhotosSizes(assetIds: ids) ?? [:]
        DispatchQueue.main.async { result(sizes) }
      }
    case "getTargetFolders":
      ioQueue.async { [weak self] in
        let folders = self?.mediaScanner.getTargetFolders() ?? []
        DispatchQueue.main.async { result(folders) }
      }
    case "createVideoFolder":
      let parentPath = args?["parentPath"] as? String ?? ""
      let folderName = args?["folderName"] as? String ?? ""
      ioQueue.async { [weak self] in
        let created = self?.mediaScanner.createVideoFolder(parentPath: parentPath, folderName: folderName)
        DispatchQueue.main.async { result(created) }
      }
    case "moveVideos":
      let items = args?["items"] as? [[String: Any]] ?? []
      let targetDirPath = args?["targetDirPath"] as? String ?? ""
      ioQueue.async { [weak self] in
        let outcome = self?.mediaScanner.moveVideos(items: items, targetDirPath: targetDirPath) ?? [:]
        DispatchQueue.main.async { result(outcome) }
      }
    case "deleteVideos":
      let items = args?["items"] as? [[String: Any]] ?? []
      ioQueue.async { [weak self] in
        guard let self = self else {
          DispatchQueue.main.async { result(["succeededCount": 0, "failedCount": items.count, "deletedUris": []]) }
          return
        }
        self.mediaScanner.deleteVideos(items: items) { outcome in
          DispatchQueue.main.async { result(outcome) }
        }
      }
    case "scanLocalVideos":
      registerPhotoLibraryObserverIfAuthorized()
      ioQueue.async { [weak self] in
        let list = self?.mediaScanner.scanLocalVideos() ?? []
        DispatchQueue.main.async { result(list) }
      }
    case "scanLocalAudio":
      ioQueue.async { [weak self] in
        let list = self?.mediaScanner.scanLocalAudio() ?? []
        DispatchQueue.main.async { result(list) }
      }
    case "findSidecarSubtitle":
      let title = args?["title"] as? String ?? ""
      ioQueue.async { [weak self] in
        let sub = self?.mediaScanner.findSidecarSubtitle(videoTitleOrFileName: title)
        DispatchQueue.main.async { result(sub) }
      }
    case "getVideoThumbnail":
      let uri = args?["uri"] as? String ?? ""
      let timeMs = args?["timeMs"] as? Int ?? 1000
      let width = args?["width"] as? Int ?? 480
      let height = args?["height"] as? Int ?? 270
      ioQueue.async { [weak self] in
        let data = self?.thumbnailEngine.getThumbnailData(
          uriString: uri,
          timeMs: timeMs,
          width: width,
          height: height
        )
        DispatchQueue.main.async {
          result(data.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    case "startSilenceAnalysis":
      let analysisId = args?["analysisId"] as? String ?? ""
      let uri = args?["uri"] as? String ?? ""
      let startFromMs = args?["startFromMs"] as? Int ?? 0
      let audioTrackIndex = args?["audioTrackIndex"] as? Int ?? 1
      if !analysisId.isEmpty && !uri.isEmpty {
        silenceAnalyzer.startAnalysis(
          analysisId: analysisId,
          uriString: uri,
          startFromMs: startFromMs,
          audioTrackIndex: audioTrackIndex,
          onBatch: { [weak self] id, batch in
            DispatchQueue.main.async {
              self?.eventSink?([
                "type": "silenceIntervals",
                "analysisId": id,
                "intervals": batch
              ])
            }
          },
          onDone: { [weak self] id, supported in
            DispatchQueue.main.async {
              self?.eventSink?([
                "type": "silenceAnalysisDone",
                "analysisId": id,
                "supported": supported
              ])
            }
          }
        )
      }
      result(nil)
    case "cancelSilenceAnalysis":
      let analysisId = args?["analysisId"] as? String
      silenceAnalyzer.cancel(analysisId: analysisId)
      result(nil)
    case "trimVideoClip":
      let uri = args?["uri"] as? String ?? ""
      let startMs = args?["startMs"] as? Int ?? 0
      let endMs = args?["endMs"] as? Int ?? 0
      let outputPath = args?["outputPath"] as? String ?? ""
      ioQueue.async { [weak self] in
        self?.clipExporter.trimVideoClip(
          uriString: uri,
          startMs: startMs,
          endMs: endMs,
          outputPath: outputPath
        ) { outPath in
          DispatchQueue.main.async { result(outPath) }
        }
      }
    case "extractClipFrames":
      let uri = args?["uri"] as? String ?? ""
      let startMs = args?["startMs"] as? Int ?? 0
      let endMs = args?["endMs"] as? Int ?? 0
      let fps = args?["fps"] as? Int ?? 8
      let maxWidth = args?["maxWidth"] as? Int ?? 360
      ioQueue.async { [weak self] in
        let frames = self?.clipExporter.extractClipFrames(
          uriString: uri,
          startMs: startMs,
          endMs: endMs,
          fps: fps,
          maxWidth: maxWidth
        ) ?? []
        DispatchQueue.main.async {
          result(frames.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    case "readUriBytes":
      let rawUri = args?["uri"] as? String ?? ""
      ioQueue.async { [weak self] in
        let data = self?.readSafeUriBytes(rawUri: rawUri)
        DispatchQueue.main.async {
          result(data.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Capabilities

  private func readDeviceCapabilities() -> [String: Any] {
    let screen = UIScreen.main
    let refreshRate = screen.maximumFramesPerSecond
    let supportsHdr: Bool
    if #available(iOS 16.0, *) {
      supportsHdr = screen.potentialEDRHeadroom > 1.0
    } else {
      supportsHdr = false
    }
    let supportsPip = false
    let device = UIDevice.current
    return [
      "refreshRateHz": refreshRate,
      "widthPx": Int(screen.nativeBounds.width),
      "heightPx": Int(screen.nativeBounds.height),
      "supportsHdr": supportsHdr,
      "supportsHdr10Plus": false,
      "supportsPip": supportsPip,
      "isFlagship": refreshRate >= 120 || supportsHdr,
      "hasStylus": false,
      "osLabel": "iOS \(device.systemVersion)",
      "platformName": "ios",
      "manufacturer": "Apple",
      "deviceModel": device.model,
      "audioEngineLabel": "libmpv + FFmpeg"
    ]
  }

  // MARK: - AVAudioSession & Lock Screen Controls

  private func configureAudioSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(
      .playback,
      mode: .moviePlayback,
      options: [.allowAirPlay, .allowBluetoothA2DP]
    )
    try? session.setActive(true)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleRouteChange(_:)),
      name: AVAudioSession.routeChangeNotification,
      object: nil
    )
  }

  @objc private func handleRouteChange(_ notification: Notification) {
    guard let userInfo = notification.userInfo,
          let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
          let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue),
          reason == .oldDeviceUnavailable else {
      return
    }
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(["type": "remoteCommand", "command": "pause"])
    }
  }

  private func configureRemoteCommands() {
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.addTarget { [weak self] _ in
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?(["type": "remoteCommand", "command": "play"])
      }
      return .success
    }
    center.pauseCommand.addTarget { [weak self] _ in
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?(["type": "remoteCommand", "command": "pause"])
      }
      return .success
    }
    center.skipForwardCommand.addTarget { [weak self] _ in
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?(["type": "remoteCommand", "command": "skipForward"])
      }
      return .success
    }
    center.skipBackwardCommand.addTarget { [weak self] _ in
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?(["type": "remoteCommand", "command": "skipBackward"])
      }
      return .success
    }
    center.changePlaybackPositionCommand.addTarget { [weak self] event in
      guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
        return .commandFailed
      }
      let posMs = Int(posEvent.positionTime * 1000)
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?([
          "type": "remoteCommand",
          "command": "seekTo",
          "positionMs": posMs
        ])
      }
      return .success
    }
  }

  private func updateNowPlaying(title: String, isPlaying: Bool, positionMs: Int, durationMs: Int) {
    var info = [String: Any]()
    info[MPMediaItemPropertyTitle] = title
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(positionMs) / 1000.0
    info[MPMediaItemPropertyPlaybackDuration] = Double(durationMs) / 1000.0
    info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  // MARK: - Privacy Curtain (Vault & Screen Capture)

  func registerSceneWindow(_ window: UIWindow?) {
    activeSceneWindow = window
    updateSecureLayer(preferredWindow: window)
    updatePrivacyOverlay(preferredWindow: window)
  }

  private func updateSecureLayer(preferredWindow: UIWindow? = nil) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      guard let targetWindow = self.activeKeyWindow(preferred: preferredWindow) else { return }
      if self.isSecureScreenEnabled {
        if self.secureField == nil || self.securedWindow !== targetWindow {
          guard let superlayer = targetWindow.layer.superlayer else { return }
          let field = UITextField()
          field.isUserInteractionEnabled = false
          field.isSecureTextEntry = true
          field.frame = .zero
          targetWindow.addSubview(field)
          field.layoutIfNeeded()
          let secureSublayer = field.subviews.first?.layer ?? field.layer.sublayers?.first
          if let secureSublayer = secureSublayer,
             secureSublayer !== targetWindow.layer,
             field.layer !== targetWindow.layer {
            superlayer.addSublayer(field.layer)
            secureSublayer.addSublayer(targetWindow.layer)
            self.secureField = field
            self.securedWindow = targetWindow
          } else {
            field.removeFromSuperview()
            return
          }
        }
        self.secureField?.isSecureTextEntry = true
      } else {
        self.secureField?.isSecureTextEntry = false
      }
    }
  }

  private func activeKeyWindow(preferred: UIWindow? = nil) -> UIWindow? {
    if let preferred = preferred { return preferred }
    if let sceneWin = activeSceneWindow { return sceneWin }
    let sceneWindows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    if let key = sceneWindows.first(where: { $0.isKeyWindow }) {
      return key
    }
    if let first = sceneWindows.first {
      return first
    }
    return window
  }

  private func isAnyScreenCaptured(window: UIWindow?) -> Bool {
    if window?.windowScene?.screen.isCaptured == true {
      return true
    }
    return UIScreen.main.isCaptured
  }

  func handleSceneWillResignActive(window: UIWindow?) {
    if isSecureScreenEnabled {
      DispatchQueue.main.async { [weak self] in
        self?.showPrivacyOverlay(in: window)
      }
    }
  }

  func handleSceneDidBecomeActive(window: UIWindow?) {
    updatePrivacyOverlay(preferredWindow: window)
  }

  private func observeScreenCapture() {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleScreenCaptureChanged),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleUserDidTakeScreenshot),
      name: UIApplication.userDidTakeScreenshotNotification,
      object: nil
    )
  }

  @objc private func handleScreenCaptureChanged() {
    updatePrivacyOverlay()
  }

  @objc private func handleUserDidTakeScreenshot() {
    guard isSecureScreenEnabled else { return }
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.showPrivacyOverlay()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
        self?.updatePrivacyOverlay()
      }
    }
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    super.applicationWillResignActive(application)
    handleSceneWillResignActive(window: activeKeyWindow())
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    handleSceneDidBecomeActive(window: activeKeyWindow())
  }

  private func updatePrivacyOverlay(preferredWindow: UIWindow? = nil) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      let targetWindow = self.activeKeyWindow(preferred: preferredWindow)
      if self.isSecureScreenEnabled && self.isAnyScreenCaptured(window: targetWindow) {
        self.showPrivacyOverlay(in: targetWindow)
      } else {
        self.hidePrivacyOverlay()
      }
    }
  }

  private func showPrivacyOverlay(in preferredWindow: UIWindow? = nil) {
    guard let keyWindow = activeKeyWindow(preferred: preferredWindow) else { return }
    if let existing = privacyOverlay {
      existing.frame = keyWindow.bounds
      if existing.superview !== keyWindow {
        keyWindow.addSubview(existing)
      }
      return
    }
    let blur = UIBlurEffect(style: .systemUltraThinMaterialDark)
    let view = UIVisualEffectView(effect: blur)
    view.frame = keyWindow.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    if let symbol = UIImage(systemName: "lock.shield.fill") {
      let iconView = UIImageView(image: symbol)
      iconView.tintColor = .white
      iconView.contentMode = .scaleAspectFit
      iconView.translatesAutoresizingMaskIntoConstraints = false
      view.contentView.addSubview(iconView)
      NSLayoutConstraint.activate([
        iconView.centerXAnchor.constraint(equalTo: view.contentView.centerXAnchor),
        iconView.centerYAnchor.constraint(equalTo: view.contentView.centerYAnchor),
        iconView.widthAnchor.constraint(equalToConstant: 56),
        iconView.heightAnchor.constraint(equalToConstant: 56)
      ])
    }
    keyWindow.addSubview(view)
    privacyOverlay = view
  }

  private func hidePrivacyOverlay() {
    privacyOverlay?.removeFromSuperview()
    privacyOverlay = nil
  }

  // MARK: - Kids Lock Volume Clamp

  private func setKidsLock(enabled: Bool) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.isKidsLockActive = enabled
      if enabled {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(true)
        self.lockedOutputVolume = session.outputVolume
        if self.hiddenVolumeView == nil, let keyWindow = self.activeKeyWindow() {
          let volView = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 1, height: 1))
          volView.alpha = 0.001
          keyWindow.addSubview(volView)
          self.hiddenVolumeView = volView
        }
        self.volumeObservation?.invalidate()
        self.volumeObservation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
          guard let self = self,
                self.isKidsLockActive,
                !self.isRestoringKidsLockVolume,
                let newVal = change.newValue,
                abs(newVal - self.lockedOutputVolume) > 0.005 else {
            return
          }
          self.restoreKidsLockVolume()
        }
      } else {
        self.volumeObservation?.invalidate()
        self.volumeObservation = nil
        self.hiddenVolumeView?.removeFromSuperview()
        self.hiddenVolumeView = nil
        self.isRestoringKidsLockVolume = false
      }
    }
  }

  private func restoreKidsLockVolume() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.isKidsLockActive else { return }
      self.isRestoringKidsLockVolume = true
      if let slider = self.hiddenVolumeView?.subviews.compactMap({ $0 as? UISlider }).first {
        slider.setValue(self.lockedOutputVolume, animated: false)
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
        self?.isRestoringKidsLockVolume = false
      }
    }
  }

  // MARK: - Sandboxed URI Read

  private func readSafeUriBytes(rawUri: String) -> Data? {
    guard !rawUri.isEmpty, !rawUri.contains("\0") else { return nil }
    let parsedUrl: URL?
    if rawUri.hasPrefix("file://") {
      if let u = URL(string: rawUri), u.isFileURL {
        parsedUrl = u
      } else {
        let stripped = String(rawUri.dropFirst(7))
        let decoded = stripped.removingPercentEncoding ?? stripped
        parsedUrl = URL(fileURLWithPath: decoded)
      }
    } else if rawUri.hasPrefix("/") {
      parsedUrl = URL(fileURLWithPath: rawUri)
    } else {
      return nil
    }
    guard let url = parsedUrl else { return nil }

    let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
    let fm = FileManager.default
    var allowedRoots: [URL] = [fm.temporaryDirectory.standardizedFileURL.resolvingSymlinksInPath()]
    if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
      allowedRoots.append(docs.standardizedFileURL.resolvingSymlinksInPath())
    }
    let isAllowed = allowedRoots.contains { root in
      canonical.path == root.path || canonical.path.hasPrefix(root.path + "/")
    }
    guard isAllowed else { return nil }

    let maxBytes = 5 * 1024 * 1024
    guard let vals = try? canonical.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
          vals.isRegularFile == true,
          let size = vals.fileSize,
          size >= 0 && size <= maxBytes else {
      return nil
    }
    return try? Data(contentsOf: canonical)
  }

  // MARK: - Files / Open-In Support

  private func registerPhotoLibraryObserverIfAuthorized() {
    guard !isPhotoObserverRegistered else { return }
    let authorized: Bool
    if #available(iOS 14, *) {
      let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
      authorized = (status == .authorized || status == .limited)
    } else {
      authorized = (PHPhotoLibrary.authorizationStatus() == .authorized)
    }
    if authorized {
      PHPhotoLibrary.shared().register(self)
      isPhotoObserverRegistered = true
    }
  }

  func photoLibraryDidChange(_ changeInstance: PHChange) {
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(["type": "mediaChanged"])
    }
  }

  private func cleanupStaleOpenInFiles() {
    ioQueue.async {
      let fm = FileManager.default
      let openInDir = fm.temporaryDirectory.appendingPathComponent("oh_open_in", isDirectory: true)
      guard let urls = try? fm.contentsOfDirectory(
        at: openInDir,
        includingPropertiesForKeys: [.contentModificationDateKey],
        options: [.skipsHiddenFiles]
      ) else { return }
      let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
      var remaining: [(url: URL, date: Date)] = []
      for url in urls {
        let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date.distantPast
        if mod < cutoff {
          try? fm.removeItem(at: url)
        } else {
          remaining.append((url: url, date: mod))
        }
      }
      if remaining.count > 20 {
        remaining.sort { $0.date < $1.date }
        for item in remaining.prefix(remaining.count - 20) {
          try? fm.removeItem(at: item.url)
        }
      }
    }
  }

  private func deliverExternalUri(_ uri: String) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let sink = self.eventSink {
        self.initialExternalUri = nil
        sink(["type": "externalUri", "uri": uri])
      } else {
        self.initialExternalUri = uri
      }
    }
  }

  func handleIncomingUrl(_ url: URL) -> Bool {
    if !url.isFileURL {
      deliverExternalUri(url.absoluteString)
      return true
    }

    let fm = FileManager.default
    let canonicalSource = url.standardizedFileURL.resolvingSymlinksInPath()
    let docsDir = fm.urls(for: .documentDirectory, in: .userDomainMask).first?
      .standardizedFileURL.resolvingSymlinksInPath()
    let isInsideDocs = docsDir.map {
      canonicalSource.path == $0.path || canonicalSource.path.hasPrefix($0.path + "/")
    } ?? false
    if isInsideDocs {
      deliverExternalUri(url.absoluteString)
      return true
    }

    let accessed = url.startAccessingSecurityScopedResource()
    ioQueue.async { [weak self] in
      defer {
        if accessed { url.stopAccessingSecurityScopedResource() }
      }
      var resolvedUri = url.absoluteString
      let openInDir = fm.temporaryDirectory.appendingPathComponent("oh_open_in", isDirectory: true)
      try? fm.createDirectory(at: openInDir, withIntermediateDirectories: true)
      let safeName = url.lastPathComponent.isEmpty ? "video.mp4" : url.lastPathComponent
      let dest = openInDir.appendingPathComponent(safeName)
      if fm.fileExists(atPath: dest.path) {
        try? fm.removeItem(at: dest)
      }
      if (try? fm.copyItem(at: url, to: dest)) != nil {
        resolvedUri = dest.absoluteString
      }
      self?.deliverExternalUri(resolvedUri)
    }
    return true
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    return handleIncomingUrl(url)
  }
}
