import { execFile } from "node:child_process"
import { existsSync, readFileSync, watch } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"
import { promisify } from "node:util"
import { watchInlineSkills } from "./inline-skills.js"

const run = promisify(execFile)

// OpenCode 2.6 keeps pins in local TUI state and emits no session event for them.
function watchPins(ctx) {
  const directory = join(process.env.XDG_STATE_HOME || join(homedir(), ".local/state"), "opencode")

  if (!existsSync(directory)) return
  const file = join(directory, "session.json")

  function readPins() {
    try {
      const { pinned } = JSON.parse(readFileSync(file, "utf8"))

      if (Array.isArray(pinned)) return pinned
    } catch (error) {
      if (error.code === "ENOENT") return []
    }
  }

  let previous = readPins()

  const watcher = watch(directory, { persistent: false }, (_, name) => {
    if (name !== "session.json") return
    const pins = readPins()

    if (!pins) return
    const before = previous
    previous = pins

    if (!before || before.length === pins.length) return

    if (!ctx.keymap.active().some(action => action.title === "pin/unpin")) return
    const pinned = pins.length > before.length
    ctx.ui.toast.show({
      message: pinned ? "Session pinned" : "Session unpinned",
      variant: pinned ? "success" : "info",
      duration: 2000,
    })
  })

  return () => watcher.close()
}

export default {
  id: "dotfiles.workflow",
  setup(ctx) {
    const stopInline = watchInlineSkills(ctx)
    const stopPins = watchPins(ctx)
    const block = process.env.REX_BLOCK

    function stop() {
      stopInline()
      stopPins?.()
    }

    if (!block) return stop
    let last

    const stopRename = ctx.data.on("session.renamed", async ({ data: { sessionID, title } }) => {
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

    return () => {
      stop()
      stopRename()
    }
  },
}
