import Foundation

struct Networking {
  static let shopCDN = URL(string: "http://ccs.cdn.c.shop.nintendowifi.net/ccs/download/")
}

extension Networking {

  static func fetchTitle(id: UInt64?, directory: URL) async throws {
    guard let id else {
      throw TitleError.invalidTitleID
    }

    guard id > 0 else {
      throw TitleError.invalidTitleID
    }

    if !FileManager.default.fileExists(atPath: directory.path) {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    log.info(
      "Downloading title \(String(format: "%016llX", id)) from CDN (shop.nintendowifi.net) ..."
    )

    let tmd = try await fetchTitleMetaData(id: id, directory: directory)
    try await fetchTitleAppData(id: id, directory: directory, tmd: tmd)
    try await fetchTitleHashData(id: id, directory: directory, tmd: tmd)

    log.info(
      "  ... downloaded title: \(String(format: "%016llX", id)) to: \(directory.path)"
    )
  }

  static func fetchTitleMetaData(id: UInt64, directory: URL) async throws -> TitleMetaData {
    log.info("Fetching title meta data (.tmd) ...")

    try await fetchTitleContent(
      titleID: id, content: nil, ext: .tmd, url: self.shopCDN, directory: directory
    )
    let tmd = try TitleMetaData.parse(file: directory.appending(path: "title.tmd"))

    log.info("- Title Meta Data contains meta data for: \(tmd.contentCount) files")

    return tmd
  }

  static func fetchTitleAppData(id: UInt64, directory: URL, tmd: TitleMetaData) async throws {
    log.info("Fetching title application data (.app) contained in \(tmd.contentCount) files ...")

    for index in 0 ..< Int(tmd.contentCount) {
      log.info(
        "- Part \(index + 1) of \(tmd.contentCount) with size of " +
        "\(tmd.contents[index].size) bytes ..."
      )

      try await fetchTitleContent(
        titleID: id,
        content: tmd.contents[index],
        ext: .app,
        url: self.shopCDN,
        directory: directory
      )
    }
  }

  static func fetchTitleHashData(id: UInt64, directory: URL, tmd: TitleMetaData) async throws {
    log.info("Fetching title hash data (.h3) for \(tmd.contentCount) application files ...")

    for index in 0 ..< Int(tmd.contentCount) {
      let hasHash = tmd.contents[index].type & 0x2 == 2
      let status = hasHash ? "downloaded" : "skipped"

      log.info("- Part \(index + 1) of \(tmd.contentCount) \(status) hash file ...")

      try await fetchTitleContent(
        titleID: id,
        content: tmd.contents[index],
        ext: .h3,
        url: self.shopCDN,
        directory: directory
      )
    }
  }

  static func fetchTitleContent(
    titleID: UInt64, content: Content?, ext: FileExtension, url: URL?, directory: URL
  ) async throws {
    let contentID = content?.id ?? 0
    let titleIDString = String(format: "%016llX", titleID)
    let partIDString = (ext == .app || ext == .h3) ? String(format: "%08X", contentID) : ""
    let separator = (ext == .tmd || ext == .app) ? "" : "."
    let extString = (ext == .tmd || ext == .h3) ? ext.rawValue : ""
    let fileName = (ext == .tmd) ? "title" : partIDString

    let contentURL = url?.appending(
      path: titleIDString + "/" + partIDString + separator + extString
    )
    let contentFile = directory.appending(path: fileName + "." + ext.rawValue)

    if ext != .h3 || (content?.type ?? 0) & 0x2 == 2 {
      try await download(url: contentURL, file: contentFile)
    }
  }

  static func download(url: URL?, file: URL) async throws {
    var request = URLRequest(url: url!)
    request.setValue("WiiUDownloader", forHTTPHeaderField: "User-Agent")

    let (temporary, response) = try await URLSession.shared.download(for: request)

    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw URLError(.badServerResponse) 
    }

    try FileManager.default.moveItem(at: temporary, to: file)
  }

  static func removePreviousFiles(directory: URL) throws {
    log.info("Removing files from previous download attempt ...")

    let items = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: []
    )

    try items.forEach { itemURL in
      try FileManager.default.removeItem(at: itemURL)
    }

    log.info("... removed \(items.count) previously downloaded files at: \(directory.path)")
  }

  enum FileExtension: String {
    case tmd = "tmd"
    case app = "app"
    case h3  = "h3"
  }

  enum TitleError: Error {
    case invalidTitleID
  }
}

