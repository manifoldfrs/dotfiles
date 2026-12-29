export function inlineSkills(text, ids) {
  const mentions = []
  const available = new Set(ids)
  const tokens = /```[\s\S]*?(?:```|$)|`[^`\n]*`?|(?<!\S)\/([\w.-]+?)(?=[.,!?;:]?(?:\s|$))/g

  for (const { index, 1: id } of text.matchAll(tokens)) {
    if (available.delete(id)) mentions.push({ id, index })
  }

  return mentions
}

function markSkills(ctx, input) {
  const marks = input.extmarks
  const typeId = marks.getTypeId("prompt-part")

  if (!typeId || !input.syntaxStyle) return
  const text = input.plainText
  const parts = marks.getAllForTypeId(typeId)

  for (const part of parts) {
    if (part.data?.inlineSkill) marks.delete(part.id)
  }

  if (!text.includes("/")) return
  const route = ctx.ui.router.current()
  const location = route.type === "session" && ctx.data.session.get(route.sessionID)?.location
  const skills = ctx.data.location.skill.list(location || ctx.data.location.default())

  if (!skills) return

  const styleId = input.syntaxStyle.getStyleId("dotfiles.inlineSkill")
    ?? input.syntaxStyle.registerStyle("dotfiles.inlineSkill", { fg: "#ff757f", bold: true })

  const attached = new Set(parts.filter(part => !part.data?.inlineSkill).map(part => part.data?.skill?.id))

  for (const { id, index } of inlineSkills(text, skills.map(skill => skill.id))) {
    if (attached.has(id)) continue
    const start = input.editBuffer.stringIndexToCellOffset(index)
    const mention = { start, end: start + id.length + 1, text: "/" + id }
    // The slash command already handles the leading skill and any command name collision.
    const data = { inlineSkill: true }

    if (index > 0) data.skill = { id, mention }
    marks.create({ start, end: mention.end, typeId, styleId, virtual: false, data })
  }
}

export function watchInlineSkills(ctx) {
  const { renderer } = ctx
  let input
  const update = () => markSkills(ctx, input)

  function focus() {
    input?.editBuffer.off("content-changed", update)
    const editor = renderer.currentFocusedEditor
    input = editor?.extmarks ? editor : undefined
    // OpenCode reads prompt-part marks in its own content change listener.
    input?.editBuffer.prependListener("content-changed", update)
  }

  focus()
  renderer.on("focused_editor", focus)

  return () => {
    renderer.off("focused_editor", focus)
    input?.editBuffer.off("content-changed", update)
  }
}
