import Foundation

struct Certificate {

  static func createTitleCertificate(directory: URL) throws {
    log.info("Creating title certificate file (.cert) ...")

    let directories = directory.pathComponents
    let downloadsPath = URL(fileURLWithPath:
      "/" + directories[1 ..< directories.count - 1].joined(separator: "/")
    )
    let cetkPath = downloadsPath.appending(path: "default-certificate/cetk")
    let cetkData = readDefaultCertificate(file: cetkPath)

    guard cetkData.count > 0 else {
      throw CertificateError.emptyCertificateData
    }

    let tmd = try TitleMetaData.parse(file: directory.appending(path: "title.tmd"))
    let populated = populateCertificateData(
      file: directory.appending(path: "title.cert"),
      certificate1: tmd.certificate1,
      certificate2: tmd.certificate2,
      authority: cetkData
    )

    guard populated else {
      throw CertificateError.populationFailed
    }

    log.info("... wrote title certificate to: \(directory.path)/title.cert")
  }

  static func readDefaultCertificate(file: URL) -> [UInt8] {
    guard FileManager.default.fileExists(atPath: file.path) else {
      return []
    }

    let defaultCertificate = FileManager.default.contents(atPath: file.path) ?? Data()

    if defaultCertificate.count < 0x350 + 0x300 {
      return []
    } else {
      return Array<UInt8>(defaultCertificate[0x350 ..< 0x350 + 0x300])
    }
  }

  static func populateCertificateData(
    file: URL, certificate1: [UInt8], certificate2: [UInt8], authority: [UInt8]
  ) -> Bool {
    let combined = certificate1 + certificate2 + authority
    return FileManager.default.createFile(atPath: file.path, contents: Data(combined))
  }

  enum CertificateError: Error {
    case emptyCertificateData
    case populationFailed
  }
}

