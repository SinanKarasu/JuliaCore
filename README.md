# JuliaCore

`JuliaCore` is the small Swift boundary between an application and a Julia
execution backend. It deliberately contains no editor UI, document model,
`Process`, C ABI, `libjulia`, GPU, or terminal concerns.

The package currently provides two libraries:

- `JuliaCore`: requests, results, runtime metadata, errors, and the
  `JuliaRuntime` protocol.
- `JuliaProcessRuntime`: the first macOS adapter. It discovers an official
  Julia executable and evaluates source in a controlled child process without
  opening Terminal.

```swift
import JuliaCore
import JuliaProcessRuntime

let runtime = JuliaProcessRuntime()
let result = try await runtime.evaluate(
    JuliaEvaluationRequest(source: "n = 4; 4 / (n - 2)")
)
print(result.textualOutput) // 2.0
```

## Requirements

- Swift 6.4
- macOS 14 or later for the process adapter
- Julia available through `JULIA_EXECUTABLE`, `PATH`, Juliaup, Homebrew, or
  `/usr/local/bin/julia`

The runtime installed for development is Julia 1.12.7 through Juliaup.

## Design rule

Clients depend on `JuliaRuntime`, not on the way Julia happens to execute. A
persistent worker, embedded `libjulia` runtime, remote runtime, or GPU-aware
runtime can therefore be introduced as another adapter without changing a
workbench or document package.

Today each evaluation launches a fresh Julia process. That gives cells real
execution with a small and inspectable integration surface. Persistent state,
cancellation, structured MIME output, and GPU selection belong in later
session/adapter layers rather than in the core protocol prematurely.

See [Architecture](Docs/Architecture.md) and
[Julia GPU notes](Docs/MetalGPU.md).

## Testing

```sh
swift test -Xswiftc -warnings-as-errors
```

## License

JuliaCore is available under the MIT License. See [LICENSE](LICENSE).

This extracted implementation contains no source from the retired Julia
embedding experiment or from Julia itself.
