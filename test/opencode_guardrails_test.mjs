import assert from "node:assert/strict"
import { mkdtempSync, rmSync, symlinkSync } from "node:fs"
import { tmpdir } from "node:os"
import { join, resolve } from "node:path"
import { test } from "node:test"
import guardrails from "../stow/opencode/.config/opencode/plugins/guardrails.js"

test("OpenCode runs the shared guardrails before tool execution", async (t) => {
  const home = mkdtempSync(join(tmpdir(), "opencode-test-"))
  const original = process.env.HOME
  t.after(() => {
    process.env.HOME = original
    rmSync(home, { recursive: true, force: true })
  })
  symlinkSync(resolve("stow/opencode/.config"), join(home, ".config"))
  process.env.HOME = home
  let before
  await guardrails.setup({
    location: { directory: home },
    tool: { hook(event, handler) {
      assert.equal(event, "execute.before")
      before = handler
    } },
  })
  before({ tool: "shell", input: { command: "git status" } })
  before({ tool: "write", input: { path: "src/index.ts" } })
  assert.throws(() => before({ tool: "shell", input: { command: "git commit --no-verify" } }), /Refusing --no-verify/)
  assert.throws(() => before({ tool: "edit", input: { path: "src/card.pb.go" } }), /generated protobuf/)
  const patchText = "*** Begin Patch\n*** Update File: src/index.ts\n*** Update File: src/card.pb.go\n*** End Patch"
  assert.throws(() => before({ tool: "patch", input: { patchText } }), /generated protobuf/)
})
