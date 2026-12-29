# Opto Jr

Run `optojr` from the Mac to open the agentbox Hermes CLI over SSH.
Run `hermes` for a separate local conversation.
Only agentbox runs the gateway.

DM Opto Jr in Slack or mention it in a channel it has joined.
Invite the new app to each channel where it should participate.
The owner profile uses work tools; teammates use a separate chat profile with no toolsets.
Keep the Slack member ID, workspace membership, OAuth state, tokens, schedules and profile routing on agentbox.
Never commit `.env`, `config.yaml` or OAuth files.

## Restore

Install Hermes on both machines and back up the installer’s `~/.hermes/SOUL.md` before linking the tracked files.
Run `./scripts/stow.sh profile-plan hermes bin` and review the result before `./scripts/stow.sh profile-apply hermes bin`.
Authenticate each machine separately with `hermes auth add openai-codex --browser`.
Set `auth.adopt_external_logins` to `false`, `model.provider` to `openai-codex`, `model.default` to `gpt-6.3-astra` and `agent.service_tier` to `fast` with `hermes config set`.
OpenCode uses `openai/gpt-6.3-astra-fast` for implementation.

Before enabling Slack on a new host, configure the owner allowlist and private DM destination.
Create the `team` profile without skills, disable tools and memory, and restrict slash commands to the owner.
Enable gateway multiplexing and route the owner’s Slack ID to `default` and all other Slack senders to `team`.
Verify routing and `hermes -p team tools list --platform slack` before admitting other members.
Check `hermes mcp list` and verify account identity on each service before enabling jobs.

## Operations

Run `hermes gateway status` and `hermes cron list --all` on agentbox.
Use `hermes cron pause JOB_ID` to suspend pickup.
Only unstarted OPT issues assigned to Faris and labeled `opto-jr` qualify.
Remove the label before pickup to opt out.
For work already underway, check the reported OpenCode session in Rex before making changes.
The existing GitHub review runner remains independent.
