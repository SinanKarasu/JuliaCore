import Foundation

public enum JuliaExecutableLocator {
  public static func locate(explicitURL: URL? = nil) -> URL? {
    firstExecutable(in: candidateURLs(explicitURL: explicitURL))
  }

  public static func candidateURLs(explicitURL: URL? = nil) -> [URL] {
    var candidates: [URL] = []

    if let explicitURL {
      candidates.append(explicitURL)
    }

    let environment = ProcessInfo.processInfo.environment
    if let configured = environment["JULIA_EXECUTABLE"], !configured.isEmpty {
      candidates.append(URL(fileURLWithPath: configured))
    }

    if let path = environment["PATH"] {
      candidates.append(
        contentsOf:
          path
          .split(separator: ":")
          .map { URL(fileURLWithPath: String($0), isDirectory: true) }
          .map { $0.appendingPathComponent("julia") })
    }

    let home = FileManager.default.homeDirectoryForCurrentUser
    candidates.append(home.appendingPathComponent(".juliaup/bin/julia"))
    candidates.append(URL(fileURLWithPath: "/opt/homebrew/bin/julia"))
    candidates.append(URL(fileURLWithPath: "/usr/local/bin/julia"))

    var seen: Set<String> = []
    return candidates.filter { seen.insert($0.standardizedFileURL.path).inserted }
  }

  private static func firstExecutable(in candidates: [URL]) -> URL? {
    candidates.first {
      FileManager.default.isExecutableFile(atPath: $0.path)
    }
  }
}
