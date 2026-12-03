---
name: coding-standards-go
description: Go coding standards for behavior-preserving refactors, implementation, review, and test design. Use when working on Go packages, APIs, errors, concurrency, or tests.
---

# Go coding standards

Use the repository's instructions, supported Go version, and CI commands.
Keep the diff focused on the requested behavior and use the standard library and existing packages before introducing dependencies or abstractions.

## Start with the contract

- Find the owning module or workspace in `go.mod` or `go.work`, the affected callers, and the checks CI runs.
- For a refactor, identify what callers observe before editing. Check relevant return values and error identities, wire or stored data, side effects, and ordering or cancellation guarantees.
- Run the existing checks for the affected behavior before a risky refactor. Add a focused characterization test when an important contract lacks coverage or a regression is hard to detect.
- Migrate internal callers together. Preserve supported exports, public interface method sets, recognizable errors, and wire and stored formats in a refactor, including for consumers outside the repository.
- For an authorized API change, prefer a compatible addition or deprecation path. Flag breaking changes to a published v1+ module for a new major version or module path.

## Package design and types

- Keep cohesive logic together. Extract a helper or package when it owns a meaningful decision, invariant, or boundary. Use an unexported name for package-local code or an `internal` package for APIs shared only within the intended import tree.
- Return concrete types by default. Define small interfaces where callers use them, when the caller needs interchangeable implementations. Reuse standard interfaces when they fit.
- Prefer clear package-qualified names, early returns, and straightforward control flow. Keep the normal path shallow and extract decisions by what they do.
- Parse untrusted or serialized inputs at the boundary. Keep transport and storage representations at their owning boundaries and keep validation rules with the types or operations that own them.
- Represent absence explicitly when it differs from a valid zero or empty result. Use `(value, ok)` for an ordinary miss where callers need to distinguish it. Preserve distinctions such as nil versus empty when serialization exposes them.

## Errors, resources, and concurrency

- Handle each returned error or propagate it with useful context. Use `errors.Is` and `errors.As` for supported error identities and types. Wrap with `%w` only when exposing the underlying error is part of the contract. Translate implementation errors to a domain error where the boundary defines one.
- Return errors for expected failures. Return an actual nil for success when the return type is `error`, since a typed nil pointer inside an interface compares unequal to nil.
- Pass `context.Context` first where needed and propagate effective deadlines and cancellation through I/O. Follow the caller's context unless the operation explicitly owns a separate lifetime.
- Give each resource and goroutine an owner. Establish who closes, cancels, or waits for it. Defer cleanup after successful acquisition where its scope matches the resource lifetime, and handle cleanup errors when they affect the outcome.
- Bound fan-out, protect concurrent access to shared mutable state, and provide cancellation paths for potentially blocking work. Use a database constraint or atomic storage operation for a storage invariant that must survive concurrent callers.
- Keep observability consistent with the repository. Record unexpected or actionable state at the owning boundary and keep sensitive data out of diagnostics.

## Verify the change

1. Test affected behavior through the package API or normal entry point. Use table-driven cases when several inputs exercise the same contract and keep meaningful expectations visible in the test. For a published error, assert the expected `errors.Is` or `errors.As` result as a caller would. For an HTTP handler move, use `httptest` through the registered router to check method, path, middleware, and response behavior.
2. Use the closest faithful test boundary. Prefer the real implementation where practical. Use focused fakes for external dependencies and exact interaction assertions when the call count or order is itself contractual. Use an integration test when the claim depends on database, protocol, or runtime behavior.
3. Run the repository's format, lint, build, and test checks as applicable. For a simple module with no wrapper, use `gofmt -w <changed-go-files>`, `go test ./...`, and `go vet ./...` from the module directory. Check each affected module in a multi-module repository. Run the owning generator when its inputs change, and use the repository's module maintenance command when dependencies change.
4. Match extra checks to the risk. Run `go test -race ./path/to/package` for changed concurrent paths and exercise those paths in the tests. When shutdown behavior changes, trigger cancellation or failure and assert the workers exit. Coordinate with synchronization or completion signals so the test verifies events independently of sleep durations. Use a bounded fuzz run for a changed parser when a fuzz target exists, or add a target when it covers a meaningful input invariant. Run comparable benchmarks when claiming a performance improvement.
5. Review the diff for public contract changes, unrelated churn, and weakened tests. Report exact commands with outcomes and state which checks were skipped or blocked. If the same agent mistake recurs, prefer a small regression test or an existing automated check when it can detect the mistake reliably.

## References

- Read [commerce guidance](references/commerce.md) when changing payment amounts, settlement, blockchain addresses, or payment workflow state.
- See [Go and engineering sources](references/sources.md) for the published guidance behind these rules.
