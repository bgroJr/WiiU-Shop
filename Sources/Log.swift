import Logging

struct log {
  static let logger = Logger(
    label: "wiiu-shop", factory: ShortFormatHandler.init(label:)
  )

  static func info(_ message: String) {
    self.logger.info(Logger.Message(stringLiteral: message))
  }
}

struct ShortFormatHandler: LogHandler {
  var logLevel: Logger.Level = .info
  var metadata: Logger.Metadata = [:]

  init(label: String) {}
  subscript(metadataKey key: String) -> Logger.Metadata.Value? { get { nil } set {} }

  func log(
    level: Logger.Level,
    message: Logger.Message,
    metadata: Logger.Metadata?,
    source: String,
    file: String,
    function: String,
    line: UInt
  ) {
    print("\(source) [\(level)]: \(message)")
  }
}

