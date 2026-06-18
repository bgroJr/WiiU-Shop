import Foundation

struct TitleMetaData {
  let titleID: UInt64
  let osVersion: UInt8
  let titleVersion: UInt16
  let contentCount: UInt16
  let contents: [Content]
  let certificate1: [UInt8]
  let certificate2: [UInt8]
}

struct Content {
  let id: UInt32
  let index: [UInt8]
  let type: UInt16
  let size: UInt64
  let hash: [UInt8]
  let idText: String
}

extension TitleMetaData {

  static func view(directory: URL) throws {
    let tmd = try parse(file: directory.appending(path: "title.tmd"))
    let contentSize = (
      tmd.contents.reduce(0) { $0 + $1.size }).formatted(.byteCount(style: .file)
    )
    let directoryName = directory.pathComponents.last ?? ""

    log.info("\(directoryName)/")
    log.info("")
    log.info("Title ID: \(String(format: "%016llX", tmd.titleID))")
    log.info("Content Files: \(tmd.contentCount)")
    log.info("Total Content Size: \(contentSize)")
    log.info("File System Tree Root: \(tmd.contents[0].idText).app")
  }

  static func parse(file: URL) throws -> TitleMetaData {
    let tmdFile = try FileHandle(forReadingFrom: file)
    let osVersion = try parseOSVersion(file: tmdFile)
    let titleID = try parseTitleID(file: tmdFile)
    let titleVersion = try parseTitleVersion(file: tmdFile)
    let contentCount = try parseContentCount(file: tmdFile)

    let contents = try (0 ..< Int(contentCount)).map { index in
      let contentID = try parseContentID(file: tmdFile, offset: 2820 + (0x30 * index))
      let indices = try parseIndex(file: tmdFile, offset: 0x0B08 + (0x30 * index))
      let type = try parseType(file: tmdFile, offset: 0x0B0A + (0x30 * index))
      let size = try parseSize(file: tmdFile, offset: 0x0B0C + (0x30 * index))
      let hash = try parseHash(file: tmdFile, offset: 0x0B14 + (0x30 * index))

      return Content(
        id: contentID,
        index: indices,
        type: type,
        size: size,
        hash: hash,
        idText: String(format: "%08X", contentID)
      )
    }

    let certificate1 = try parseCertificate(file: tmdFile, size: 0x400)
    let certificate2 = try parseCertificate(file: tmdFile, size: 0x300)

    return TitleMetaData(
      titleID: titleID,
      osVersion: osVersion,
      titleVersion: titleVersion,
      contentCount: contentCount,
      contents: contents,
      certificate1: certificate1,
      certificate2: certificate2
    ) 
  }

  static func parseOSVersion(file: FileHandle) throws -> UInt8 {
    try file.seek(toOffset: UInt64(0x180))

    let byte = try file.read(upToCount: 1)
    let parsed = byte?[0]
    let wii_u = 0x1

    guard parsed ?? 0 == wii_u else {
      throw TMDParseError.incorrectOSVersion
    }

    return parsed ?? 0
  }

  static func parseTitleID(file: FileHandle) throws -> UInt64 {
    try file.seek(toOffset: UInt64(0x18C))

    let bytes = try file.read(upToCount: 8)
    let parsed = bytes?.withUnsafeBytes { UInt64(bigEndian: $0.load(as: UInt64.self)) }

    return parsed ?? 0
  }

  static func parseTitleVersion(file: FileHandle) throws -> UInt16 {
    try file.seek(toOffset: UInt64(0x1DC))

    let bytes = try file.read(upToCount: 2)
    let parsed = bytes?.withUnsafeBytes { UInt16(bigEndian: $0.load(as: UInt16.self)) }

    guard parsed ?? UInt16.max < UInt16.max else {
      throw TMDParseError.incorrectTitleVersion
    }

    return parsed ?? 0
  }

  static func parseContentCount(file: FileHandle) throws -> UInt16 {
    let bytes = try file.read(upToCount: 2)
    let parsed = bytes?.withUnsafeBytes { UInt16(bigEndian: $0.load(as: UInt16.self)) }

    return parsed ?? 0
  }

  static func parseContentID(file: FileHandle, offset: Int) throws -> UInt32 {
    try file.seek(toOffset: UInt64(offset))

    let bytes = try file.read(upToCount: 4)
    let parsed = bytes?.withUnsafeBytes { UInt32(bigEndian: $0.load(as: UInt32.self)) }

    return parsed ?? 0
  } 

  static func parseIndex(file: FileHandle, offset: Int) throws -> [UInt8] {
    try file.seek(toOffset: UInt64(offset))

    let bytes = try file.read(upToCount: 2)
    let parsed = (0 ..< 2).map { i in bytes?[i] ?? 0 }

    return parsed
  }

  static func parseType(file: FileHandle, offset: Int) throws -> UInt16 {
    try file.seek(toOffset: UInt64(offset))

    let bytes = try file.read(upToCount: 2)
    let parsed = bytes?.withUnsafeBytes { UInt16(bigEndian: $0.load(as: UInt16.self)) }

    return parsed ?? 0
  } 

  static func parseSize(file: FileHandle, offset: Int) throws -> UInt64 {
    try file.seek(toOffset: UInt64(offset))

    let bytes = try file.read(upToCount: 8)
    let parsed = bytes?.withUnsafeBytes { UInt64(bigEndian: $0.load(as: UInt64.self)) }

    return parsed ?? 0
  } 

  static func parseHash(file: FileHandle, offset: Int) throws -> [UInt8] {
    try file.seek(toOffset: UInt64(offset))

    let bytes = try file.read(upToCount: 32)
    let parsed = (0 ..< 32).map { i in bytes?[i] ?? 0 }

    return parsed
  }

  static func parseCertificate(file: FileHandle, size: Int) throws -> [UInt8] {
    let bytes = try file.read(upToCount: size)
    let parsed = (0 ..< size).map { i in bytes?[i] ?? 0 }

    return parsed
  }

  enum TMDParseError: Error {
    case incorrectOSVersion
    case incorrectTitleVersion
  }
}

