import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";

function round(t, failure) {
  const bin = mkdtempSync(join(tmpdir(), "council-test-"));
  t.after(() => rmSync(bin, { recursive: true, force: true }));
  writeFileSync(join(bin, "opencode"), `#!/bin/bash
set -e
grep -q "review snapshot" || exit 2
case "$*" in
  *"--format json --model openai/gpt-6.3-astra#high") ;;
  *"--format json --model opencode-go/kimi-k3.1-pro#max")
    case "$FAILURE" in
      quota) echo '{"type":"error","error":{"message":"429 usage limit reached SECRET"}}'; exec sleep 30 ;;
      invalid) echo '{"type":"text","part":{"text":"approved"}}'; echo '{"type":"step_finish","part":{"reason":"stop"}}'; exit 0 ;;
      truncated) echo '{"type":"text","part":{"text":"VERDICT: APPROVE\\nSCORE: 10/10"}}'; exit 0 ;;
    esac ;;
  *"--format json --model opencode-go/minimax-m4#max")
    case "$FAILURE" in
      quota) exec sleep 30 ;;
      outage) exit 1 ;;
    esac ;;
  *) exit 3 ;;
esac
echo '{"type":"text","part":{"text":"VERDICT: REQUEST_CHANGES\\nSCORE: 8.5/10\\nFix the bug."}}'
echo '{"type":"step_finish","part":{"reason":"stop"}}'
`, { mode: 0o700 });

  return spawnSync(process.execPath, ["stow/opencode/skills/council/round.mjs"], {
    input: "review snapshot",
    env: { ...process.env, PATH: `${bin}:/usr/bin:/bin`, FAILURE: failure },
    encoding: "utf8",
    timeout: 5000,
  });
}

test("Council returns all three OpenCode reviews, including change requests", t => {
  const result = round(t, "none");
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout.match(/REQUEST_CHANGES/g)?.length, 3);
  assert.match(result.stdout, /openai\/gpt-6\.3-astra#high/);
  assert.match(result.stdout, /kimi-k3\.1-pro#max/);
  assert.match(result.stdout, /minimax-m4#max/);
});

for (const [failure, warning] of [
  ["quota", /kimi.*usage or rate limit/],
  ["invalid", /kimi.*invalid verdict/],
  ["truncated", /kimi.*incomplete/],
  ["outage", /minimax.*unsuccessfully/],
]) {
  test(`Council stops without partial results on ${failure}`, t => {
    const result = round(t, failure);
    assert.equal(result.status, 1, result.error?.message);
    assert.equal(result.stdout, "");
    assert.match(result.stderr, /COUNCIL STOPPED/);
    assert.match(result.stderr, warning);
    assert.doesNotMatch(result.stderr, /SECRET/);
  });
}
