import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";

function round(t, scenario) {
  const bin = mkdtempSync(join(tmpdir(), "council-test-"));
  t.after(() => rmSync(bin, { recursive: true, force: true }));
  writeFileSync(join(bin, "opencode"), `#!/bin/bash
set -e
grep -q "review snapshot" || exit 2
case "$*" in
  *"--format json --model openai/gpt-6.3-astra#high") ;;
  *"--format json --model opencode-go/kimi-k3.1-pro#max")
    case "$SCENARIO" in
      quota) echo '{"type":"error","error":{"message":"429 usage limit reached SECRET"}}'; exec sleep 30 ;;
      invalid) echo '{"type":"text","part":{"text":"approved"}}'; echo '{"type":"step_finish","part":{"reason":"stop"}}'; exit 0 ;;
      truncated) echo '{"type":"text","part":{"text":"VERDICT: APPROVE\\nSCORE: 10/10"}}'; exit 0 ;;
    esac ;;
  *"--format json --model opencode-go/deepseek-v4.1-flash#high")
    case "$SCENARIO" in
      quota) exec sleep 30 ;;
      outage) exit 1 ;;
      SIGINT|SIGTERM) kill -s "$SCENARIO" "$PPID"; exec sleep 30 ;;
      slow)
        mkfifo "$TMPDIR/resume"
        kill -USR2 "$PPID"
        read -r < "$TMPDIR/resume" ;;
    esac ;;
  *) exit 3 ;;
esac
echo '{"type":"text","part":{"text":"VERDICT: REQUEST_CHANGES\\nSCORE: 8.5/10\\nFix the bug."}}'
echo '{"type":"step_finish","part":{"reason":"stop"}}'
`, { mode: 0o700 });

  const args = ["stow/opencode/skills/council/round.mjs"];

  if (scenario === "slow") {
    const clock = join(bin, "clock.cjs");
    writeFileSync(clock, `
const { writeFileSync } = require("node:fs");
const { mock } = require("node:test");
mock.timers.enable({ apis: ["setTimeout"] });
process.once("SIGUSR2", () => {
  mock.timers.tick(24 * 60 * 60 * 1000);
  writeFileSync(process.env.TMPDIR + "/resume", "ready\\n");
});
`);
    args.unshift("--require", clock);
  }

  const result = spawnSync(process.execPath, args, {
    input: "review snapshot",
    env: { ...process.env, PATH: `${bin}:/usr/bin:/bin`, TMPDIR: bin, SCENARIO: scenario },
    encoding: "utf8",
    timeout: 5000,
  });

  assert.ifError(result.error);
  assert.deepEqual(readdirSync(bin).filter(name => name.startsWith("council-")), [], result.stderr);

  return result;
}

test("Council returns all three reviews even when one takes a simulated day", t => {
  const result = round(t, "slow");
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout.match(/REQUEST_CHANGES/g)?.length, 3);
  assert.match(result.stdout, /openai\/gpt-6\.3-astra#high/);
  assert.match(result.stdout, /kimi-k3\.1-pro#max/);
  assert.match(result.stdout, /deepseek-v4\.1-flash#high/);
});

for (const [failure, warning] of [
  ["quota", /kimi.*usage or rate limit/],
  ["invalid", /kimi.*invalid verdict/],
  ["truncated", /kimi.*incomplete/],
  ["outage", /deepseek.*unsuccessfully/],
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

for (const [signal, status] of [["SIGINT", 130], ["SIGTERM", 143]]) {
  test(`Council cancels without partial results on ${signal}`, t => {
    const result = round(t, signal);
    assert.equal(result.status, status, result.stderr);
    assert.equal(result.stdout, "");
  });
}
