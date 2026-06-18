import Foundation
import CryptoSwift

struct FileSystemTree {
  let tree: Data
  let contentCount: UInt32
  let entries: UInt32
  let namesOffset: UInt32
  let fileSystemEntries: [FileSystemEntry]
}

struct FileSystemEntry {
  let type: UInt8
  let nameOffset: UInt32
  let fileOffset: UInt32
  let size: UInt32
  let flags: UInt16
  let contentID: UInt16
}

extension FileSystemTree {

  static func extractTitle(directory: URL) throws {
    if !FileManager.default.fileExists(atPath: directory.appending(path: "title.key").path) ||
       !FileManager.default.fileExists(atPath: directory.appending(path: "title.fst").path) {
      try Encryption.decryptTitle(directory: directory)
    }

    let tmd = try TitleMetaData.parse(file: directory.appending(path: "title.tmd"))
    let key = FileManager.default.contents(atPath: directory.appending(path: "title.key").path)
    let tree = FileManager.default.contents(atPath: directory.appending(path: "title.fst").path)
    let fileSystem = try parse(data: tree)

    log.info("Extracting file system tree into \(fileSystem.entries - 1) file entries ...")

    try fileSystem.extractTree(dir: directory, tmd: tmd, key: key)

    log.info("  ... extracted file system to: code/ content/ meta/ at: \(directory.path)")
  }

  static func parse(data: Data?) throws -> FileSystemTree {
    guard let data else {
      throw TreeParseError.emptyFileSystemData
    }

    let contentCount = readInteger32Bit(data: data, index: 0x8)
    let entries = readInteger32Bit(data: data, index: 0x20 + (Int(contentCount) * 0x20) + 0x8)
    let namesOffset = UInt32(0x20 + (Int(contentCount) * 0x20) + (Int(entries) * 0x10))
    let start = (0x20 + (Int(contentCount) * 0x20) + 0x8) + (0x4 * 2)
    let end = start + (Int(entries) * 16)

    let fileSystemEntries = stride(from: start, to: end, by: 16).map { entry in 
      FileSystemEntry(
        type: readByte(data: data, index: entry),
        nameOffset: readBytesBigEndian(data: data, index: entry + 1),
        fileOffset: readInteger32Bit(data: data, index: entry + 4),
        size: readInteger32Bit(data: data, index: entry + 8),
        flags: readInteger16Bit(data: data, index: entry + 12),
        contentID: readInteger16Bit(data: data, index: entry + 14)
      )
    }

    return FileSystemTree(
      tree: data,
      contentCount: contentCount,
      entries: entries,
      namesOffset: namesOffset,
      fileSystemEntries: fileSystemEntries
    )
  }

  static func readByte(data: Data, index: Int) -> UInt8 {
    return data[index]
  }

  static func readBytesBigEndian(data: Data, index: Int) -> UInt32 {
    return UInt32(data[index + 2]) | UInt32(data[index + 1]) << 8 | UInt32(data[index]) << 16
  }

  static func readInteger16Bit(data: Data, index: Int) -> UInt16 {
    let slice = data[index ..< index + 2]
    return UInt16(bigEndian: slice.withUnsafeBytes { $0.load(as: UInt16.self) })
  }

  static func readInteger32Bit(data: Data, index: Int) -> UInt32 {
    let slice = data[index ..< index + 4]
    return UInt32(bigEndian: slice.withUnsafeBytes { $0.load(as: UInt32.self) })
  }

  static func readString(data: Data, index: Int) -> String {
    let nullTerminator = (index ..< index + 64).reduce(-1) { result, byte in
      (result != -1) ? result : (data[byte] == 0x0) ? byte : -1
    }
    return String(data: data[index ..< nullTerminator], encoding: .utf8) ?? ""
  }

  func extractTree(dir: URL, tmd: TitleMetaData, key: Data?) throws {
    var level = 0
    var directoryIndices = Array<UInt32>(repeating: 0, count: 16)
    var nextDirectory = Array<UInt32>(repeating: 0, count: 16)

    try (0 ..< Int(self.entries - 1)).forEach { index in 
      log.info(
        "- Extracting file system entry: \(index) " +
        "(\(self.fileSystemEntries[index].size) bytes)"
      )

      while level > 0 && nextDirectory[level - 1] == index + 1 {
        level = level - 1
      }

      if self.isDirectory(index: index) {
        directoryIndices[level] = UInt32(index)
        nextDirectory[level] = self.fileSystemEntries[index].size
        level = level + 1
      } else {
        let fullPath = extractDirectories(depth: level, indices: directoryIndices, dir: dir)

        try FileManager.default.createDirectory(at: fullPath, withIntermediateDirectories: true)
        try extractFile(tmd: tmd, path: dir, output: fullPath, index: index, key: key)
      }
    }
  }

  func extractDirectories(depth: Int, indices: [UInt32], dir: URL) -> URL {
    let names = (0 ..< depth).map { level in
      let index = Int(indices[level])
      let pathOffset = self.fileSystemEntries[index].nameOffset & 0x00FFFFFF

      return FileSystemTree.readString(
        data: self.tree, index: Int(self.namesOffset + pathOffset)
      )
    }

    return dir.appending(path: names.joined(separator: "/"))
  }

  func extractFile(tmd: TitleMetaData, path: URL, output: URL, index: Int, key: Data?) throws {
    let fileOffset = (
      self.offsetInBytes(index: index) ?
      self.fileSystemEntries[index].fileOffset :
      self.fileSystemEntries[index].fileOffset << 5
    )
    let pathOffset = self.fileSystemEntries[index].nameOffset & 0x00FFFFFF

    let name = FileSystemTree.readString(
      data: self.tree, index: Int(self.namesOffset + pathOffset)
    )
    let fileCreated = FileManager.default.createFile(
      atPath: output.appending(path: "/" + name).path, contents: Data()
    )

    if fileCreated && self.filePresent(index: index) {
      let id = self.fileSystemEntries[index].contentID
      let content = tmd.contents[Int(id)]
      let size = self.fileSystemEntries[index].size

      let source = try FileHandle(forReadingFrom: path.appending(path: content.idText + ".app"))
      let destination = try FileHandle(forWritingTo: output.appending(path: "/" + name))

      if self.hasHashTree(content: content) {
        try extractHashedFile(
          source: source, destination: destination, id: id, dataOffset: 0,
          fileOffset: fileOffset, size: size, key: key
        )
      } else {
        try extractCodeFile(
          source: source, destination: destination, id: id, dataOffset: 0, 
          fileOffset: fileOffset, size: size, key: key
        )
      }
    }
  }

  func extractCodeFile(
    source: FileHandle, destination: FileHandle, id: UInt16,
    dataOffset: UInt32, fileOffset: UInt32, size: UInt32, key: Data?
  ) throws {
    guard let key else {
      throw ExtractionError.emptyKeyData
    }

    let blockSize = UInt32(0x8000)
    let readOffset = fileOffset / (blockSize * blockSize)

    let multiples = size / blockSize
    let remainder = size % blockSize > 0 ? 1 : 0
    let blocks = Int(multiples) + Int(remainder)

    let iv = [UInt8(0)] + [UInt8(id)] + Array<UInt8>(repeating: 0, count: AES.blockSize - 2)
    let cipher = try AES(key: Array<UInt8>(key), blockMode: CBC(iv: iv))
    var decryptor = try cipher.makeDecryptor()

    try source.seek(toOffset: UInt64(dataOffset + readOffset))

    let decrypted = try ((0 ... blocks).map { _ in
      let encrypted = (try source.read(upToCount: Int(blockSize))) ?? Data()
      return try decryptor.update(withBytes: encrypted.byteArray)
    }).joined() + (try decryptor.finish())

    try destination.write(contentsOf: decrypted[0 ..< Int(size)])
  }

  func extractHashedFile(
    source: FileHandle, destination: FileHandle, id: UInt16,
    dataOffset: UInt32, fileOffset: UInt32, size: UInt32, key: Data?
  ) throws {
    guard let key else {
      throw ExtractionError.emptyKeyData
    }

    let hashBlockSize = UInt32(0xFC00)
    let hashedBlockSize = UInt32(0x10000)
    let hashesSize = 0x0400
    let sha1Size = 20

    let readOffset = (fileOffset / hashBlockSize) * hashedBlockSize
    let initialSeekOffset = fileOffset - ((fileOffset / hashBlockSize) * hashBlockSize)
    let initialWriteSize = (
      size + initialSeekOffset > hashBlockSize ?
      hashBlockSize - initialSeekOffset :
      size
    )

    let multiples = max(
      (size - initialWriteSize) / hashBlockSize, 0
    )
    let remainder = (
      multiples > 0 ?
      size - (hashBlockSize * multiples) - initialWriteSize :
      initialWriteSize != size ?
      size - initialWriteSize :
      size
    )

    let blockNumbers = sequence(
      first: (fileOffset / hashBlockSize) & 0xF, next: { $0 < 15 ? $0 + 1 : 0 }
    )
    let seekOffsets = sequence(
      first: initialSeekOffset, next: { _ in 0 }
    )
    let writeSizes: [UInt32] = (
      (initialWriteSize == size ? [] : [initialWriteSize]) +
      Array(repeating: hashBlockSize, count: Int(multiples)) +
      [remainder]
    )

    let iv0 = Array<UInt8>(repeating: 0, count: AES.blockSize)
    let cipher0 = try AES(key: Array<UInt8>(key), blockMode: CBC(iv: iv0), padding: .noPadding)

    try source.seek(toOffset: UInt64(dataOffset + readOffset))

    try zip(writeSizes, zip(blockNumbers, seekOffsets)).forEach { writeSize, offsets in
      let (blockNumber, seekOffset) = offsets
      let encrypted = (try source.read(upToCount: Int(hashedBlockSize))) ?? Data()
      let decryptedHashes = try cipher0.decrypt(encrypted[0 ..< hashesSize].byteArray)

      let iv1  = Array<UInt8>(
        decryptedHashes[0x14 * Int(blockNumber) ..< (0x14 * Int(blockNumber)) + AES.blockSize]
      )
      let cipher1 = try AES(key: Array<UInt8>(key), blockMode: CBC(iv: iv1), padding: .noPadding)
      let decryptedBlocks = try cipher1.decrypt(encrypted[hashesSize...].byteArray)

      let h0 = Array<UInt8>(
        decryptedHashes[0x14 * Int(blockNumber) ..< (0x14 * Int(blockNumber)) + sha1Size]
      )
      let hashDigest = Digest.sha1(Array<UInt8>(decryptedBlocks[0 ..< Int(hashBlockSize)]))

      if hashDigest != h0 {
        throw FileHashError.mismatch
      }

      try destination.write(
        contentsOf: decryptedBlocks[Int(seekOffset) ..< Int(seekOffset + writeSize)]
      )
    }
  }

  func isDirectory(index: Int) -> Bool {
    return self.fileSystemEntries[index].type & 0x1 != 0
  }

  func filePresent(index: Int) -> Bool {
    return self.fileSystemEntries[index].type & 0x80 == 0
  }

  func offsetInBytes(index: Int) -> Bool {
    return self.fileSystemEntries[index].flags & 0x4 != 0
  }

  func hasHashTree(content: Content) -> Bool {
    return content.type & 0x2 != 0
  }

  enum TreeParseError: Error {
    case emptyFileSystemData
  }

  enum ExtractionError: Error {
    case emptyKeyData
  }

  enum FileHashError: Error {
    case mismatch
  }
}

