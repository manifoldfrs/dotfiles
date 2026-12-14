import copy
import datetime
import json
import os
import re
import tempfile
import tomllib
from pathlib import Path


def add_defaults(current, template, servers):
    merged = copy.deepcopy(current)
    additions, overrides = {}, []

    def visit(table, defaults, path):
        if not isinstance(table, dict):
            raise ValueError(f"Expected a table at {'.'.join(path)} in Codex config")
        for key, value in defaults.items():
            field = (*path, key)
            if isinstance(value, dict):
                visit(table.setdefault(key, {}), value, field)
            elif key not in table:
                table[key] = value
                additions.setdefault(path, {})[key] = value
            elif table[key] != value:
                overrides.append(".".join(field))

    # A local server definition owns its transport, credentials and approvals together.
    for name in servers:
        default = template["mcp_servers"][name]
        installed = merged.setdefault("mcp_servers", {})
        if name not in installed:
            visit(installed, {name: default}, ("mcp_servers",))
        elif installed[name] != default:
            overrides.append(f"mcp_servers.{name}")

    visit(merged, {"tui": template["tui"]}, ())
    visit(merged, {"features": {k: template["features"][k] for k in ("hooks", "code_mode")}}, ())
    for key in ("model", "model_reasoning_effort"):
        if key in current and current[key] != template[key]:
            overrides.append(key)
    return merged, additions, overrides


def render(text, additions):
    for path, fields in additions.items():
        name = ".".join(path)
        block = "".join(
            f"{key} = {json.dumps(value, ensure_ascii=False)}\n" for key, value in fields.items()
        )
        pattern = r"[ \t]*\.[ \t]*".join(rf"""(?:{k}|"{k}"|'{k}')""" for k in path)
        header = re.search(rf"(?m)^[ \t]*\[[ \t]*{pattern}[ \t]*\][ \t]*(?:#[^\n]*)?\r?$", text)
        if header:
            text = text[: header.end()] + "\n" + block.rstrip("\n") + text[header.end() :]
        else:
            text += f"\n[{name}]\n{block}"
    return text


def plan(path, template_path, servers):
    if path.is_symlink():
        raise ValueError("Refusing to edit a linked Codex config. Run scripts/stow.sh apply to migrate it.")
    before = path.read_bytes() if path.exists() else None
    text = before.decode() if before is not None else ""
    current = tomllib.loads(text)
    template = tomllib.loads(template_path.read_text())
    merged, additions, overrides = add_defaults(current, template, servers)
    changes = [".".join((*table, key)) for table, fields in additions.items() for key in fields]
    if before is None:
        defaults = {k: template[k] for k in ("model", "model_reasoning_effort")}
        merged.update(defaults)
        text = "".join(f"{k} = {json.dumps(v)}\n" for k, v in defaults.items())
        changes.extend(defaults)
    updated = render(text, additions)
    # A header can also occur in a multiline string. Only accept exactly the planned TOML.
    if tomllib.loads(updated) != merged:
        raise ValueError("Cannot safely merge Codex tables. Check the local TOML layout.")
    return before, updated.encode(), changes, overrides


def install(path, before, after):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        temp = Path(file.name)
        try:
            file.write(after)
            file.flush()
            os.fsync(file.fileno())
            if before is None:
                os.link(temp, path)
                return
            if path.is_symlink() or path.read_bytes() != before:
                raise ValueError("Codex config changed during apply. Review the plan again.")
            stamp = datetime.datetime.now().strftime("%Y%m%d%H%M%S")
            backup = path.with_name(f"{path.name}.backup.{stamp}")
            with os.fdopen(os.open(backup, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), "wb") as saved:
                saved.write(before)
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)
