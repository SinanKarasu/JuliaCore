# Architecture

The package separates capability from mechanism:

```text
SwiftUI / notebook / DiffLang
             |
        JuliaRuntime
             |
    +--------+----------+----------------+
    |                   |                |
process adapter   persistent worker   future embedded/remote adapters
```

`JuliaCore` defines the protocol and value types. It must remain usable without
Julia being installed and must not expose a platform launch API.

`JuliaProcessRuntime` is a concrete macOS mechanism. It locates Julia, sends
source through standard input, captures output without Terminal, and returns a
structured result. The current one-process-per-evaluation lifecycle is
intentional: it establishes a reliable executable-cell seam before session
state and transport protocols are designed.

DiffLang adapts this protocol through its own language-neutral `CellEvaluator`
boundary. Neither package owns the other one's document or UI model.
