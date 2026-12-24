import { execFile } from "node:child_process"
import { promisify } from "node:util"

const run = promisify(execFile)

export default {
  id: "dotfiles.workflow",
  setup(ctx) {
    const block = process.env.REX_BLOCK
    if (!block) return
    let last
    return ctx.data.on("session.renamed", async ({ data: { sessionID, title } }) => {
      const current = () => {
        const route = ctx.ui.router.current()
        return route.type === "session" && route.sessionID === sessionID && ctx.data.session.root(sessionID) === sessionID
      }
      if (!current()) return
      const words = title.toLowerCase().match(/[a-z0-9]+/g)?.slice(0, 4)
      if (!words || words.length < 2) return
      const name = words.join("-")
      try {
        const { stdout } = await run("rex", ["session", "inspect", block, "--json"])
        const { label } = JSON.parse(stdout)
        if (label && label !== last && !/^(session[- ]?\d*|opencode|codex|shell)$/i.test(label)) return
        if (!current() || label === name) return
        await run("rex", ["session", "rename", block, name])
        last = name
      } catch {
        // A detached Rex client must not interrupt the session.
      }
    })
  },
}
