import Foundation

/// The stable, Swift-facing description of a Julia execution backend.
///
/// UI and document packages depend on this module. Concrete launch, embedding,
/// transport, and C-ABI details belong to adapter modules.
public struct JuliaRuntimeDescriptor: Hashable, Codable, Sendable {
  public enum Kind: String, Hashable, Codable, Sendable {
    case process
    case embedded
    case remote
  }

  public var kind: Kind
  public var displayName: String
  public var version: String?
  public var isAvailable: Bool
  public var detail: String

  public init(
    kind: Kind,
    displayName: String,
    version: String? = nil,
    isAvailable: Bool,
    detail: String
  ) {
    self.kind = kind
    self.displayName = displayName
    self.version = version
    self.isAvailable = isAvailable
    self.detail = detail
  }
}

public struct JuliaEvaluationRequest: Hashable, Codable, Sendable {
  public var id: String
  public var source: String
  public var sourceName: String
  public var workingDirectory: URL?

  public init(
    id: String = UUID().uuidString,
    source: String,
    sourceName: String = "Julia cell",
    workingDirectory: URL? = nil
  ) {
    self.id = id
    self.source = source
    self.sourceName = sourceName
    self.workingDirectory = workingDirectory
  }
}

public struct JuliaEvaluationResult: Hashable, Codable, Sendable {
  public var requestID: String
  public var standardOutput: String
  public var standardError: String
  public var exitCode: Int32
  public var duration: TimeInterval

  public init(
    requestID: String,
    standardOutput: String,
    standardError: String,
    exitCode: Int32,
    duration: TimeInterval
  ) {
    self.requestID = requestID
    self.standardOutput = standardOutput
    self.standardError = standardError
    self.exitCode = exitCode
    self.duration = duration
  }

  public var succeeded: Bool {
    exitCode == 0
  }

  public var textualOutput: String {
    let output = standardOutput.trimmingCharacters(in: .newlines)
    let error = standardError.trimmingCharacters(in: .newlines)

    if !output.isEmpty, !error.isEmpty {
      return output + "\n\n" + error
    }
    if !output.isEmpty {
      return output
    }
    if !error.isEmpty {
      return error
    }
    return succeeded ? "Julia cell completed with no output." : "Julia cell failed."
  }
}

public protocol JuliaRuntime: Sendable {
  func descriptor() async -> JuliaRuntimeDescriptor
  func evaluate(_ request: JuliaEvaluationRequest) async throws -> JuliaEvaluationResult
}

public enum JuliaRuntimeError: Error, LocalizedError, Sendable {
  case executableNotFound(searched: [String])
  case unsupportedPlatform(String)
  case launchFailed(String)
  case evaluationFailed(exitCode: Int32, message: String)

  public var errorDescription: String? {
    switch self {
    case .executableNotFound(let searched):
      return
        "Julia is not installed or could not be found. Searched: \(searched.joined(separator: ", "))."
    case .unsupportedPlatform(let platform):
      return "The Julia process adapter is unavailable on \(platform)."
    case .launchFailed(let message):
      return "Julia could not be launched: \(message)"
    case .evaluationFailed(let exitCode, let message):
      return "Julia exited with status \(exitCode): \(message)"
    }
  }
}
