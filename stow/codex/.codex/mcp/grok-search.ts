import { execFile } from 'node:child_process'
import { existsSync } from 'node:fs'
import { mkdtemp, rm, writeFile } from 'node:fs/promises'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { promisify } from 'node:util'
import type { XaiSearchRequest } from '../../../../mcp/xai-search/xai-request.ts'

const execute = promisify(execFile)
const searchVariants = { x_search: 'XSearch', web_search: 'WebSearch' } as const

interface SearchEvent {
  type?: string
  toolCallId?: string
  toolName?: string
  status?: string
  data?: string
  stopReason?: string
  rawInput?: { variant?: string; backend?: boolean }
  content?: { content?: { text?: string } }[]
}

function readSearchResult(stdout: string, tools: (keyof typeof searchVariants)[]) {
  let events: SearchEvent[]
  try {
    events = stdout.trim().split('\n').map(line => JSON.parse(line))
  } catch {
    throw new Error('Grok returned an invalid search event stream.')
  }
  const last = events.at(-1)
  if (last?.type !== 'end' || (last.stopReason !== 'EndTurn' && last.stopReason !== 'end_turn')) {
    throw new Error('Grok did not finish its search.')
  }

  for (const tool of tools) {
    const calls = events.filter(event =>
      event.type === 'tool_call' && (event.toolName === tool
        || (event.rawInput?.backend === true && event.rawInput.variant === searchVariants[tool])),
    )
    const updates = events.filter(event => event.type === 'tool_call_update'
      && calls.some(call => call.toolCallId && call.toolCallId === event.toolCallId))
    if (calls.some(call => call.status === 'completed') || updates.some(update => update.status === 'completed')) continue
    if (tool === 'x_search' && updates.some(update => update.status === 'failed' && update.content?.some(
      item => item.content?.text === 'X search is not available for this account.',
    ))) throw new Error('X search is not available for the account signed in to Grok Build.')
    throw new Error(`Grok did not report a completed ${tool} call.`)
  }

  const text = events.filter(event => event.type === 'text').map(event => event.data ?? '').join('').trim()
  if (!text) throw new Error('Grok returned an empty search result.')
  return text
}

export async function runGrokSearch(request: XaiSearchRequest<string | undefined>, signal: AbortSignal) {
  if (request.maxOutputTokens !== undefined || request.tools.some(tool => Object.keys(tool).length > 1)) {
    throw new Error('Exact filters and output-token limits require the xAI API route. Remove those options to use the Grok sign-in.')
  }

  const userHome = homedir()
  const grokHome = process.env.GROK_HOME ?? join(userHome, '.grok')
  const installed = join(grokHome, 'bin', 'grok')
  const executable = existsSync(installed) ? installed : 'grok'
  const tools = request.sources.map(source => source === 'x' ? 'x_search' : 'web_search')
  const args = [
    '--no-auto-update', '--no-memory', '--no-subagents', '--sandbox', 'read-only',
    '--permission-mode', 'dontAsk', '--output-format', 'streaming-json',
    '--tools', tools.map(tool => tool === 'x_search' ? 'XSearch' : tool).join(','),
    '--deny', 'MCPTool(*)',
  ]
  if (request.model !== undefined) args.push('--model', request.model)
  if (request.maxTurns !== undefined) args.push('--max-turns', String(request.maxTurns))

  const cwd = await mkdtemp(join(tmpdir(), 'codex-xai-search-'))
  try {
    const prompt = join(cwd, 'query.txt')
    await writeFile(prompt, [
      `Use these search tools: ${tools.join(', ')}. Cite the source URLs in your answer.`,
      '', request.query,
    ].join('\n'), { mode: 0o600 })
    args.push('--prompt-file', prompt)
    let stdout: string
    try {
      ({ stdout } = await execute(executable, args, {
        cwd, signal, timeout: 300_000,
        env: { HOME: userHome, GROK_HOME: grokHome, PATH: process.env.PATH },
      }))
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        throw new Error('Install Grok Build and run grok login to enable subscription X search.')
      }
      if (signal.aborted) throw error
      throw new Error('Grok Build did not complete. Check grok login and model availability.')
    }
    return readSearchResult(stdout, tools)
  } finally {
    await rm(cwd, { recursive: true, force: true })
  }
}
