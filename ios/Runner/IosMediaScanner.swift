import AVFoundation
import Foundation
import Photos

final class IosMediaScanner {
  private let videoExtensions: Set<String> = [
    "mp4", "mkv", "avi", "mov", "webm", "flv", "ts", "m2ts",
    "mts", "wmv", "3gp", "3g2", "m4v", "vob", "rmvb", "rm",
    "mpg", "mpeg", "ogv", "asf", "divx", "f4v", "hevc"
  ]

  private let audioExtensions: Set<String> = [
    "mp3", "flac", "m4a", "aac", "wav", "ogg", "opus"
  ]

  private let subtitleExtensions: Set<String> = [
    "srt", "vtt", "ass", "ssa"
  ]

  private var documentsDir: URL? {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
      .first?
      .standardizedFileURL
      .resolvingSymlinksInPath()
  }

  func scanLocalVideos() -> [[String: Any]] {
    guard let root = documentsDir else { return [] }
    let fm = FileManager.default
    guard let enumerator = fm.enumerator(
      at: root,
      includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .creationDateKey],
      options: [.skipsHiddenFiles]
    ) else { return [] }

    var results: [[String: Any]] = []
    for case let fileURL as URL in enumerator {
      let canonicalUrl = fileURL.standardizedFileURL.resolvingSymlinksInPath()
      let ext = canonicalUrl.pathExtension.lowercased()
      guard videoExtensions.contains(ext) else { continue }
      let vals = try? canonicalUrl.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .creationDateKey])
      guard vals?.isRegularFile == true else { continue }

      let displayName = canonicalUrl.lastPathComponent
      let parentDir = canonicalUrl.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath()
      let isRoot = parentDir.path == root.path
      let folderName = isRoot ? "OH Player" : parentDir.lastPathComponent
      let folderId = isRoot ? "ios_documents" : parentDir.path
      let sizeBytes = vals?.fileSize ?? 0
      let dateAddedSec = Int((vals?.creationDate ?? Date()).timeIntervalSince1970)

      let avIncompatible: Set<String> = [
        "mkv", "webm", "avi", "flv", "wmv", "divx", "rm", "rmvb", "vob", "ogv"
      ]
      var durationMs = 0
      var width = 0
      var height = 0
      if avIncompatible.contains(ext) {
        let probed = probeFallbackVideoMetadata(url: canonicalUrl, ext: ext)
        durationMs = probed.durationMs
        width = probed.width
        height = probed.height
      } else {
        let asset = AVURLAsset(
          url: canonicalUrl,
          options: [AVURLAssetPreferPreciseDurationAndTimingKey: false]
        )
        let durationSec = CMTimeGetSeconds(asset.duration)
        durationMs = durationSec.isFinite && durationSec > 0 ? Int(durationSec * 1000.0) : 0
        if let track = asset.tracks(withMediaType: .video).first {
          let size = track.naturalSize.applying(track.preferredTransform)
          width = Int(abs(size.width))
          height = Int(abs(size.height))
        }
        if durationMs == 0 || width == 0 {
          let probed = probeFallbackVideoMetadata(url: canonicalUrl, ext: ext)
          if durationMs == 0 { durationMs = probed.durationMs }
          if width == 0 { width = probed.width }
          if height == 0 { height = probed.height }
        }
      }

      results.append([
        "id": abs(canonicalUrl.path.hashValue),
        "contentUri": canonicalUrl.absoluteString,
        "filePath": canonicalUrl.path,
        "displayName": displayName,
        "title": cleanDisplayTitle(displayName),
        "folderId": folderId,
        "folderName": folderName,
        "durationMs": durationMs,
        "sizeBytes": sizeBytes,
        "width": width,
        "height": height,
        "mimeType": ext == "mkv" ? "video/x-matroska" : "video/\(ext)",
        "dateAddedSec": dateAddedSec
      ])
    }
    results.sort { ($0["dateAddedSec"] as? Int ?? 0) > ($1["dateAddedSec"] as? Int ?? 0) }
    return results
  }

  func scanLocalAudio() -> [[String: Any]] {
    guard let root = documentsDir else { return [] }
    let fm = FileManager.default
    guard let enumerator = fm.enumerator(
      at: root,
      includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
      options: [.skipsHiddenFiles]
    ) else { return [] }

    var results: [[String: Any]] = []
    for case let fileURL as URL in enumerator {
      let canonicalUrl = fileURL.standardizedFileURL.resolvingSymlinksInPath()
      let ext = canonicalUrl.pathExtension.lowercased()
      guard audioExtensions.contains(ext) else { continue }
      let vals = try? canonicalUrl.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
      guard vals?.isRegularFile == true else { continue }

      let displayName = canonicalUrl.lastPathComponent
      let asset = AVURLAsset(url: canonicalUrl)
      let durationSec = CMTimeGetSeconds(asset.duration)
      let durationMs = durationSec.isFinite && durationSec > 0 ? Int(durationSec * 1000.0) : 0
      let baseTitle = canonicalUrl.deletingPathExtension().lastPathComponent
      let commonMeta = asset.commonMetadata
      let metaTitle = AVMetadataItem.metadataItems(from: commonMeta, filteredByIdentifier: .commonIdentifierTitle)
        .first?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
      let metaArtist = AVMetadataItem.metadataItems(from: commonMeta, filteredByIdentifier: .commonIdentifierArtist)
        .first?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
      let metaAlbum = AVMetadataItem.metadataItems(from: commonMeta, filteredByIdentifier: .commonIdentifierAlbumName)
        .first?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
      results.append([
        "id": abs(canonicalUrl.path.hashValue),
        "contentUri": canonicalUrl.absoluteString,
        "title": (metaTitle?.isEmpty == false) ? metaTitle! : baseTitle,
        "artist": (metaArtist?.isEmpty == false) ? metaArtist! : "Unknown Artist",
        "album": (metaAlbum?.isEmpty == false) ? metaAlbum! : "Local Audio",
        "durationMs": durationMs,
        "sizeBytes": vals?.fileSize ?? 0,
        "formatBadge": ext.uppercased()
      ])
    }
    return results
  }

  private func stripKnownVideoExtension(_ raw: String) -> String {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let ns = trimmed as NSString
    let ext = ns.pathExtension.lowercased()
    if !ext.isEmpty && videoExtensions.contains(ext) {
      return ns.deletingPathExtension
    }
    return trimmed
  }

  private func normalizeSubtitleStem(_ raw: String) -> String {
    return raw
      .lowercased()
      .replacingOccurrences(of: ".", with: " ")
      .replacingOccurrences(of: "_", with: " ")
      .replacingOccurrences(of: "-", with: " ")
      .components(separatedBy: .whitespaces)
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }

  func findSidecarSubtitle(videoTitleOrFileName: String) -> [String: String]? {
    guard let root = documentsDir else { return nil }
    let rawBase = stripKnownVideoExtension(videoTitleOrFileName).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    let normBase = normalizeSubtitleStem(rawBase)
    guard rawBase.count >= 2 || normBase.count >= 2 else { return nil }
    let fm = FileManager.default
    guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else {
      return nil
    }
    for case let fileURL as URL in enumerator {
      let canonicalUrl = fileURL.standardizedFileURL.resolvingSymlinksInPath()
      let ext = canonicalUrl.pathExtension.lowercased()
      guard subtitleExtensions.contains(ext) else { continue }
      let subBase = canonicalUrl.deletingPathExtension().lastPathComponent.lowercased()
      let normSub = normalizeSubtitleStem(subBase)
      if subBase == rawBase ||
        subBase.hasPrefix("\(rawBase).") ||
        subBase.hasPrefix("\(rawBase)_") ||
        subBase.hasPrefix("\(rawBase) ") ||
        (!normBase.isEmpty && (normSub == normBase || normSub.hasPrefix("\(normBase) "))) {
        return ["name": canonicalUrl.lastPathComponent, "uri": canonicalUrl.absoluteString]
      }
    }
    return nil
  }

  func getTargetFolders() -> [[String: Any]] {
    guard let root = documentsDir else { return [] }
    let fm = FileManager.default
    let rootPath = root.path
    var folderCounts: [String: Int] = [rootPath: 0]

    if let enumerator = fm.enumerator(
      at: root,
      includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
      options: [.skipsHiddenFiles]
    ) {
      for case let url as URL in enumerator {
        let canonicalUrl = url.standardizedFileURL.resolvingSymlinksInPath()
        let vals = try? canonicalUrl.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
        if vals?.isDirectory == true {
          let p = canonicalUrl.path
          if folderCounts[p] == nil { folderCounts[p] = 0 }
        } else if vals?.isRegularFile == true && videoExtensions.contains(canonicalUrl.pathExtension.lowercased()) {
          let parent = canonicalUrl.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path
          folderCounts[parent] = (folderCounts[parent] ?? 0) + 1
        }
      }
    }
    return folderCounts.map { (path, count) -> [String: Any] in
      let isRoot = path == rootPath
      let name = isRoot ? "OH Player" : URL(fileURLWithPath: path).lastPathComponent
      let rel = isRoot ? "OH Player" : "OH Player/" + path.replacingOccurrences(of: rootPath + "/", with: "")
      return [
        "path": path,
        "displayName": name,
        "relativePath": rel,
        "videoCount": count
      ]
    }.sorted { ($0["displayName"] as? String ?? "").lowercased() < ($1["displayName"] as? String ?? "").lowercased() }
  }

  func createVideoFolder(parentPath: String, folderName: String) -> [String: Any]? {
    guard let root = documentsDir else { return nil }
    let rootCanonical = root.standardizedFileURL.resolvingSymlinksInPath()
    let cleanName = sanitizeFolderName(folderName)
    guard !cleanName.isEmpty else { return nil }

    let parentUrl = parentPath.isEmpty
      ? rootCanonical
      : URL(fileURLWithPath: parentPath).standardizedFileURL.resolvingSymlinksInPath()
    guard parentUrl.path == rootCanonical.path || parentUrl.path.hasPrefix(rootCanonical.path + "/") else {
      return nil
    }
    let targetUrl = parentUrl.appendingPathComponent(cleanName, isDirectory: true)
    let fm = FileManager.default
    if !fm.fileExists(atPath: targetUrl.path) {
      do {
        try fm.createDirectory(at: targetUrl, withIntermediateDirectories: true)
      } catch {
        return nil
      }
    }
    let rel = "OH Player/" + targetUrl.path.replacingOccurrences(of: rootCanonical.path + "/", with: "")
    return [
      "path": targetUrl.path,
      "displayName": cleanName,
      "relativePath": rel,
      "videoCount": 0
    ]
  }

  private func isInsideAllowedSandbox(_ url: URL, includeTempOpenIn: Bool) -> Bool {
    let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
    var allowedRoots: [URL] = []
    if let root = documentsDir {
      allowedRoots.append(root.standardizedFileURL.resolvingSymlinksInPath())
    }
    if includeTempOpenIn {
      let openInDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("oh_open_in", isDirectory: true)
        .standardizedFileURL.resolvingSymlinksInPath()
      allowedRoots.append(openInDir)
    }
    return allowedRoots.contains { root in
      canonical.path == root.path || canonical.path.hasPrefix(root.path + "/")
    }
  }

  func moveVideos(items: [[String: Any]], targetDirPath: String) -> [String: Any] {
    guard let root = documentsDir else {
      return ["succeededCount": 0, "failedCount": items.count, "movedUriMap": [String: String](), "errorMessage": "Documents directory unavailable"]
    }
    let rootCanonical = root.standardizedFileURL.resolvingSymlinksInPath()
    let targetDir = URL(fileURLWithPath: targetDirPath).standardizedFileURL.resolvingSymlinksInPath()
    guard targetDir.path == rootCanonical.path || targetDir.path.hasPrefix(rootCanonical.path + "/") else {
      return ["succeededCount": 0, "failedCount": items.count, "movedUriMap": [String: String](), "errorMessage": "Target folder must be inside OH Player"]
    }

    let fm = FileManager.default
    try? fm.createDirectory(at: targetDir, withIntermediateDirectories: true)
    var succeeded = 0
    var failed = 0
    var movedMap: [String: String] = [:]
    var lastError: String?

    for item in items {
      let uriStr = item["contentUri"] as? String ?? ""
      let filePath = item["filePath"] as? String ?? ""
      let displayName = (item["displayName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "video.mp4"

      if uriStr.hasPrefix("ph://") {
        failed += 1
        lastError = "Photos Library items cannot be moved to folders"
        continue
      }

      let srcPath = !filePath.isEmpty ? filePath : (URL(string: uriStr)?.path ?? "")
      guard !srcPath.isEmpty, fm.fileExists(atPath: srcPath) else {
        failed += 1
        continue
      }
      let srcUrl = URL(fileURLWithPath: srcPath).standardizedFileURL.resolvingSymlinksInPath()
      guard isInsideAllowedSandbox(srcUrl, includeTempOpenIn: true) else {
        failed += 1
        lastError = "Source path outside app sandbox"
        continue
      }
      if srcUrl.deletingLastPathComponent().path == targetDir.path {
        succeeded += 1
        continue
      }

      let existing = (try? fm.contentsOfDirectory(atPath: targetDir.path)) ?? []
      let existingLower = Set(existing.map { $0.lowercased() })
      let uniqueName = resolveUniqueFileName(desired: displayName, existingLower: existingLower)
      let destUrl = targetDir.appendingPathComponent(uniqueName)
      do {
        try fm.moveItem(at: srcUrl, to: destUrl)
        succeeded += 1
        movedMap[uriStr] = destUrl.absoluteString
      } catch {
        failed += 1
        lastError = error.localizedDescription
      }
    }

    var response: [String: Any] = [
      "succeededCount": succeeded,
      "failedCount": failed,
      "movedUriMap": movedMap
    ]
    if let err = lastError {
      response["errorMessage"] = err
    }
    return response
  }

  func deleteVideos(items: [[String: Any]], completion: @escaping ([String: Any]) -> Void) {
    let fm = FileManager.default
    var succeeded = 0
    var failed = 0
    var deletedUris: [String] = []
    var photoIds: [String] = []
    var photoUriById: [String: String] = [:]

    for item in items {
      let uriStr = item["contentUri"] as? String ?? ""
      let filePath = item["filePath"] as? String ?? ""
      if uriStr.hasPrefix("ph://") {
        let localId = String(uriStr.dropFirst(5))
        photoIds.append(localId)
        photoUriById[localId] = uriStr
        continue
      }
      let srcPath = !filePath.isEmpty ? filePath : (URL(string: uriStr)?.path ?? "")
      guard !srcPath.isEmpty, fm.fileExists(atPath: srcPath) else {
        failed += 1
        continue
      }
      let srcUrl = URL(fileURLWithPath: srcPath).standardizedFileURL.resolvingSymlinksInPath()
      guard isInsideAllowedSandbox(srcUrl, includeTempOpenIn: true) else {
        failed += 1
        continue
      }
      do {
        try fm.removeItem(at: srcUrl)
        succeeded += 1
        deletedUris.append(uriStr)
      } catch {
        failed += 1
      }
    }

    if photoIds.isEmpty {
      completion([
        "succeededCount": succeeded,
        "failedCount": failed,
        "deletedUris": deletedUris
      ])
      return
    }

    let fetch = PHAsset.fetchAssets(withLocalIdentifiers: photoIds, options: nil)
    var assetsToDelete: [PHAsset] = []
    fetch.enumerateObjects { asset, _, _ in
      assetsToDelete.append(asset)
    }
    if assetsToDelete.isEmpty {
      completion([
        "succeededCount": succeeded,
        "failedCount": failed + photoIds.count,
        "deletedUris": deletedUris
      ])
      return
    }
    PHPhotoLibrary.shared().performChanges({
      PHAssetChangeRequest.deleteAssets(assetsToDelete as NSArray)
    }) { ok, error in
      if ok {
        for asset in assetsToDelete {
          if let u = photoUriById[asset.localIdentifier] {
            deletedUris.append(u)
          }
        }
        succeeded += assetsToDelete.count
      } else {
        failed += assetsToDelete.count
      }
      var response: [String: Any] = [
        "succeededCount": succeeded,
        "failedCount": failed,
        "deletedUris": deletedUris
      ]
      if let err = error?.localizedDescription {
        response["errorMessage"] = err
      }
      completion(response)
    }
  }

  private func sanitizeFolderName(_ raw: String) -> String {
    let withoutControl = raw.unicodeScalars
      .filter { $0.value >= 0x20 && $0.value != 0x7F }
      .map { Character($0) }
    var cleaned = String(withoutControl).trimmingCharacters(in: .whitespacesAndNewlines)
    for ch in ["\\", "/", ":", "*", "?", "\"", "<", ">", "|"] {
      cleaned = cleaned.replacingOccurrences(of: ch, with: "_")
    }
    cleaned = cleaned.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
    while cleaned.hasPrefix(".") { cleaned.removeFirst() }
    while cleaned.hasSuffix(".") { cleaned.removeLast() }
    if cleaned.count > 64 { cleaned = String(cleaned.prefix(64)) }
    cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    while cleaned.hasSuffix(".") { cleaned.removeLast() }
    return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func resolveUniqueFileName(desired: String, existingLower: Set<String>) -> String {
    let trimmed = desired.trimmingCharacters(in: .whitespacesAndNewlines)
    let baseName = trimmed.isEmpty ? "video.mp4" : trimmed
    if !existingLower.contains(baseName.lowercased()) { return baseName }
    let ns = baseName as NSString
    let ext = ns.pathExtension
    let stem = ns.deletingPathExtension
    let suffix = ext.isEmpty ? "" : ".\(ext)"
    var idx = 1
    while idx < 10_000 {
      let candidate = "\(stem) (\(idx))\(suffix)"
      if !existingLower.contains(candidate.lowercased()) { return candidate }
      idx += 1
    }
    return "\(stem)_\(Int(Date().timeIntervalSince1970))\(suffix)"
  }

  func getIosPhotosSizes(assetIds: [String]) -> [String: Int] {
    guard !assetIds.isEmpty else { return [:] }
    var sizes: [String: Int] = [:]
    let fetch = PHAsset.fetchAssets(withLocalIdentifiers: assetIds, options: nil)
    fetch.enumerateObjects { asset, _, _ in
      let resources = PHAssetResource.assetResources(for: asset)
      if let size = resources.first?.value(forKey: "fileSize") as? Int64, size > 0 {
        sizes[asset.localIdentifier] = Int(size)
      }
    }
    return sizes
  }

  private func probeFallbackVideoMetadata(url: URL, ext: String) -> (durationMs: Int, width: Int, height: Int) {
    guard let handle = try? FileHandle(forReadingFrom: url) else {
      return (0, 0, 0)
    }
    defer { try? handle.close() }

    if ext == "avi" || ext == "divx" {
      let data = handle.readData(ofLength: 512)
      let bytes = [UInt8](data)
      if bytes.count >= 64 {
        let avih: [UInt8] = [0x61, 0x76, 0x69, 0x68] // "avih"
        for i in 0...(bytes.count - 52) {
          if bytes[i] == avih[0] && bytes[i + 1] == avih[1] && bytes[i + 2] == avih[2] && bytes[i + 3] == avih[3] {
            let microSecPerFrame = readUInt32LE(bytes, offset: i + 8)
            let totalFrames = readUInt32LE(bytes, offset: i + 24)
            let w = Int(readUInt32LE(bytes, offset: i + 40))
            let h = Int(readUInt32LE(bytes, offset: i + 44))
            var durMs = 0
            if microSecPerFrame > 0 && totalFrames > 0 {
              let rawMs = (Double(microSecPerFrame) * Double(totalFrames)) / 1000.0
              if rawMs.isFinite && rawMs >= 0 && rawMs < 86400.0 * 365.0 * 1000.0 {
                durMs = Int(rawMs)
              }
            }
            return (durMs, w, h)
          }
        }
      }
    } else if ext == "mkv" || ext == "webm" {
      let data = handle.readData(ofLength: 131_072)
      let bytes = [UInt8](data)
      var timecodeScale: UInt64 = 1_000_000
      var durationRaw: Double = 0
      var width = 0
      var height = 0

      var i = 0
      let count = bytes.count
      while i < count - 2 {
        // TimecodeScale: 0x2A 0xD7 0xB1
        if i + 4 < count && bytes[i] == 0x2A && bytes[i + 1] == 0xD7 && bytes[i + 2] == 0xB1 {
          let sz = Int(bytes[i + 3] & 0x7F)
          if sz > 0 && sz <= 8 && i + 4 + sz <= count {
            timecodeScale = readUIntBE(bytes, offset: i + 4, length: sz)
            i += 4 + sz
            continue
          }
        }
        // Duration: 0x44 0x89
        if i + 3 < count && bytes[i] == 0x44 && bytes[i + 1] == 0x89 {
          let sz = Int(bytes[i + 2] & 0x7F)
          if (sz == 4 || sz == 8) && i + 3 + sz <= count {
            if sz == 4 {
              let raw = UInt32(readUIntBE(bytes, offset: i + 3, length: 4))
              durationRaw = Double(Float32(bitPattern: raw))
            } else {
              let raw = readUIntBE(bytes, offset: i + 3, length: 8)
              durationRaw = Float64(bitPattern: raw)
            }
            i += 3 + sz
            continue
          }
        }
        // PixelWidth: 0xB0
        if width == 0 && bytes[i] == 0xB0 && i + 2 < count {
          let sz = Int(bytes[i + 1] & 0x7F)
          if sz > 0 && sz <= 4 && i + 2 + sz <= count {
            let candidate = Int(readUIntBE(bytes, offset: i + 2, length: sz))
            if candidate >= 64 && candidate <= 16384 {
              width = candidate
              i += 2 + sz
              continue
            }
          }
        }
        // PixelHeight: 0xBA
        if height == 0 && bytes[i] == 0xBA && i + 2 < count {
          let sz = Int(bytes[i + 1] & 0x7F)
          if sz > 0 && sz <= 4 && i + 2 + sz <= count {
            let candidate = Int(readUIntBE(bytes, offset: i + 2, length: sz))
            if candidate >= 64 && candidate <= 16384 {
              height = candidate
              i += 2 + sz
              continue
            }
          }
        }
        i += 1
      }

      var durMs = 0
      if durationRaw.isFinite && durationRaw > 0 && timecodeScale > 0 {
        let rawMs = (durationRaw * Double(timecodeScale)) / 1_000_000.0
        if rawMs.isFinite && rawMs >= 0 && rawMs < 86400.0 * 365.0 * 1000.0 {
          durMs = Int(rawMs)
        }
      }
      return (durMs, width, height)
    }

    return (0, 0, 0)
  }

  private func readUInt32LE(_ bytes: [UInt8], offset: Int) -> UInt32 {
    guard offset >= 0 && offset + 4 <= bytes.count else { return 0 }
    return UInt32(bytes[offset]) |
      (UInt32(bytes[offset + 1]) << 8) |
      (UInt32(bytes[offset + 2]) << 16) |
      (UInt32(bytes[offset + 3]) << 24)
  }

  private func readUIntBE(_ bytes: [UInt8], offset: Int, length: Int) -> UInt64 {
    guard offset >= 0 && length > 0 && offset + length <= bytes.count else { return 0 }
    var value: UInt64 = 0
    for j in 0..<length {
      value = (value << 8) | UInt64(bytes[offset + j])
    }
    return value
  }

  private func cleanDisplayTitle(_ displayName: String) -> String {
    let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    if let dotRange = trimmed.range(of: ".", options: .backwards) {
      let extLen = trimmed.distance(from: dotRange.lowerBound, to: trimmed.endIndex)
      if extLen <= 6 && dotRange.lowerBound > trimmed.startIndex {
        let base = String(trimmed[..<dotRange.lowerBound])
        return base
          .replacingOccurrences(of: ".", with: " ")
          .replacingOccurrences(of: "_", with: " ")
          .components(separatedBy: .whitespaces)
          .filter { !$0.isEmpty }
          .joined(separator: " ")
      }
    }
    return trimmed.replacingOccurrences(of: "_", with: " ")
  }
}
