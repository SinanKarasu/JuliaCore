import Foundation
import JuliaCore

public struct JuliaProcessConfiguration: Hashable, Sendable {
  public var executableURL: URL?
  public var environment: [String: String]
  public var additionalArguments: [String]

  public init(
    executableURL: URL? = nil,
    environment: [String: String] = [:],
    additionalArguments: [String] = []
  ) {
    self.executableURL = executableURL
    self.environment = environment
    self.additionalArguments = additionalArguments
  }
}

/// A macOS Julia backend that runs official Julia through a controlled child
/// process. The application never opens or depends on a system Terminal.
///
/// This is intentionally an adapter, not the core interface. A later embedded
/// `libjulia` adapter can implement `JuliaRuntime` without changing clients.
public struct JuliaProcessRuntime: JuliaRuntime, Sendable {
  public let configuration: JuliaProcessConfiguration

  public init(configuration: JuliaProcessConfiguration = .init()) {
    self.configuration = configuration
  }

  public func descriptor() async -> JuliaRuntimeDescriptor {
    let candidates = JuliaExecutableLocator.candidateURLs(
      explicitURL: configuration.executableURL
    )
    guard
      let executable = JuliaExecutableLocator.locate(
        explicitURL: configuration.executableURL
      )
    else {
      return JuliaRuntimeDescriptor(
        kind: .process,
        displayName: "Julia Process Runtime",
        isAvailable: false,
        detail: "Julia executable not found. Searched \(candidates.count) locations."
      )
    }

    let version = try? await Self.version(
      executable: executable,
      environment: configuration.environment
    )
    return JuliaRuntimeDescriptor(
      kind: .process,
      displayName: "Julia Process Runtime",
      version: version,
      isAvailable: true,
      detail: executable.path
    )
  }

  public func evaluate(
    _ request: JuliaEvaluationRequest
  ) async throws -> JuliaEvaluationResult {
    #if os(macOS)
      let candidates = JuliaExecutableLocator.candidateURLs(
        explicitURL: configuration.executableURL
      )
      guard
        let executable = JuliaExecutableLocator.locate(
          explicitURL: configuration.executableURL
        )
      else {
        throw JuliaRuntimeError.executableNotFound(
          searched: candidates.map(\.path)
        )
      }

      let configuration = configuration
      return try await Task.detached(priority: .userInitiated) {
        try Self.run(
          request,
          executable: executable,
          configuration: configuration
        )
      }.value
    #else
      throw JuliaRuntimeError.unsupportedPlatform(
        ProcessInfo.processInfo.operatingSystemVersionString
      )
    #endif
  }

  #if os(macOS)
    private static func run(
      _ request: JuliaEvaluationRequest,
      executable: URL,
      configuration: JuliaProcessConfiguration
    ) throws -> JuliaEvaluationResult {
      let fileManager = FileManager.default
      let temporaryDirectory = fileManager.temporaryDirectory
        .appendingPathComponent("JuliaCore-\(UUID().uuidString)", isDirectory: true)
      try fileManager.createDirectory(
        at: temporaryDirectory,
        withIntermediateDirectories: true
      )
      defer { try? fileManager.removeItem(at: temporaryDirectory) }

      let stdoutURL = temporaryDirectory.appendingPathComponent("stdout.txt")
      let stderrURL = temporaryDirectory.appendingPathComponent("stderr.txt")
      fileManager.createFile(atPath: stdoutURL.path, contents: nil)
      fileManager.createFile(atPath: stderrURL.path, contents: nil)

      let stdoutHandle = try FileHandle(forWritingTo: stdoutURL)
      let stderrHandle = try FileHandle(forWritingTo: stderrURL)
      let input = Pipe()

      let process = Process()
      process.executableURL = executable
      process.arguments =
        [
          "--startup-file=no",
          "--history-file=no",
          "--color=no",
          "--banner=no",
        ] + configuration.additionalArguments + [
          "-e",
          evaluationDriver,
          request.sourceName,
        ]
      process.currentDirectoryURL = request.workingDirectory
      process.standardInput = input
      process.standardOutput = stdoutHandle
      process.standardError = stderrHandle

      var environment = ProcessInfo.processInfo.environment
      environment.merge(configuration.environment) { _, configured in configured }
      process.environment = environment

      let start = Date()
      do {
        try process.run()
      } catch {
        try? stdoutHandle.close()
        try? stderrHandle.close()
        throw JuliaRuntimeError.launchFailed(error.localizedDescription)
      }

      do {
        try input.fileHandleForWriting.write(contentsOf: Data(request.source.utf8))
        try input.fileHandleForWriting.close()
      } catch {
        process.terminate()
        process.waitUntilExit()
        try? stdoutHandle.close()
        try? stderrHandle.close()
        throw JuliaRuntimeError.launchFailed(
          "Could not send the cell source to Julia: \(error.localizedDescription)"
        )
      }

      process.waitUntilExit()
      try stdoutHandle.close()
      try stderrHandle.close()

      let standardOutput = try String(contentsOf: stdoutURL, encoding: .utf8)
      let standardError = try String(contentsOf: stderrURL, encoding: .utf8)
      let result = JuliaEvaluationResult(
        requestID: request.id,
        standardOutput: standardOutput,
        standardError: standardError,
        exitCode: process.terminationStatus,
        duration: Date().timeIntervalSince(start)
      )

      guard result.succeeded else {
        throw JuliaRuntimeError.evaluationFailed(
          exitCode: result.exitCode,
          message: result.textualOutput
        )
      }
      return result
    }

    private static let evaluationDriver = #"""
      source = read(stdin, String)
      result = Base.include_string(Main, source, ARGS[1])
      if result !== nothing
          show(stdout, MIME("text/plain"), result)
          println(stdout)
      end
      """#
  #endif

  private static func version(
    executable: URL,
    environment additions: [String: String]
  ) async throws -> String {
    #if os(macOS)
      return try await Task.detached {
        let pipe = Pipe()
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--version"]
        process.standardOutput = pipe
        process.standardError = pipe
        var environment = ProcessInfo.processInfo.environment
        environment.merge(additions) { _, configured in configured }
        process.environment = environment
        try process.run()
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard process.terminationStatus == 0 else {
          throw JuliaRuntimeError.launchFailed(
            String(decoding: data, as: UTF8.self)
          )
        }
        return String(decoding: data, as: UTF8.self)
          .trimmingCharacters(in: .whitespacesAndNewlines)
      }.value
    #else
      throw JuliaRuntimeError.unsupportedPlatform(
        ProcessInfo.processInfo.operatingSystemVersionString
      )
    #endif
  }
}
