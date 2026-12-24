import AVFoundation
import Foundation
import Photos
import UIKit

final class IosThumbnailEngine {
  private let cache = NSCache<NSString, NSData>()
  private let concurrencyLimit = DispatchSemaphore(value: 3)

  init() {
    cache.totalCostLimit = 16 * 1024 * 1024 // 16 MB
  }

  func getThumbnailData(uriString: String, timeMs: Int, width: Int, height: Int) -> Data? {
    let safeW = max(64, min(640, width))
    let safeH = max(64, min(480, height))
    let bucketSec = max(0, timeMs) / 1000
    let key = "\(uriString)_\(bucketSec)_\(safeW)x\(safeH)" as NSString
    if let cached = cache.object(forKey: key) {
      return cached as Data
    }

    concurrencyLimit.wait()
    defer { concurrencyLimit.signal() }

    if let cached = cache.object(forKey: key) {
      return cached as Data
    }

    let jpeg: Data?
    if uriString.hasPrefix("ph://") {
      jpeg = getPhotosThumbnailData(
        localIdentifier: String(uriString.dropFirst(5)),
        timeMs: timeMs,
        width: safeW,
        height: safeH
      )
    } else if let url = resolveLocalUrl(uriString),
              FileManager.default.fileExists(atPath: url.path) {
      let asset = AVURLAsset(url: url)
      jpeg = generateAssetThumbnail(asset: asset, timeSec: Double(bucketSec), width: safeW, height: safeH)
    } else {
      jpeg = nil
    }

    guard let data = jpeg else { return nil }
    cache.setObject(data as NSData, forKey: key, cost: data.count)
    return data
  }

  private func resolveLocalUrl(_ uriString: String) -> URL? {
    if uriString.hasPrefix("file://") {
      if let url = URL(string: uriString), url.isFileURL {
        return url
      }
      let rawPath = String(uriString.dropFirst(7))
      let decoded = rawPath.removingPercentEncoding ?? rawPath
      return URL(fileURLWithPath: decoded)
    }
    if uriString.hasPrefix("/") {
      return URL(fileURLWithPath: uriString)
    }
    return URL(string: uriString)
  }

  private func getPhotosThumbnailData(
    localIdentifier: String,
    timeMs: Int,
    width: Int,
    height: Int
  ) -> Data? {
    let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
    guard let asset = fetch.firstObject else { return nil }

    if timeMs > 1500 {
      let avOptions = PHVideoRequestOptions()
      avOptions.isNetworkAccessAllowed = false
      avOptions.deliveryMode = .fastFormat
      let semaphore = DispatchSemaphore(value: 0)
      var resolvedAsset: AVAsset?
      PHImageManager.default().requestAVAsset(forVideo: asset, options: avOptions) { avAsset, _, _ in
        resolvedAsset = avAsset
        semaphore.signal()
      }
      _ = semaphore.wait(timeout: .now() + 2.5)
      if let avAsset = resolvedAsset,
         let frame = generateAssetThumbnail(
           asset: avAsset,
           timeSec: Double(max(0, timeMs)) / 1000.0,
           width: width,
           height: height
         ) {
        return frame
      }
    }

    let imgOptions = PHImageRequestOptions()
    imgOptions.isSynchronous = true
    imgOptions.deliveryMode = .highQualityFormat
    imgOptions.isNetworkAccessAllowed = false
    var resultData: Data?
    PHImageManager.default().requestImage(
      for: asset,
      targetSize: CGSize(width: width, height: height),
      contentMode: .aspectFill,
      options: imgOptions
    ) { image, _ in
      resultData = image?.jpegData(compressionQuality: 0.8)
    }
    return resultData
  }

  private func generateAssetThumbnail(asset: AVAsset, timeSec: Double, width: Int, height: Int) -> Data? {
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: width, height: height)
    let tolerance = CMTime(seconds: 0.5, preferredTimescale: 600)
    generator.requestedTimeToleranceBefore = tolerance
    generator.requestedTimeToleranceAfter = tolerance

    let time = CMTime(seconds: max(0, timeSec), preferredTimescale: 600)
    guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else {
      return nil
    }
    return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8)
  }

  func clear() {
    cache.removeAllObjects()
  }
}

/// Pure AVFoundation offline audio RMS silence analyzer mirroring Android's
/// `NativeSilenceAnalyzer`. Lives in this already-registered Swift file so no
/// Xcode project (`project.pbxproj`) edits are required.
final class IosSilenceAnalyzer {
  private let queue = DispatchQueue(label: "com.ohplayer.app.silence", qos: .utility)
  private let lock = NSLock()
  private var activeAnalysisId: String?

  func startAnalysis(
    analysisId: String,
    uriString: String,
    startFromMs: Int,
    audioTrackIndex: Int,
    onBatch: @escaping (String, [[Int]]) -> Void,
    onDone: @escaping (String, Bool) -> Void
  ) {
    lock.lock()
    activeAnalysisId = analysisId
    lock.unlock()

    queue.async { [weak self] in
      guard let self = self else { return }
      var supported = false
      defer {
        if !self.isCancelled(analysisId) {
          onDone(analysisId, supported)
          self.lock.lock()
          if self.activeAnalysisId == analysisId {
            self.activeAnalysisId = nil
          }
          self.lock.unlock()
        }
      }
      if self.isCancelled(analysisId) { return }
      guard let asset = self.resolveAsset(uriString: uriString) else { return }
      let audioTracks = asset.tracks(withMediaType: .audio)
      guard !audioTracks.isEmpty else { return }
      let idx = max(0, min(audioTracks.count - 1, audioTrackIndex - 1))
      let track = audioTracks[idx]

      let rawDurSec = CMTimeGetSeconds(asset.duration)
      let durationMs = (rawDurSec.isFinite && rawDurSec >= 0 && rawDurSec < 86400.0 * 365.0)
        ? Int(rawDurSec * 1000.0)
        : 0
      let safeStartMs = max(0, startFromMs)
      if safeStartMs > 3000 && durationMs > safeStartMs {
        supported = self.scanRange(
          analysisId: analysisId,
          asset: asset,
          track: track,
          startMs: safeStartMs,
          endMs: durationMs,
          onBatch: onBatch
        )
        if supported && !self.isCancelled(analysisId) {
          _ = self.scanRange(
            analysisId: analysisId,
            asset: asset,
            track: track,
            startMs: 0,
            endMs: safeStartMs,
            onBatch: onBatch
          )
        }
      } else {
        supported = self.scanRange(
          analysisId: analysisId,
          asset: asset,
          track: track,
          startMs: 0,
          endMs: max(0, durationMs),
          onBatch: onBatch
        )
      }
    }
  }

  func cancel(analysisId: String?) {
    lock.lock()
    if analysisId == nil || activeAnalysisId == analysisId {
      activeAnalysisId = nil
    }
    lock.unlock()
  }

  func cancelAll() {
    cancel(analysisId: nil)
  }

  private func isCancelled(_ analysisId: String) -> Bool {
    lock.lock()
    let cancelled = (activeAnalysisId != analysisId)
    lock.unlock()
    return cancelled
  }

  private func resolveAsset(uriString: String) -> AVAsset? {
    if uriString.hasPrefix("ph://") {
      let localId = String(uriString.dropFirst(5))
      let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localId], options: nil)
      guard let asset = fetch.firstObject else { return nil }
      let options = PHVideoRequestOptions()
      options.isNetworkAccessAllowed = false
      options.deliveryMode = .highQualityFormat
      let sem = DispatchSemaphore(value: 0)
      var resolved: AVAsset?
      PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
        resolved = avAsset
        sem.signal()
      }
      _ = sem.wait(timeout: .now() + 5.0)
      return resolved
    }
    if uriString.hasPrefix("file://") {
      if let url = URL(string: uriString), url.isFileURL {
        return AVURLAsset(url: url)
      }
      let stripped = String(uriString.dropFirst(7))
      let decoded = stripped.removingPercentEncoding ?? stripped
      return AVURLAsset(url: URL(fileURLWithPath: decoded))
    }
    if uriString.hasPrefix("/") {
      return AVURLAsset(url: URL(fileURLWithPath: uriString))
    }
    if let url = URL(string: uriString) {
      return AVURLAsset(url: url)
    }
    return nil
  }

  private func scanRange(
    analysisId: String,
    asset: AVAsset,
    track: AVAssetTrack,
    startMs: Int,
    endMs: Int,
    onBatch: @escaping (String, [[Int]]) -> Void
  ) -> Bool {
    guard let reader = try? AVAssetReader(asset: asset) else { return false }
    if endMs > startMs {
      let start = CMTime(seconds: Double(startMs) / 1000.0, preferredTimescale: 600)
      let dur = CMTime(seconds: Double(endMs - startMs) / 1000.0, preferredTimescale: 600)
      reader.timeRange = CMTimeRange(start: start, duration: dur)
    }

    let sampleRate = 16000
    let windowMs = 40
    let minSilenceMs = 450
    let leadPadMs = 120
    let trailPadMs = 120
    let windowSamples = max(1, sampleRate * windowMs / 1000)

    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false
    ]
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: outputSettings)
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { return false }
    reader.add(output)
    guard reader.startReading() else { return false }

    var accumSumSq: Double = 0
    var accumSamples = 0
    var windowStartMs = -1

    var calibrated = false
    var calibrationDbs: [Double] = []
    var thresholdDb: Double = -32.0

    var runStartMs = -1
    var runEndMs = -1
    var pendingBatch: [[Int]] = []
    var lastFlushTime = Date().timeIntervalSince1970

    func flushRun() {
      if runStartMs < 0 { return }
      if runEndMs - runStartMs >= minSilenceMs {
        let trimmedStart = runStartMs + leadPadMs
        let trimmedEnd = runEndMs - trailPadMs
        if trimmedEnd - trimmedStart >= 180 {
          pendingBatch.append([trimmedStart, trimmedEnd])
        }
      }
      runStartMs = -1
      runEndMs = -1
    }

    func maybeFlushBatch(force: Bool) {
      if pendingBatch.isEmpty { return }
      let now = Date().timeIntervalSince1970
      if force || pendingBatch.count >= 10 || (now - lastFlushTime) >= 0.3 {
        let copy = pendingBatch
        pendingBatch.removeAll(keepingCapacity: true)
        lastFlushTime = now
        if !self.isCancelled(analysisId) {
          onBatch(analysisId, copy)
        }
      }
    }

    while reader.status == .reading && !isCancelled(analysisId) {
      guard let sampleBuffer = output.copyNextSampleBuffer() else { break }
      let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
      let rawPtsSec = CMTimeGetSeconds(pts)
      guard rawPtsSec.isFinite && rawPtsSec >= 0 && rawPtsSec < 86400.0 * 365.0 else { continue }
      let baseTimeMs = Int(rawPtsSec * 1000.0)
      guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
      var lengthAtOffset = 0
      var totalLength = 0
      var dataPointer: UnsafeMutablePointer<Int8>?
      let status = CMBlockBufferGetDataPointer(
        blockBuffer,
        atOffset: 0,
        lengthAtOffsetOut: &lengthAtOffset,
        totalLengthOut: &totalLength,
        dataPointerOut: &dataPointer
      )
      guard status == kCMBlockBufferNoErr, totalLength >= 2 else { continue }
      let processSamples: (UnsafePointer<Int16>, Int) -> Void = { samples, sampleCount in
        for i in 0..<sampleCount {
          if windowStartMs < 0 {
            windowStartMs = baseTimeMs + (i * 1000 / sampleRate)
          }
          let norm = Double(samples[i]) / 32768.0
          accumSumSq += norm * norm
          accumSamples += 1
          if accumSamples >= windowSamples {
            let rms = sqrt(accumSumSq / Double(accumSamples))
            let db = rms > 1e-6 ? 20.0 * log10(rms) : -90.0
            if !calibrated {
              if db > -80.0 && db.isFinite {
                calibrationDbs.append(db)
              }
              if calibrationDbs.count >= 62 {
                calibrationDbs.sort()
                let floorIdx = Int(Double(calibrationDbs.count - 1) * 0.15)
                let speechIdx = Int(Double(calibrationDbs.count - 1) * 0.85)
                let floorDb = calibrationDbs[floorIdx]
                let speechDb = calibrationDbs[speechIdx]
                if speechDb - floorDb >= 12.0 {
                  thresholdDb = max(-36.0, min(-24.0, floorDb + 7.0))
                  if thresholdDb > speechDb - 8.0 {
                    thresholdDb = max(-38.0, min(-24.0, speechDb - 8.0))
                  }
                }
                calibrated = true
              }
            }
            if db <= thresholdDb {
              if runStartMs < 0 { runStartMs = windowStartMs }
              runEndMs = windowStartMs + windowMs
            } else {
              flushRun()
              maybeFlushBatch(force: false)
            }
            accumSumSq = 0
            accumSamples = 0
            windowStartMs = -1
          }
        }
      }
      if let ptr = dataPointer, lengthAtOffset >= totalLength {
        ptr.withMemoryRebound(to: Int16.self, capacity: totalLength / 2) { samples in
          processSamples(samples, totalLength / 2)
        }
      } else {
        var copy = [UInt8](repeating: 0, count: totalLength)
        let copyStatus = copy.withUnsafeMutableBytes { raw in
          CMBlockBufferCopyDataBytes(
            blockBuffer,
            atOffset: 0,
            dataLength: totalLength,
            destination: raw.baseAddress!
          )
        }
        if copyStatus == kCMBlockBufferNoErr {
          copy.withUnsafeBytes { raw in
            let bound = raw.bindMemory(to: Int16.self)
            if let base = bound.baseAddress {
              processSamples(base, bound.count)
            }
          }
        }
      }
    }

    flushRun()
    maybeFlushBatch(force: true)
    if reader.status == .reading {
      reader.cancelReading()
      return true
    }
    return reader.status != .failed
  }
}

/// Pure AVFoundation offline clip trimmer (`AVAssetExportSession`) and frame
/// extractor (`AVAssetImageGenerator`) for MP4 & animated GIF export on iOS.
final class IosClipExporter {
  private func resolveAsset(uriString: String) -> AVAsset? {
    if uriString.hasPrefix("ph://") {
      let localId = String(uriString.dropFirst(5))
      let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localId], options: nil)
      guard let asset = fetch.firstObject else { return nil }
      let options = PHVideoRequestOptions()
      options.isNetworkAccessAllowed = false
      options.deliveryMode = .highQualityFormat
      let sem = DispatchSemaphore(value: 0)
      var resolved: AVAsset?
      PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
        resolved = avAsset
        sem.signal()
      }
      _ = sem.wait(timeout: .now() + 5.0)
      return resolved
    }
    if uriString.hasPrefix("file://") {
      if let url = URL(string: uriString), url.isFileURL {
        return AVURLAsset(url: url)
      }
      let stripped = String(uriString.dropFirst(7))
      let decoded = stripped.removingPercentEncoding ?? stripped
      return AVURLAsset(url: URL(fileURLWithPath: decoded))
    }
    if uriString.hasPrefix("/") {
      return AVURLAsset(url: URL(fileURLWithPath: uriString))
    }
    return URL(string: uriString).map { AVURLAsset(url: $0) }
  }

  func trimVideoClip(
    uriString: String,
    startMs: Int,
    endMs: Int,
    outputPath: String,
    completion: @escaping (String?) -> Void
  ) {
    guard endMs > startMs, !outputPath.isEmpty else {
      completion(nil)
      return
    }
    guard let asset = resolveAsset(uriString: uriString) else {
      completion(nil)
      return
    }
    let outUrl = URL(fileURLWithPath: outputPath)
    let fm = FileManager.default
    try? fm.removeItem(at: outUrl)

    let start = CMTime(seconds: Double(max(0, startMs)) / 1000.0, preferredTimescale: 600)
    let duration = CMTime(seconds: Double(endMs - max(0, startMs)) / 1000.0, preferredTimescale: 600)
    let range = CMTimeRange(start: start, duration: duration)

    func runExport(preset: String, fallbackPreset: String?) {
      guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
        if let fb = fallbackPreset {
          runExport(preset: fb, fallbackPreset: nil)
        } else {
          completion(nil)
        }
        return
      }
      guard session.supportedFileTypes.contains(.mp4) else {
        if let fb = fallbackPreset {
          runExport(preset: fb, fallbackPreset: nil)
        } else {
          completion(nil)
        }
        return
      }
      session.outputURL = outUrl
      session.outputFileType = .mp4
      session.timeRange = range
      session.shouldOptimizeForNetworkUse = true
      session.exportAsynchronously {
        if session.status == .completed && fm.fileExists(atPath: outUrl.path) {
          completion(outUrl.path)
        } else if let fb = fallbackPreset {
          try? fm.removeItem(at: outUrl)
          runExport(preset: fb, fallbackPreset: nil)
        } else {
          try? fm.removeItem(at: outUrl)
          completion(nil)
        }
      }
    }

    runExport(preset: AVAssetExportPresetPassthrough, fallbackPreset: AVAssetExportPresetHighestQuality)
  }

  func extractAudioTrack(
    uriString: String,
    outputFileName: String,
    completion: @escaping (String?) -> Void
  ) {
    guard let asset = resolveAsset(uriString: uriString),
          !asset.tracks(withMediaType: .audio).isEmpty else {
      completion(nil)
      return
    }
    let rawName = outputFileName
      .replacingOccurrences(of: "\\", with: "/")
      .components(separatedBy: "/")
      .last?
      .replacingOccurrences(of: "..", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let baseName = rawName.isEmpty ? "extracted_audio.m4a" : rawName
    let safeName = baseName.lowercased().hasSuffix(".m4a")
      ? baseName
      : "\((baseName as NSString).deletingPathExtension).m4a"

    let fm = FileManager.default
    guard let docsUrl = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
      completion(nil)
      return
    }
    let ohDir = docsUrl.appendingPathComponent("OH Player", isDirectory: true)
    try? fm.createDirectory(at: ohDir, withIntermediateDirectories: true)

    var outUrl = ohDir.appendingPathComponent(safeName)
    let stem = (safeName as NSString).deletingPathExtension
    var counter = 1
    while fm.fileExists(atPath: outUrl.path) && counter < 100 {
      outUrl = ohDir.appendingPathComponent("\(stem) (\(counter)).m4a")
      counter += 1
    }

    guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A),
          session.supportedFileTypes.contains(.m4a) else {
      completion(nil)
      return
    }
    session.outputURL = outUrl
    session.outputFileType = .m4a
    session.exportAsynchronously {
      if session.status == .completed && fm.fileExists(atPath: outUrl.path) {
        completion(outUrl.path)
      } else {
        try? fm.removeItem(at: outUrl)
        completion(nil)
      }
    }
  }

  func extractClipFrames(
    uriString: String,
    startMs: Int,
    endMs: Int,
    fps: Int,
    maxWidth: Int
  ) -> [Data] {
    guard endMs > startMs, let asset = resolveAsset(uriString: uriString) else {
      return []
    }
    let safeFps = max(1, min(15, fps))
    let safeMaxW = max(120, min(640, maxWidth))
    let stepMs = max(66, Int(round(1000.0 / Double(safeFps))))

    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: safeMaxW, height: safeMaxW)
    let tol = CMTime(seconds: 0.15, preferredTimescale: 600)
    generator.requestedTimeToleranceBefore = tol
    generator.requestedTimeToleranceAfter = tol

    var frames: [Data] = []
    var tMs = max(0, startMs)
    let maxFrames = max(1, min(96, (endMs - tMs) / stepMs))
    var count = 0
    while tMs <= endMs && count < maxFrames {
      autoreleasepool {
        let time = CMTime(seconds: Double(tMs) / 1000.0, preferredTimescale: 600)
        if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil),
           let data = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.75) {
          frames.append(data)
        }
      }
      tMs += stepMs
      count += 1
    }
    return frames
  }
}
