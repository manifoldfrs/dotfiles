export async function watchSkillCommands(ctx, signal) {
  let registration

  async function refresh() {
    // Read the registry without our aliases so existing commands always win.
    await registration?.dispose()
    const [commands, skills] = await Promise.all([ctx.command.list(), ctx.skill.list()])
    const reserved = new Set(commands.data.map(command => command.name))
    const aliases = skills.data.filter(skill => !reserved.has(skill.id))

    registration = await ctx.command.transform(editor => {
      for (const { id, description } of aliases) {
        editor.add({
          name: id,
          description,
          async execute({ sessionID, prompt, delivery }) {
            await ctx.session.prompt({
              ...prompt,
              sessionID,
              delivery,
              skills: [{ id }, ...(prompt.skills ?? []).filter(skill => skill.id !== id)],
            })
          },
        })
      }
    })
  }

  // On hot reload 2.6.7 may emit only provider/model updates after discovery.
  let initialized = false
  const types = ["skill.updated", "command.updated", "model.updated"]

  for await (const event of ctx.event.subscribe({ types, signal })) {
    if (event.location?.directory !== ctx.location.directory) continue

    if (initialized && event.type !== "skill.updated") continue

    initialized = true
    await refresh()
  }
}
