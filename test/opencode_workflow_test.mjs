import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { mkdirSync, mkdtempSync, realpathSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { test } from "node:test"
import { projectMemory } from "../scripts/opencode/memory.js"
import { inlineSkills } from "../scripts/opencode/inline-skills.js"
import { watchSkillCommands } from "../scripts/opencode/skill-commands.js"
import server from "../stow/opencode/.config/opencode/plugins/workflow/server.js"
import tui from "../stow/opencode/.config/opencode/plugins/workflow/tui.js"

test("skill highlighting includes the first word and skips unknown commands, paths and code", () => {
  const ids = ["bro", "code-review"]
  assert.deepEqual(inlineSkills("/poteto-mode [Pasted ~150 lines]", ["poteto-mode"]), [
    { id: "poteto-mode", index: 0 },
  ])
  assert.deepEqual(inlineSkills("Use /bro, then /code-review. /bro", ids), [
    { id: "bro", index: 4 }, { id: "code-review", index: 15 },
  ])
  assert.deepEqual(inlineSkills("/sessions /bro/file x/bro /broken `/bro` ```js\n /bro\n```", ids), [])
})

test("OpenCode exposes skills as slash commands and preserves existing commands and prompt attachments", async () => {
  const location = { directory: "/demo" }
  const skills = [{ id: "review" }, { id: "bro", description: "Simplify" }]
  const prompts = []
  const commands = []

  async function* subscribe() {
    yield { location, type: "model.updated" }
    assert.deepEqual(commands.map(command => command.name), ["bro"])
    const prompt = { text: "explain $HOME /tmp", files: [{ path: "demo" }], skills: [{ id: "other" }] }
    await commands[0].execute({ sessionID: "root", delivery: "queue", prompt })
    assert.deepEqual(prompts, [{
      ...prompt, sessionID: "root", delivery: "queue", skills: [{ id: "bro" }, { id: "other" }],
    }])
    yield { location, type: "command.updated" }
    assert.deepEqual(commands.map(command => command.name), ["bro"])
    skills.splice(0, skills.length, { id: "arena" })
    yield { location, type: "skill.updated" }
  }

  await watchSkillCommands({
    location,
    event: { subscribe },
    command: {
      list: () => ({ data: [{ name: "review" }] }),
      transform(callback) {
        callback({ add: command => commands.push(command) })

        return { dispose: () => commands.splice(0) }
      },
    },
    skill: { list: () => ({ data: skills }) },
    session: { prompt: data => prompts.push(data) },
  })
  assert.deepEqual(commands.map(command => command.name), ["arena"])
})

test("OpenCode scopes memory, plan reviews and Rex labels to their originating project and session", async t => {
  const home = realpathSync(mkdtempSync(join(tmpdir(), "workflow-")))
  const original = { ...process.env }
  Object.assign(process.env, { HOME: home, PATH: home + ":" + original.PATH, REX_BLOCK: "pane" })
  t.after(() => {
    if (!original.REX_BLOCK) delete process.env.REX_BLOCK
    Object.assign(process.env, original)
    rmSync(home, { recursive: true, force: true })
  })
  const directory = join(home, "demo")
  execFileSync("git", ["init", "-q", directory])
  mkdirSync(join(home, ".codex/memories"), { recursive: true })
  writeFileSync(join(home, ".codex/memories/MEMORY.md"), [
    "# Task Group: unrelated", "applies_to: cwd=" + directory + "2; reuse_rule=x",
    "# Task Group: previous work", "applies_to: cwd=" + directory + "; reuse_rule=x", "private body",
  ].join("\n"))
  const hooks = {}
  const hook = (name, callback) => { hooks[name] = callback }
  const results = []
  const get = ({ sessionID }) => sessionID === "child" ? { parentID: "root" } : {}
  await server.setup({
    location: { directory }, shell: { hook }, tool: { hook },
    event: { subscribe: () => [] },
    session: { hook, get, context: () => [], synthetic: data => results.push(data) },
  })
  const env = { OTHER: "keep" }
  hooks["create.before"]({ env })
  assert.deepEqual(env, {
    OTHER: "keep",
    GIT_EDITOR: "true",
    GIT_SEQUENCE_EDITOR: "true",
    GIT_MERGE_AUTOEDIT: "no",
    MAX_MCP_OUTPUT_TOKENS: "30000",
    MCP_TIMEOUT: "60000",
  })
  const event = { agent: "plan", sessionID: "root", background: [], model: { providerID: "openai" }, system: [] }
  await hooks.context(event)
  assert.match(event.system[0].text, /previous work/)
  assert.doesNotMatch(event.system[0].text, /unrelated|private body/)
  const other = { ...event, model: { providerID: "other" }, system: [] }
  await hooks.context(other)
  assert.doesNotMatch(other.system[0].text, /previous work/)
  const child = { ...event, sessionID: "child", system: [] }
  await hooks.context(child)
  assert.deepEqual(child.system, [])

  const plan = join(home, ".opencode/plan/root.md")
  mkdirSync(join(home, ".opencode/plan"), { recursive: true })
  writeFileSync(join(home, "plannotator"), '#!/bin/sh\n[ "$3 $4" = "--gate --json" ] || exit 2\necho \'{"approved":true}\'\n', { mode: 0o700 })
  const write = { ...event, tool: "write", input: { path: plan }, status: "completed" }
  hooks["execute.after"]({ ...write, status: "error" })
  hooks["execute.after"]({ ...write, agent: "build" })
  hooks["execute.after"]({ ...write, input: { path: plan + ".bak" } })
  await hooks["experimental.idle"](event)
  assert.equal(results.length, 0)
  writeFileSync(plan, "plan")
  hooks["execute.after"]({ ...write, tool: "patch", input: { patchText: "*** Add File: " + plan } })
  await hooks["experimental.idle"](child)
  await hooks["experimental.idle"](event)
  await hooks["experimental.idle"](event)
  assert.equal(results.length, 1)
  assert.equal(results[0].sessionID, "root")
  assert.match(results[0].text, /"approved":true/)
  const link = join(home, ".opencode/plan/link.md")
  symlinkSync(plan, link)
  hooks["execute.after"]({ ...write, sessionID: "link", input: { path: link } })
  await hooks["experimental.idle"]({ sessionID: "link" })
  assert.match(results[1].text, /failed/)

  writeFileSync(join(home, "rex"), `#!/bin/sh
if [ "$2" = inspect ]; then
  echo '{"label":"session-1"}'
else
  echo "$@" >> "$HOME/renamed"
fi
`, { mode: 0o700 })
  tui.setup({
    renderer: { on() {} },
    data: { on: hook, session: { root: () => "root" } },
    ui: { router: { current: () => ({ type: "session", sessionID: "root" }) } },
  })

  for (const sessionID of ["child", "root"]) {
    await hooks["session.renamed"]({ data: { sessionID, title: "Fix login redirect" } })
  }

  assert.equal(readFileSync(join(home, "renamed"), "utf8"), "session rename pane fix-login-redirect\n")
})

test("OpenCode batches private project notes, recalls them across sessions and replaces corrected topics", async t => {
  const home = realpathSync(mkdtempSync(join(tmpdir(), "memory-")))
  const original = process.env.HOME
  process.env.HOME = home
  t.after(() => {
    process.env.HOME = original
    rmSync(home, { recursive: true, force: true })
  })
  const directory = join(home, "demo")
  execFileSync("git", ["init", "-q", directory])
  const folder = join(home, ".agents/memory", directory)
  const model = { providerID: "openai", id: "gpt-6.3-astra", variant: "medium" }
  const user = { type: "user", text: "Use pnpm here." }

  const last = { id: "first", type: "assistant", model, finish: "stop", content: [
    { type: "reasoning", text: "hidden" }, { type: "text", text: "Confirmed pnpm. See file:///work/example/packages/web/scripts/test.js" },
  ] }

  const requests = []
  let text = JSON.stringify([{ topic: "Packages", note: "Use pnpm." }, { topic: "secret", note: "omitted" }])

  const ctx = {
    location: { directory },
    session: { context: () => [user, { type: "tool", text: "internal" }, last] },
    experimental: { generate: { text(input) {
      requests.push(input)

      return { text }
    } } },
  }

  let flush

  const memory = projectMemory(ctx, (callback, delay) => {
    assert.equal(delay, 90000)
    flush = callback

    return { unref() {} }
  })

  await memory.schedule("one")
  last.id = "second"
  user.text = "Keep this convention."
  await memory.schedule("two")
  assert.equal(requests.length, 0)
  await flush()
  assert.equal(requests.length, 1)
  assert.deepEqual(requests[0].model, model)
  assert.match(requests[0].prompt, /Use pnpm here/)
  assert.match(requests[0].prompt, /Keep this convention/)
  assert.doesNotMatch(requests[0].prompt, /hidden|internal/)
  const fresh = projectMemory(ctx)
  const saved = await fresh.recall(directory)
  assert.match(saved, /Use pnpm/)
  assert.doesNotMatch(saved, /omitted/)
  assert.equal(await fresh.recall(directory + "2"), "")
  text = JSON.stringify([{ topic: "packages", note: "Use bun." }])
  await memory.schedule("three")
  await flush()
  const updated = await fresh.recall(directory)
  assert.match(updated, /Use bun/)
  assert.doesNotMatch(updated, /pnpm/)
  text = "invalid output"
  await memory.schedule("four")
  await flush()
  assert.equal(await fresh.recall(directory), updated)
  flush = undefined

  for (const value of ["off the record", "password: example", "no memory"]) {
    user.text = value
    await memory.schedule("private")
  }

  user.text = "Remember our package manager."
  last.error = "failed"
  await memory.schedule("failed")
  delete last.error
  last.model = { providerID: "other" }
  await memory.schedule("other")
  last.model = model
  writeFileSync(join(folder, "opencode.off"), "")
  await memory.schedule("disabled")
  assert.equal(await fresh.recall(directory), "")
  assert.equal(flush, undefined)
})
