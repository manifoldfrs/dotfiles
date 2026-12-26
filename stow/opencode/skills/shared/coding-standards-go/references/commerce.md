# Commerce Go guidance

Apply these checks to the payment behavior the change touches.
Use the protocol and repository rules to decide which inputs are valid.

- Parse amounts directly into the exact representation the contract uses, such as integer minor units or the repository's decimal type. Avoid intermediate binary floating-point conversions. Include cases for precision, overflow, empty input, a bare sign or decimal point, leading decimals, negative and zero amounts, whitespace, and case when the input includes an asset or currency code.
- Reuse the chain's existing parser and address equality rules. For EVM addresses, compare parsed values or use the repository helper. Preserve checksum validation where the contract requires it and use the existing typed zero-address representation.
- Use the repository's atomic claim or conditional state update so overlapping requests cannot both win the same transition. Carry the stable idempotency key to the payment provider when supported. Preserve how the workflow resolves uncertain provider outcomes before retrying. Test replay, failure, and overlapping requests on paths that can receive them, and assert the operation produces no duplicate charge or settlement.
- Validate before registering deferred state changes or performing irreversible effects. Keep protobuf annotations or documentation aligned with what the handler accepts.
- When implementing from a technical design document, check its required metrics, log fields, alerts, and runbook queries against the changed behavior.
