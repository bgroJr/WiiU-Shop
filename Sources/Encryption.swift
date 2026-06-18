import Foundation
import CryptoSwift

struct Encryption {
  static let password: [UInt8] = [
    0x6D, 0x79, 0x70, 0x61, 0x73, 0x73
  ]

  static let commonKey: [UInt8] = [
    0xD7, 0xB0, 0x04, 0x02,
    0x65, 0x9B, 0xA2, 0xAB,
    0xD2, 0xCB, 0x0D, 0xB2,
    0x7F, 0xA2, 0xB6, 0x56,
  ]

  static let secret: String = "fd040105060b111c2d49"
}

extension Encryption {

  static func decryptTitle(directory: URL) throws {
    log.info("Decrypting title content ...")

    let tmd = try TitleMetaData.parse(file: directory.appending(path: "title.tmd"))

    log.info("- Decrypting title key (.key) ...")

    let encryptedKey = try deriveKey(id: tmd.titleID)
    let decryptedKey = try decryptKey(id: tmd.titleID, key: encryptedKey)

    guard contentExists(directory: directory, contents: tmd.contents) else {
      throw ContentError.missingContent
    }

    log.info("- Decrypting file system tree (.fst) ...")

    let firstFile = try FileHandle(
      forReadingFrom: directory.appending(path: tmd.contents[0].idText + ".app")
    )
    let tree = try decryptTree(
      file: firstFile, content: tmd.contents[0], key: decryptedKey
    )

    FileManager.default.createFile(
      atPath: directory.appending(path: "title.key").path, contents: Data(decryptedKey)
    )
    FileManager.default.createFile(
      atPath: directory.appending(path: "title.fst").path, contents: Data(tree)
    )

    log.info("  ... wrote title key and file system tree to: title.key, title.fst")
  }

  static func deriveKey(id: UInt64) throws -> [UInt8] {
    let t = Array<UInt8>(String(format: "%016llX", id).utf8)
    let s = String(bytes: t[2...], encoding: .utf8) ?? ""
    let h = Array<UInt8>((self.secret + s).utf8)
  
    let i1 = stride(from: 0, to: (h.count >> 1) * 2, by: 2)
    let bh = i1.map { i in (h[i] % 32 + 9) % 25 * 16 + (h[i + 1] % 32 + 9) % 25 }
  
    let i2 = stride(from: 0, to: AES.blockSize, by: 2)
    let iv = (
      i2.map { i in (t[i] % 32 + 9) % 25 * 16 + (t[i + 1] % 32 + 9) % 25 } +
      Array<UInt8>([0, 0, 0, 0, 0, 0, 0, 0])
    )

    let key = try PKCS5.PBKDF2(
      password: self.password, salt: bh.md5(), iterations: 20, keyLength: 16, variant: .sha1
    ).calculate()
    let paddedKey = Padding.pkcs7.add(to: key, blockSize: AES.blockSize)
    let cipher = try AES(key: self.commonKey, blockMode: CBC(iv: iv), padding: .noPadding)

    return try cipher.encrypt(paddedKey)
  }

  static func decryptKey(id: UInt64, key: [UInt8]) throws -> [UInt8] {
    let titleIDBytes = withUnsafeBytes(of: id.bigEndian) { Array<UInt8>($0) }
    let iv = titleIDBytes + Array<UInt8>([0, 0, 0, 0, 0, 0, 0, 0]) 
    let cipher = try AES(key: self.commonKey, blockMode: CBC(iv: iv), padding: .pkcs7)

    return try cipher.decrypt(key)
  }

  static func decryptTree(
    file: FileHandle, content: Content, key: [UInt8]
  ) throws -> [UInt8] {
    let iv = (
      content.index +
      Array<UInt8>(repeating: 0, count: AES.blockSize - content.index.count)
    )

    let cipher = try AES(key: key, blockMode: CBC(iv: iv), padding: .noPadding)
    let sha1Size = 20

    let contentData = (try file.read(upToCount: Int(content.size))) ?? Data()
    let decryptedBytes = try cipher.decrypt(contentData.byteArray)
    let decryptedHash = Digest.sha1(decryptedBytes)

    guard content.hash[0 ..< sha1Size] == decryptedHash[0...] else {
      throw ContentHashError.mismatch
    }

    return decryptedBytes
  }

  static func contentExists(directory: URL, contents: [Content]) -> Bool {
    return contents.reduce(true) { exists, content in
      exists && FileManager.default.fileExists(
        atPath: directory.appending(path: content.idText + ".app").path
      )
    }
  }

  enum ContentError: Error {
    case missingContent
  }

  enum ContentHashError: Error {
    case mismatch
  }
}

