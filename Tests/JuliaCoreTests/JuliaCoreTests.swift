import Foundation
import JuliaCore
import JuliaProcessRuntime
import Testing

@Suite("JuliaCore")
struct JuliaCoreTests {
  @Test("Runtime-neutral result chooses useful textual output")
  func textualOutput() {
    let result = JuliaEvaluationResult(
      requestID: "cell-1",
      standardOutput: "4\n",
      standardError: "",
      exitCode: 0,
      duration: 0.1
    )

    #expect(result.succeeded)
    #expect(result.textualOutput == "4")
  }

  @Test("Official Julia process evaluates a cell")
  func processEvaluation() async throws {
    guard JuliaExecutableLocator.locate() != nil else {
      return
    }

    let runtime = JuliaProcessRuntime()
    let result = try await runtime.evaluate(
      JuliaEvaluationRequest(
        id: "cell-2",
        source: "n = 4\nconformal_exponent = 4 / (n - 2)",
        sourceName: "ConformalChange.jl"
      ))

    #expect(result.succeeded)
    #expect(result.textualOutput == "2.0")
  }
}
