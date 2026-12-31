import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createInterface } from "node:readline";

const reviewers = [
  "openai/gpt-6.3-astra#high",
  "opencode-go/kimi-k3.1-pro#max",
  "opencode-go/deepseek-v4.1-flash#high",
];

const timeoutMinutes = 15;
const brief = readFileSync(0, "utf8").trim();

if (!brief) throw new Error("Council stopped: empty review brief");

const prompt = `${brief}

Review only the supplied material. Do not use tools or edit files.
Start with exactly two lines, replacing placeholders:
VERDICT: APPROVE or REQUEST_CHANGES (choose one)
SCORE: <number from 0 to 10>/10
Then explain your findings with evidence and minimal fixes, or state there are none.`;

const cwd = mkdtempSync(join(tmpdir(), "council-"));
const running = new Map();
const limit = /quota|rate[ _-]?limit|usage limit|allowance|insufficient (credits|balance)|too many requests|\b429\b/i;

function review(model) {
  return new Promise((resolve, reject) => {
    const child = spawn("opencode", ["run", "--standalone", "--archived", "--agent", "plan",
      "--format", "json", "--model", model], { cwd, detached: true });

    running.set(child, model);
    let diagnostics = "";
    let reply = "";
    let finished = false;

    function fail(reason, detail = "") {
      if (limit.test(detail)) {
        reason = "usage or rate limit reached. Check usage and reset time";
      }

      reject(new Error(`${model}: ${reason}`));
    }

    child.on("error", error => fail(`cannot run OpenCode (${error.code})`));
    child.stdin.on("error", error => fail(`brief delivery failed (${error.code})`));
    child.stdin.end(prompt);
    child.stderr.setEncoding("utf8");
    child.stderr.on("data", chunk => {
      diagnostics += chunk;

      if (limit.test(diagnostics)) fail("provider rate limit reached", diagnostics);
    });
    const lines = createInterface({ input: child.stdout });
    lines.on("line", line => {
      let event;

      try {
        event = JSON.parse(line);
      } catch {
        return fail("invalid OpenCode output", line);
      }

      if (event?.type === "error" || event?.error || event?.type === "retry") {
        return fail("OpenCode request failed", line);
      }

      if (event?.type === "text") reply += event.part?.text;

      if (event?.type === "step_finish") {
        if (event.part?.reason !== "stop") return fail("incomplete OpenCode response", line);
        finished = true;
      }
    });
    child.on("close", code => {
      running.delete(child);

      if (code !== 0) return fail(`OpenCode exited unsuccessfully (${code})`, diagnostics);

      if (!finished) return fail("incomplete OpenCode response", diagnostics);

      if (!/^VERDICT: (APPROVE|REQUEST_CHANGES) *\r?\nSCORE: (?:10(?:\.0+)?|[0-9](?:\.\d+)?)\/10(?:\s|$)/.test(reply.trim())) {
        return fail("missing or invalid verdict or score", reply);
      }

      resolve(`${model}\n${reply.trim()}`);
    });
  });
}

function stop() {
  for (const child of running.keys()) {
    if (!child.pid) continue;

    try {
      process.kill(-child.pid, "SIGKILL");
    } catch (error) {
      if (error.code === "ESRCH") continue;

      // macOS returns EPERM for a group whose last child has exited but hasn't been reaped.
      if (process.platform === "darwin" && error.code === "EPERM" && child.kill("SIGKILL")) continue;

      throw error;
    }
  }

  rmSync(cwd, { recursive: true, force: true });
}

process.once("SIGTERM", () => process.exit(143));

process.once("SIGINT", () => process.exit(130));

process.once("exit", stop);

const timeout = setTimeout(() => {
  console.error(`COUNCIL STOPPED: ${[...running.values()].join(", ")} timed out after ${timeoutMinutes} minutes. No approval.`);
  process.exit(1);
}, timeoutMinutes * 60_000);

try {
  const results = await Promise.all(reviewers.map(review));
  console.log(results.join("\n\n"));
} catch (error) {
  console.error(`COUNCIL STOPPED: ${error.message}. No approval. Stop work and notify the user.`);
  process.exit(1);
} finally {
  clearTimeout(timeout);
}
