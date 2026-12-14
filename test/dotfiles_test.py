import os
import platform
import subprocess
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "scripts/dotfiles.py"


class Profiles(unittest.TestCase):
    def setUp(self):
        home = tempfile.TemporaryDirectory()
        self.addCleanup(home.cleanup)
        self.home = Path(home.name)
        self.config = self.home / ".codex/config.toml"
        self.config.parent.mkdir()
        self.bin = self.home / "tools"
        self.bin.mkdir()
        self.env = dict(HOME=str(self.home), PATH=f"{self.bin}:{os.environ['PATH']}")
        for tool in ("claude", "codex"):
            self.stub(tool, 'echo "$@" >>"$HOME/called"; exit 1')
            skill = (
                self.home / f".{tool}/plugins/cache/open-pstack/pstack/1.0.0/skills/poteto-mode/SKILL.md"
            )
            skill.parent.mkdir(parents=True)
            skill.touch()
        self.initial = b"""# local settings
model = "local-model"
model_reasoning_effort = "high"
[features]
hooks = false
[tui] # retain this comment
theme = "local"
[projects."/tmp/repo"]
trust_level = "trusted"
[plugins."pstack@open-pstack"]
enabled = true
["mcp_servers"."Ref"]
url = "https://example.invalid"
[other]
local_text = "PRIVATE_SENTINEL"
"""
        self.config.write_bytes(self.initial)

    def stub(self, tool, body):
        path = self.bin / tool
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)

    def cli(self, *args, ok=True, entry=CLI):
        result = subprocess.run(
            [entry, *args], env=self.env, cwd=self.home, capture_output=True, text=True, timeout=100
        )
        output = result.stdout + result.stderr
        self.assertNotIn("PRIVATE_SENTINEL", output)
        self.assertEqual(result.returncode == 0, ok, output)
        return output

    def test_plan_apply_and_repeat(self):
        plan = self.cli("plan")
        self.assertIn(".agents/skills/coding-standards-go", plan)
        self.assertIn("config.tui.status_line", plan)
        self.assertIn("config.mcp_servers.Ref", plan)
        self.assertIn(
            "config.mcp_servers.x.url" if platform.system() == "Darwin" else ".config/nvim/init.lua", plan
        )
        self.assertEqual(self.config.read_bytes(), self.initial)
        self.assertFalse((self.home / ".agents").exists())
        self.assertFalse((self.home / "called").exists())
        self.cli("apply")
        self.assertFalse((self.home / "called").exists())
        entry = self.home / ".local/bin/dotfiles"
        self.assertTrue(entry.samefile(CLI))
        for dest in (".agents", ".claude", ".gemini/config"):
            self.assertTrue((self.home / dest / "skills/pr/SKILL.md").is_file())
        self.assertTrue((self.home / ".config/nvim/lua/plugins/markdown-preview.lua").is_file())
        self.assertTrue((self.home / ".codex/bin/pstack_watch_pr.sh").is_file())
        data = tomllib.loads(self.config.read_text())
        self.assertEqual(data["projects"], tomllib.loads(self.initial.decode())["projects"])
        self.assertEqual(data["mcp_servers"]["Ref"], {"url": "https://example.invalid"})
        self.assertEqual("x" in data["mcp_servers"], platform.system() == "Darwin")
        self.assertIn("jev", data["mcp_servers"])
        self.assertEqual(data["model"], "local-model")
        self.assertEqual(data["model_reasoning_effort"], "high")
        self.assertFalse(data["features"]["hooks"])
        self.assertTrue(data["features"]["code_mode"])
        self.assertNotIn("memories", data["features"])
        self.assertIn("# retain this comment", self.config.read_text())
        self.assertEqual(data["tui"]["theme"], "local")
        self.assertEqual(data["tui"]["keymap"]["chat"]["increase_reasoning_effort"], "ctrl-t")
        (backup,) = self.config.parent.glob("config.toml.backup.*")
        self.assertEqual(backup.read_bytes(), self.initial)
        for file in (self.config, backup):
            self.assertEqual(file.stat().st_mode & 0o777, 0o600)
        before = self.config.stat().st_ino
        self.assertIn("0 pending changes", self.cli("apply", entry=entry))
        self.assertEqual(before, self.config.stat().st_ino)
        self.assertEqual(list(self.config.parent.glob("config.toml.backup.*")), [backup])

    def test_conflicts_stop_before_writes(self):
        conflict = self.home / ".agents/skills/pr"
        conflict.mkdir(parents=True)
        self.assertIn("Conflicting skill", self.cli("apply", ok=False))
        self.assertTrue(conflict.is_dir())
        self.assertFalse((self.home / ".bashrc").exists())
        self.assertEqual(self.config.read_bytes(), self.initial)
        conflict.rmdir()
        self.config.write_text("invalid = PRIVATE_SENTINEL")
        self.cli("apply", ok=False)
        self.assertFalse((self.home / ".bashrc").exists())
        self.config.unlink()
        self.config.symlink_to(ROOT / "stow/codex/.codex/config.toml")
        self.assertIn("linked Codex", self.cli("apply", ok=False))
        self.assertTrue(self.config.is_symlink())

    def test_block_ambiguous_table_in_a_string(self):
        text = 'notes = """\n[tui]\nPRIVATE_SENTINEL\n"""\n'
        self.config.write_text(text)
        self.cli("apply", ok=False)
        self.assertEqual(self.config.read_text(), text)
        self.assertFalse((self.home / ".bashrc").exists())

    def test_seed_and_install_missing_plugin(self):
        self.config.unlink()
        self.stub(
            "codex",
            """echo "$@" >> "$HOME/called"
if [[ $2 == add ]]; then
    printf '\\n[plugins."pstack@open-pstack"]\\nenabled = true\\n' >> "$HOME/.codex/config.toml"
fi""",
        )
        self.assertIn("plugin marketplace add", self.cli("plan"))
        self.assertFalse(self.config.exists())
        self.cli("apply")
        self.assertEqual(
            (self.home / "called").read_text().splitlines(),
            [
                "plugin marketplace add https://github.com/ericlitman/open-pstack --ref main",
                "plugin add pstack@open-pstack",
            ],
        )
        self.assertTrue(tomllib.loads(self.config.read_text())["features"]["hooks"])
        self.assertIn("0 pending changes", self.cli("plan"))
        self.assertEqual(list(self.config.parent.glob("config.toml.backup.*")), [])

    def test_doctor_reports_drift_without_secrets(self):
        self.stub("codex", "if [[ $1 == login ]]; then exit 1; fi; echo codex-cli 1.2.3")
        self.stub("claude", "if [[ $1 == auth ]]; then echo '{\"loggedIn\":false}'; else echo 1.2.3; fi")
        self.stub("pnpm", "echo 12.2.1")
        self.stub("node", "echo v24.2.0")
        self.stub("go", "echo go version go1.19.0")
        self.stub("pg_isready", "exit 1")
        self.stub("redis-cli", "echo PONG")
        checkout = self.home / "code/optoai/opto2"
        checkout.mkdir(parents=True)
        subprocess.run(["git", "init", "-q"], cwd=checkout, check=True)
        subprocess.run(
            ["git", "remote", "add", "origin", "https://github.com/joinopto/opto2.git"],
            cwd=checkout,
            check=True,
        )
        (checkout / ".mise.toml").write_text('[tools]\nnode = "24"\npnpm = "12.5.2"\n')
        (checkout / "package.json").write_text('{"engines":{"node":"24.x"},"packageManager":"pnpm@12.5.2"}')
        (checkout / "go.mod").write_text("go 1.26.0\n")
        result = self.cli("doctor", "--project", "opto2", ok=False)
        for name in ("codex.login", "opto2.go", "opto2.pnpm", "opto2.postgres"):
            self.assertIn("FAIL   " + name, result)
        self.assertIn("PASS   opto2.redis", result)
        self.assertEqual(self.config.read_bytes(), self.initial)
        self.assertFalse((self.home / ".bashrc").exists())

    def test_doctor_warns_about_retired_links_without_removing_them(self):
        retired = self.home / ".config/nvim/lua/plugins/retired.lua"
        retired.parent.mkdir(parents=True)
        target = ROOT / "stow/nvim/.config/nvim/lua/plugins/retired.lua"
        retired.symlink_to(os.path.relpath(target, retired.parent))
        skill = self.home / ".codex/skills/retired"
        skill.parent.mkdir(parents=True)
        skill.symlink_to(ROOT / "stow/codex/.codex/skills/retired")
        foreign = skill.with_name("PRIVATE_SENTINEL")
        foreign.symlink_to(self.home / "unrelated")
        report = self.cli("doctor", ok=False)
        self.assertIn("WARN   .config/nvim/lua/plugins/retired.lua", report)
        self.assertIn("WARN   .codex/skills/retired", report)
        self.cli("apply")
        for link in (skill, retired, foreign):
            self.assertTrue(link.is_symlink())

    def test_doctor_reports_hook_trust_without_approving(self):
        config = self.initial.replace(b"hooks = false", b"hooks = true")
        self.config.write_bytes(config)
        self.stub(
            "codex",
            """if [[ $1 == app-server && $2 == --listen ]]; then
    read -r request
    echo '{"id":1,"result":{}}'
    read -r initialized
    read -r request
    [[ $request == *hooks/list* ]] || exit 1
    echo '{"id":2,"result":{"data":[{"errors":[],"hooks":[
        {"enabled":true,"trustStatus":"trusted"},
        {"enabled":true,"trustStatus":"untrusted"},
        {"enabled":true,"trustStatus":"modified"},
        {"enabled":false,"trustStatus":"untrusted"}
    ]}]}}' | tr -d '\\n'
    echo
fi""",
        )
        report = self.cli("doctor", ok=False)
        self.assertIn("WARN   codex.hooks", report)
        self.assertIn("2 need review in /hooks", report)
        self.assertEqual(self.config.read_bytes(), config)
        self.stub("codex", "echo PRIVATE_SENTINEL")
        self.assertIn("could not check /hooks", self.cli("doctor", ok=False))

    def test_bad_targets_and_projects_cannot_reach_ssh(self):
        self.stub("ssh", 'touch "$HOME/ssh-called"')
        self.cli("apply", "-oProxyCommand=id", ok=False)
        self.cli("doctor", "agentbox", "--project", "../private", ok=False)
        self.assertFalse((self.home / "ssh-called").exists())

    @unittest.skipUnless(platform.system() == "Darwin", "Mac SSH client")
    def test_remote_diff_and_apply_guard(self):
        self.stub("ssh", 'printf "%s\\n" "$@" > "$HOME/ssh-args"; echo \'{"codex":["PASS","8.0.0"]}\'')
        self.assertIn("8.0.0", self.cli("diff", "agentbox"))
        self.assertIn("snapshot", (self.home / "ssh-args").read_text())
        self.cli("apply", "agentbox")
        command = (self.home / "ssh-args").read_text()
        self.assertIn("BatchMode=yes", command)
        self.assertIn("git rev-parse HEAD", command)
        self.assertNotIn("PRIVATE_SENTINEL", command)
        self.assertEqual(self.config.read_bytes(), self.initial)


if __name__ == "__main__":
    unittest.main()
