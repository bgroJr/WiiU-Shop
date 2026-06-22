import Foundation
import ArgumentParser

// usage: 
// swift run wiiu-shop dl <destination> <title>
// swift run wiiu-shop ex <destination>

// Wii U Title IDs found on - https://wiikeys.web.app

@main
struct WiiuShop: AsyncParsableCommand {
  static var configuration = CommandConfiguration(
    abstract: "Task Descriptions",
    discussion: """
    dl: download title from eShop CDN
    ex: extract title from .app/.h3 content files
    gt: download and extract (get) title with one combined task
    tm: show the title meta data
    de: decrypt title key and file system tree
    tk: generate title ticket
    cr: generate title certificate
    rm: remove files from previous download attempt
    """
  ) 

  @Argument(
    help: "Task to execute (two-letter name): dl, ex, gt, tm, de, tk, cr, rm",
    transform: Task.init(rawValue:)
  )
  var task: Task?

  @Argument(
    help: "Destination folder path (defaults to ~/Downloads)",
    transform: URL.init(fileURLWithPath:)
  )
  var destination: URL = URL.downloadsDirectory

  @Argument(
    help: "Title ID of eShop item (required for dl task)",
    transform: { (title: String) -> UInt64? in UInt64(title, radix: 16) }
  )
  var title: UInt64? = nil

  func run() async throws {
    switch self.task {
    case .dl: try await Networking.fetchTitle(id: title, directory: destination)
    case .ex: try FileSystemTree.extractTitle(directory: destination)
    case .gt:
      try await Networking.fetchTitle(id: title, directory: destination)
      try FileSystemTree.extractTitle(directory: destination)
    case .tm: try TitleMetaData.view(directory: destination)
    case .de: try Encryption.decryptTitle(directory: destination)
    case .tk: try Ticket.createTitleTicket(directory: destination)
    case .cr: try Certificate.createTitleCertificate(directory: destination)
    case .rm: try Networking.removePreviousFiles(directory: destination)
    default: throw CleanExit.helpRequest()
    }
  }

  enum Task: String {
    case dl = "dl"
    case ex = "ex"
    case gt = "gt"
    case tm = "tm"
    case de = "de"
    case tk = "tk"
    case cr = "cr"
    case rm = "rm"
  }
}

