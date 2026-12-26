#!/usr/bin/env python3
import argparse
import json
import os
import platform
import re
import shlex
import shutil
import subprocess
import sys
import threading
from pathlib import Path

if sys.version_info < (3, 11):
    sys.exit("dotfiles needs Python 3.11 or newer for TOML support")
import tomllib

sys.dont_write_bytecode = True
import codex_config

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home()
PROFILES = ROOT / "profiles"
HOST = {"Darwin": "macbook", "Linux": "agentbox"}.get(platform.system())
STOW = ROOT / "scripts/stow.sh"
PSTACK = "pstack@open-pstack"
MARKET = "https://github.com/ericlitman/open-pstack"


def read_profile(name):
    return tomllib.loads((PROFILES / f"{name}.toml").read_text())


def run(*args, cwd=HOME, timeout=10):
    return subprocess.run(
        args,
        cwd=cwd,
        capture_output=True,
        text=True,
        timeout=timeout,
        env=dict(os.environ, LC_ALL="C", GIT_OPTIONAL_LOCKS="0"),
    )


def probe(*args, cwd=HOME):
    try:
        result = run(*args, cwd=cwd)
    except (OSError, subprocess.TimeoutExpired):
        return ""
    return result.stdout.strip() if result.returncode == 0 else ""


def version(tool):
    flag = {"go": "version", "rex": "version", "tailscale": "version", "xcodebuild": "-version"}.get(
        tool, "--version"
    )
    output = probe(tool, flag)
    match = re.search(r"\d+\.\d+(?:\.\d+)?(?:[-.][\w.-]+)?", output)
    return match[0] if match else ""


def stow_plan(packages):
    result = run(STOW, "profile-plan", *packages, cwd=ROOT, timeout=60)
    output = result.stdout + result.stderr
    if result.returncode:
        raise ValueError("Stow plan failed\n" + output.strip())
    return sorted(re.findall(r"^(?:RE)?LINK: (.+?) => ", output, re.MULTILINE))


def plugin_plan(app, config, report):
    base = HOME / f".{app}"
    if app == "codex":
        enabled = config.get("plugins", {}).get(PSTACK, {}).get("enabled")
        source = base / ".tmp/marketplaces/open-pstack"
        add = ["codex", "plugin", "marketplace", "add", MARKET, "--ref", "main"]
        install = ["codex", "plugin", "add", PSTACK]
    else:
        settings = base / "settings.json"
        if not settings.exists():
            settings = ROOT / "stow/claude/.claude/settings.json"
        data = json.loads(settings.read_text())
        enabled = data.get("enabledPlugins", {}).get(PSTACK)
        source = base / "plugins/marketplaces/open-pstack"
        add = ["claude", "plugin", "marketplace", "add", "ericlitman/open-pstack", "--scope", "user"]
        install = ["claude", "plugin", "install", PSTACK, "--scope", "user"]
    label = f"{app}.pstack"
    cache = base / "plugins/cache/open-pstack/pstack"
    versions = sorted(
        p.parents[2].name
        for p in cache.glob("*/skills/poteto-mode/SKILL.md")
        if re.fullmatch(r"[\w.-]+", p.parents[2].name)
    )
    if enabled is False:
        report[label] = ["LOCAL", "disabled"]
        return []
    if versions and enabled:
        report[label] = ["PASS", ", ".join(versions)]
        return []
    if not shutil.which(app):
        report[label] = ["WARN", f"install {app} first"]
        return []
    return [install] if source.is_dir() else [add, install]


def project_checks(report, project, pnpm):
    spec = read_profile(f"projects/{project}")
    checkout = HOME / spec["directory"]
    origin = probe("git", "remote", "get-url", "origin", cwd=checkout)
    remote = re.fullmatch(r"(?:git@github\.com:|https://github\.com/|ssh://git@github\.com/)(.+)", origin)
    if not remote or remote[1].removesuffix(".git") != spec["repository"]:
        report[project] = ["FAIL", "missing checkout or unexpected origin"]
        return
    head = probe("git", "rev-parse", "--short=10", "HEAD", cwd=checkout)
    report[f"{project}.commit"] = ["PASS", head] if head else ["FAIL", "no HEAD"]
    changes = run("git", "status", "--porcelain", cwd=checkout, timeout=20)
    if changes.returncode:
        report[f"{project}.files"] = ["FAIL", "git status failed"]
    elif changes.stdout:
        report[f"{project}.files"] = ["WARN", f"{len(changes.stdout.splitlines())} local entries"]
    else:
        report[f"{project}.files"] = ["PASS", "clean"]

    pins = tomllib.loads((checkout / ".mise.toml").read_text())["tools"]
    package = json.loads((checkout / "package.json").read_text())
    if (
        package["packageManager"] != f'pnpm@{pins["pnpm"]}'
        or package["engines"]["node"] != f'{pins["node"]}.x'
    ):
        report[f"{project}.pins"] = ["FAIL", "package.json differs from .mise.toml"]
    go = re.search(r"^go ([0-9.]+)$", (checkout / "go.mod").read_text(), re.M)
    if not go:
        raise ValueError("Missing go.mod version")
    output = probe("/bin/bash", "-lc", "node -v", cwd=checkout)
    node = output[1:] if re.fullmatch(r"v\d+\.\d+\.\d+", output) else ""
    golang = version("go")
    go_ok = re.fullmatch(r"[0-9.]+", golang) and tuple(map(int, golang.split("."))) >= tuple(
        map(int, go[1].split("."))
    )
    for tool, found, expected, ok in (
        ("node", node, pins["node"], node.split(".")[0] == pins["node"]),
        ("pnpm", pnpm, pins["pnpm"], pnpm == pins["pnpm"]),
        ("go", golang, go[1], go_ok),
    ):
        report[f"{project}.{tool}"] = (
            ["PASS", found] if ok else ["FAIL", f"{found or 'missing'}, need {expected}"]
        )
    pg = probe("pg_isready", "-h", "127.0.0.1", "-p", str(spec["postgres_port"]), "-t", "2")
    redis = probe("redis-cli", "-h", "127.0.0.1", "-p", str(spec["redis_port"]), "ping")
    for name, ok in (("postgres", bool(pg)), ("redis", redis == "PONG")):
        port = spec[f"{name}_port"]
        report[f"{project}.{name}"] = ["PASS" if ok else "FAIL", f"127.0.0.1:{port}"]


def login_has_keys(keys):
    if not keys:
        return True
    if not all(re.fullmatch(r"[A-Za-z_][A-Za-z_0-9]*", key) for key in keys):
        return False
    check = "for key do [[ -n ${!key:-} ]] || exit 1; done"
    return run("/bin/bash", "-lc", check, "bash", *keys).returncode == 0


def hook_status():
    server = subprocess.Popen(
        ["codex", "app-server", "--listen", "stdio://"],
        cwd=HOME,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )

    def send(message):
        print(json.dumps(message), file=server.stdin, flush=True)

    def request(number, method, params):
        send({"id": number, "method": method, "params": params})
        for line in server.stdout:
            response = json.loads(line)
            if response.get("id") == number:
                return response["result"]
        raise ValueError("Missing app-server response")

    # Keep stdin open until hooks/list returns. EOF cancels pending app-server requests.
    timeout = threading.Timer(10, server.kill)
    timeout.start()
    try:
        with server:
            request(
                1,
                "initialize",
                {
                    "clientInfo": {"name": "dotfiles", "version": "1"},
                    "capabilities": {"experimentalApi": True},
                },
            )
            send({"method": "initialized"})
            entry = request(2, "hooks/list", {"cwds": [str(HOME)]})["data"][0]
    finally:
        timeout.cancel()
    if entry.get("errors"):
        return ["WARN", "check errors in /hooks"]
    active = [hook for hook in entry["hooks"] if hook["enabled"]]
    if not active:
        return ["WARN", "no enabled hooks in /hooks"]
    pending = sum(hook["trustStatus"] not in ("trusted", "managed") for hook in active)
    if pending:
        return ["WARN", f"{pending} need review in /hooks"]
    return ["PASS", f"{len(active)} trusted or managed"]


def codex_checks(profile, config, report):
    for label, command in (
        ("login", ["login", "status"]),
        ("config", ["app-server", "--print-startup-config"]),
    ):
        try:
            ok = run("codex", *command).returncode == 0
        except (OSError, subprocess.TimeoutExpired):
            ok = False
        report[f"codex.{label}"] = ["PASS", "ok"] if ok else ["FAIL", "run codex " + " ".join(command)]
    hooks = config.get("features", {}).get("hooks")
    if hooks is False:
        report["codex.hooks"] = ["WARN", "disabled locally"]
    elif hooks:
        try:
            report["codex.hooks"] = hook_status()
        except (OSError, ValueError, TypeError, AttributeError, KeyError, IndexError):
            report["codex.hooks"] = ["WARN", "could not check /hooks"]
        definitions = json.loads((ROOT / "stow/codex/.codex/hooks.json").read_text())
        groups = (group for event in definitions["hooks"].values() for group in event)
        for hook in (item for group in groups for item in group["hooks"]):
            path = shlex.split(hook["command"])[0]
            if path.startswith("~/") and not os.access(os.path.expanduser(path), os.X_OK):
                report[path] = ["FAIL", "missing hook executable"]
    for key in ("model", "model_reasoning_effort"):
        value = config.get(key)
        if value and re.fullmatch(r"[\w.-]+", value):
            report[f"codex.{key}"] = ["LOCAL", value]
    for name in profile["servers"]:
        server = config.get("mcp_servers", {}).get(name)
        if server is None:
            continue
        required = server.get("env_vars", []) + list(server.get("env_http_headers", {}).values())
        label = f"mcp.{name}"
        if server.get("enabled") is False:
            report[label] = ["LOCAL", "disabled"]
        elif not login_has_keys(required):
            report[label] = ["WARN", "missing login shell variable"]
        elif server.get("command") and not shutil.which(os.path.expanduser(server["command"])):
            report[label] = ["FAIL", "missing executable"]
        else:
            report[label] = ["PASS", "configured"]


def diagnose(profile, config, report, project):
    # Stow's dry run only visits sources that still exist in the checkout.
    for name in profile["link_dirs"]:
        directory = HOME / name
        if directory.is_symlink() or not directory.is_dir():
            continue
        for link in directory.iterdir():
            if not link.is_symlink() or link.exists():
                continue
            target = Path(os.path.abspath(directory / link.readlink()))
            if target.is_relative_to(ROOT / "stow"):
                report[str(link.relative_to(HOME))] = ["WARN", "broken Stow link"]

    versions = {tool: version(tool) for tool in profile["tools"] + profile["optional"]}
    for tool, value in versions.items():
        level = "WARN" if tool in profile["optional"] else "FAIL"
        report[tool] = ["PASS", value] if value else [level, "missing or unresponsive"]
    if versions["claude"]:
        auth = probe("claude", "auth", "status", "--json")
        logged_in = auth and json.loads(auth).get("loggedIn")
        report["claude.login"] = (
            ["PASS", "signed in"] if logged_in else ["WARN", "check claude auth status"]
        )
    if probe("rex", "config", "check", HOME / ".config/rex/init.lua"):
        report["rex.config"] = ["PASS", "valid"]
    else:
        report["rex.config"] = ["FAIL", "run rex config check"]
    codex_checks(profile, config, report)
    if project:
        project_checks(report, project, versions["pnpm"])


def local(action, project):
    profile = read_profile("shared")
    for key, items in read_profile(HOST).items():
        profile[key].extend(items)
    if Path(os.getenv("CODEX_HOME", HOME / ".codex")).resolve() != (HOME / ".codex").resolve():
        raise ValueError("Profiles manage ~/.codex only. Check CODEX_HOME.")
    report = {}
    links = stow_plan(profile["packages"])
    for link in links:
        report[link] = ["ADD", "link"]
    if not links:
        report["stow"] = ["PASS", "links and shared skills"]
    config = HOME / ".codex/config.toml"
    result = codex_config.plan(config, ROOT / "stow/codex/.codex/config.toml", profile["servers"])
    before, after, additions, overrides = result
    for key in additions:
        report[f"config.{key}"] = ["ADD", "template"]
    for key in overrides:
        report[f"config.{key}"] = ["LOCAL", "preserve override"]
    current = tomllib.loads(before.decode()) if before else {}
    commands = []
    for app in profile["plugins"]:
        commands.extend(plugin_plan(app, current, report))
    for command in commands:
        report[shlex.join(command)] = ["ADD", "plugin command"]
    if action == "apply" and (links or additions or commands):
        for key, (state, detail) in report.items():
            if state == "ADD":
                print(f"ADD    {key}  {detail}", flush=True)
        result = run(STOW, "profile-apply", *profile["packages"], cwd=ROOT, timeout=120)
        if result.returncode:
            raise ValueError("Stow failed\n" + result.stdout + result.stderr)
        if additions:
            codex_config.install(config, before, after)
        for command in commands:
            subprocess.run(command, cwd=HOME, check=True, timeout=120)
        return local("plan", None)
    if action == "doctor":
        report["dotfiles"] = ["PASS", probe("git", "rev-parse", "--short=10", "HEAD", cwd=ROOT)]
        diagnose(profile, current, report, project)
    return report


def remote(action, project):
    command = 'cd "$HOME/code/personal/dotfiles" && '
    if action == "apply":
        rev = probe("git", "rev-parse", "HEAD", cwd=ROOT)
        if not re.fullmatch("[0-9a-f]{40}", rev):
            raise ValueError("Cannot confirm local revision")
        command += (
            f'{{ test "$(git rev-parse HEAD)" = {rev} && '
            "git diff --quiet HEAD -- profiles scripts stow || "
            '{ echo "Review agentbox dotfiles drift before applying" >&2; exit 1; }; } && '
        )
    command += f"exec ./scripts/dotfiles.py {action}"
    if project:
        command += " --project " + shlex.quote(project)
    ssh = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=8", "agentbox"]
    if action == "snapshot":
        result = subprocess.run([*ssh, command], stdout=subprocess.PIPE, text=True, check=True, timeout=120)
        return json.loads(result.stdout)
    return subprocess.run([*ssh, command], timeout=360).returncode


def main():
    parser = argparse.ArgumentParser(description="Inspect and reconcile this machine or agentbox.")
    parser.add_argument("action", choices=["doctor", "plan", "apply", "diff", "snapshot"])
    parser.add_argument("target", nargs="?", choices=["agentbox"])
    parser.add_argument("--project", choices=["opto2"])
    args = parser.parse_args()
    if not HOST:
        parser.error("Only macOS and Linux are supported")
    if args.project and args.action not in ("doctor", "diff", "snapshot"):
        parser.error("--project is for doctor and diff")
    if args.action == "diff":
        if HOST != "macbook" or not args.target:
            parser.error("Run dotfiles diff agentbox on the Mac")
        here = local("doctor", args.project)
        there = remote("snapshot", args.project)
        print(f'{"Check":38} {"macbook":29} agentbox')
        for key in sorted(here.keys() | there.keys()):
            if here.get(key) != there.get(key):
                left = " ".join(here.get(key, ["-"]))
                right = " ".join(there.get(key, ["-"]))
                print(f"{key:38} {left:29} {right}")
        return 0
    if args.target and HOST != args.target:
        return remote(args.action, args.project)
    if args.action == "snapshot":
        print(json.dumps(local("doctor", args.project)))
        return 0
    print(f"{HOST} · {args.action}", flush=True)
    report = local(args.action, args.project)
    for key, (state, detail) in report.items():
        print(f"{state:5}  {key:35} {detail}")
    changes = sum(state == "ADD" for state, _ in report.values())
    print(f"{changes} pending changes")
    return int(
        any(state == "FAIL" for state, _ in report.values()) or (changes > 0 and args.action != "plan")
    )


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (
        tomllib.TOMLDecodeError,
        json.JSONDecodeError,
        UnicodeError,
        KeyError,
        TypeError,
        AttributeError,
    ):
        sys.exit(
            "dotfiles: invalid configuration or unexpected command output. Check the TOML and JSON inputs."
        )
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f"dotfiles: {error}")
