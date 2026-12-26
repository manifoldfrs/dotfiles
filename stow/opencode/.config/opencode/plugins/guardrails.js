import { spawnSync } from "node:child_process"
import { homedir } from "node:os"
import { join, resolve } from "node:path"

export default {
  id: "dotfiles.guardrails",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", ({ tool, input }) => {
      const shell = ["shell", "bash", "exec_command"].includes(tool)
      const patch = ["patch", "apply_patch"].includes(tool)
      if (!shell && !patch && !["edit", "write", "multiedit"].includes(tool)) return

      const script = shell ? "block-dangerous-bash.sh" : "block-generated-edits.sh"
      const field = shell ? "command" : patch ? "patch" : "path"
      const value = shell ? input.command ?? input.cmd : patch ? input.patchText ?? input.patch ?? input.input : input.path ?? input.filePath
      if (typeof value !== "string" || !value) throw new Error(`Missing ${field} for ${tool}`)

      const result = spawnSync(join(homedir(), ".config/opencode/hooks", script), {
        cwd: resolve(ctx.location.directory, shell ? input.workdir ?? "." : "."),
        input: JSON.stringify({ tool_name: tool, tool_input: { [field]: value } }),
        encoding: "utf8",
        timeout: 5000,
      })
      if (result.error) throw result.error
      if (result.status !== 0) throw new Error(result.stderr.trim() || `${script} failed`)
    })
  },
}
