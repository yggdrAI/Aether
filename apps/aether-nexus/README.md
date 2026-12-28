# Aether Nexus

One place to start applications, find things, run commands and ask an assistant. Press the **Super** key on its own. (Super+Space does the same and can be changed.)

## Using it

It opens with your favourites, what you used lately and every application. Arrow keys move, Enter opens, a dot marks what is running. Right-click or Ctrl+Enter: pin to the dock, favourite, hide, rename, change the icon, uninstall. Folders, groups and the order are arranged in the Application Manager under "Launcher". Start typing to search everything.

The panel on the right shows the selected result as a solid object, what is known about it, and the likely actions. Ctrl+Enter or a right-click shows all of them. The right arrow completes the name you are typing. The Apps category sorts by what is open, what you use most, and kind.

Settings, Look: motion (Full, Still, Off), preview (solid object or hologram), icons (silver or always in colour).

| Type | To |
|---|---|
| any words | search applications, windows, files, folders, settings, commands, processes, clipboard, bookmarks, music, plugins |
| `> volume 40` | use a built-in command, your own command, an alias or a plugin |
| `$ df -h` | run a shell command (it is shown and checked first) |
| `? how do I…` | ask the assistant |
| `: heart` | find an emoji and copy it (also Super+.) |
| `~/` or `/etc/` | browse folders |
| `15% of 80`, `5 miles to km` | calculate |
| `show me what's consuming ram` | see memory use per program |

Shortcuts, all of which can be changed in the settings: Enter runs, Up and Down select, Tab changes category, Ctrl+Enter shows details and actions, Ctrl+D keeps a favourite, Ctrl+K clears, Ctrl+L opens the assistant, Ctrl+, opens the settings, Escape closes.

Built-in commands: weather, calculate, translate, timer, screenshot, brightness, volume, bluetooth, wifi, battery, system, processes, clipboard, music, workspace, open, docs, run, history, settings.

In a terminal: `aether-nexus search WORDS`, `aether-nexus run WORKFLOW`, `aether-nexus check COMMAND` (runs nothing), `aether-nexus key set anthropic`, `aether-nexus status`, `aether-nexus log`.

## Assistant

Open the settings (Ctrl+,), choose Anthropic, OpenAI or Ollama, and save a key. Ollama needs none, but has to be installed. Any service that speaks OpenAI's language works too, with its address.

The assistant only writes text. It has no access to the computer: it sees your question and what you attached with the chips above the text field. The eye on a chip shows exactly what will be sent. Known kinds of keys, passwords and tokens are replaced by `[hidden]`; environment variables are never read. The filter knows common patterns, not every possible secret, so look before you attach a private file.

With Anthropic, a question that a safety check declines may be answered by another Claude model; the answer then says so. Claude Opus 5.6, the model chosen at first, needs 30 days of data retention at Anthropic.

## Commands and safety

- No shell command starts without a preview and your confirmation, whether you, the assistant, a plugin or a script wrote it. Exactly the text shown is run, once.
- Risky commands are explained. Dangerous ones need a typed word. Those that would destroy the system or your home folder are refused.
- Commands for administrators open in a terminal, where the system asks for the password. Nexus never sees it.
- "Do not ask again" exists only for your own commands, scripts and workflows, never for dangerous ones, and ends when they change.
- The check reads the command line. It cannot see what a program or script does once it runs.

Keys are kept in your keyring if one is running, otherwise in files sealed with `systemd-creds` to this computer and user.

## Workflows, commands and scripts

In the settings, or as files in `~/.config/aether-nexus`: `workflows.json`, `commands.json`, `scripts/` (executable files; `# aether-nexus: Title` gives the title). Steps of a workflow: open, app, terminal, workspace, profile, command, shell, url, wait, notify. "Open my development environment" and "Switch to my gaming setup" are there from the start; their folder, editor, power profile and workspace are settings.

## Plugins

A folder in `~/.config/aether-nexus/plugins` with a `plugin.json` and a program in any language. See `plugins/notes` for a complete one.

```json
{
  "name": "Notes", "description": "What it does", "icon": "a Material Symbols name", "version": "1.0",
  "permissions": { "network": false, "files": [{ "path": "~/Documents/Notes", "write": true }], "secrets": ["token"] },
  "exec": { "run": ["python3", "-I", "main.py"], "needs": ["python3"], "timeout": 5 },
  "commands": [{
    "name": "note", "title": "Write a note", "description": "note buy oat milk", "live": false,
    "input":  { "type": "object", "properties": { "text": { "type": "string" } }, "required": ["text"] },
    "output": { "type": "text" }
  }]
}
```

The program gets `{"command", "input", "secrets"}` as JSON on its input and prints one of

```json
{ "type": "list", "items": [{ "title": "", "subtitle": "", "icon": "", "open": "path or https", "copy": "text", "run": "shell command" }] }
{ "type": "text", "text": "" }
{ "type": "markdown", "text": "" }
{ "error": "what went wrong" }
```

`live` asks it while you type. Each run is sandboxed with bubblewrap: without the permissions there is no network, no home folder and no environment. A plugin with network access can also reach services on this computer. A `run` answer leads to the normal confirmation. When a plugin's files change, it is off until you turn it on again.

## Parts

Applications are started, pinned and hidden through the desktop shell (`aether`), which keeps the dock and `launcher.json`. If Nexus cannot start, the shell's own launcher opens instead; `./uninstall.sh` brings that one back for good.

- `src/` the service in Rust, using only its standard library. `./build.sh` tests and builds it.
- `ui/` the window (Quickshell/QML), installed to `~/.config/quickshell/aether-nexus`.
- `ui/ui/C.qml` the design tokens: colours, type, spaces, corners, glass, times and the one easing curve. `ui/ui/Sheet.qml` is the glass everything is made of.
- `ui/fx/` the shaders. After a change: `/usr/lib/qt6/bin/qsb --glsl "300 es,330" -o holo.frag.qsb holo.frag`.
- `install/` services, shortcut, menu entry, icon. `./install.sh` installs or updates, `./uninstall.sh` removes (`--all` with settings and keys).
- Settings: `~/.config/aether-nexus/config.json`. History: `~/.local/state/aether-nexus`.

The window stays loaded so that it opens at once; that takes about 250 MB of memory. To load it only when needed: `systemctl --user disable aether-nexus-window`.
