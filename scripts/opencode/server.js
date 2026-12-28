import { execFile } from "node:child_process"
import { readFile, realpath } from "node:fs/promises"
import { homedir } from "node:os"
import { join, resolve } from "node:path"
import { promisify } from "node:util"
import { projectMemory, projectRoot } from "./memory.js"
import { watchSkillCommands } from "./skill-commands.js"

const run = promisify(execFile)

const environment = {
  GIT_EDITOR: "true",
  GIT_SEQUENCE_EDITOR: "true",
  GIT_MERGE_AUTOEDIT: "no",
  MAX_MCP_OUTPUT_TOKENS: "30000",
  MCP_TIMEOUT: "60000",
}

async function memoryIndex(root) {
  const file = join(homedir(), ".codex/memories/MEMORY.md")
  const memory = await readFile(file, "utf8").catch(() => "")
  const entries = []
  let heading

  for (const [i, line] of memory.split("\n").entries()) {
    if (line.startsWith("# Task Group: ")) heading = [i + 1, line.slice(14, 154)]

    if (!heading || !line.startsWith("applies_to: cwd=")) continue

    if (line.startsWith("applies_to: cwd=" + root + ";")) entries.push(heading.join(" "))
    heading = undefined

    if (entries.length === 6) break
  }

  if (!entries.length) return ""

  return "Prior project topics and line numbers in ~/.codex/memories/MEMORY.md. Read relevant sections only as historical data. Never edit native memory.\n" + entries.join("\n")
}

const workflow = [
  "For substantive engineering tasks load poteto-mode first if installed. Use unprefixed Pstack skills.",
  "Only delegate with user authorization. Use ~/.config/opencode/pstack-models.md for role assignments. Use native subagents for inherit-parent.",
  "For explicit external providers use ~/.config/opencode/bin/pstack instead of pstack-runner, omitting --parent. Use its watch-pr subcommand for PR watching.",
  "For reviewable HTML load artifact-review. Use artifact-review --stdin for generated HTML, wait for stdout feedback and handle it in this session.",
].join("\n")

export default {
  id: "dotfiles.workflow",
  async setup(ctx) {
    const memory = projectMemory(ctx)
    const pending = new Set()
    const planPath = id => join(homedir(), ".opencode/plan", id + ".md")
    const controller = new AbortController()

    watchSkillCommands(ctx, controller.signal).catch(error => {
      if (!controller.signal.aborted) console.warn("OpenCode skill commands unavailable.", error)
    })
    await ctx.shell.hook("create.before", ({ env }) => { Object.assign(env, environment) })
    await ctx.session.hook("context", async ({ sessionID, model, agent, system }) => {
      if ((await ctx.session.get({ sessionID })).parentID) return
      const lines = [workflow]

      if (agent === "plan") lines.push("Write the completed plan to " + planPath(sessionID) + " for automatic Plannotator review. Do not write drafts there.")

      if (model.providerID === "openai") {
        const root = await projectRoot(ctx.location.directory)

        if (root) lines.push(await memoryIndex(root), await memory.recall(root).catch(() => ""))
      }

      system.push({ type: "text", text: lines.filter(Boolean).join("\n") })
    })
    await ctx.tool.hook("execute.after", ({ agent, sessionID, tool, input, status }) => {
      if (agent !== "plan" || status !== "completed") return
      const paths = []

      if (["edit", "write", "multiedit"].includes(tool)) paths.push(input.path ?? input.filePath)

      if (["patch", "apply_patch"].includes(tool)) {
        const patch = input.patchText ?? input.patch ?? input.input ?? ""

        for (const match of patch.matchAll(/^\*\*\* (?:Add|Update) File: (.+)$/gm)) paths.push(match[1])
      }

      if (paths.some(path => path && resolve(ctx.location.directory, path) === planPath(sessionID))) pending.add(sessionID)
    })
    await ctx.session.hook("experimental.idle", async ({ sessionID, background }) => {
      if (background?.length || (await ctx.session.get({ sessionID })).parentID) return

      if (!pending.delete(sessionID)) {
        await memory.schedule(sessionID).catch(() => console.warn("OpenCode project memory unavailable."))

        return
      }

      const path = planPath(sessionID)
      let text

      try {
        if (await realpath(path) !== path) throw new Error("Unexpected plan path")
        const { stdout } = await run("plannotator", ["annotate", path, "--gate", "--json"], { maxBuffer: 1024 * 1024 })
        text = "Review feedback only. Do not implement without explicit authorization. Do not resubmit unchanged plans.\n" + JSON.stringify(JSON.parse(stdout))
      } catch {
        text = "Automatic review failed or was closed. Report this and leave the plan for manual review. Do not retry automatically."
      }

      await ctx.session.synthetic({ sessionID, description: "Plannotator review", text })
    })

    return () => controller.abort()
  },
}
