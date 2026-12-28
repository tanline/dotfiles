# Dotfiles

My personal configuration files for bash, tmux and Claude Code.

## Claude Code

The `claude/` folder holds my shared [Claude Code](https://code.claude.com) setup:

| File | What it is |
| --- | --- |
| `settings.json` | User settings: editor mode, plugins, status line and theme |
| `statusline-command.sh` | The custom status line script |

### Requirements

The status line script needs [`jq`](https://jqlang.org). Install it with `brew install jq` on macOS, or with your package manager elsewhere.

### Linking

Claude Code reads user settings from `~/.claude/`. To use these files, link them there:

```sh
mkdir -p ~/.claude
ln -sf ~/dotfiles/claude/settings.json ~/.claude/settings.json
ln -sf ~/dotfiles/claude/statusline-command.sh ~/.claude/statusline-command.sh
```

> [!WARNING]
> `ln -sf` overwrites existing files. Back up `~/.claude/settings.json` first if you want to keep it.

After linking, any setting you change inside Claude Code (for example with `/config` or `/model`) is saved straight into this repo. Check `git diff` before committing.

### Machine-specific settings

`claude/settings.json` should only contain settings that work on every machine.

The iTerm2 hooks (`~/.config/iterm2/it2 handle-agent-hook`) are macOS-only, so they are left out. On a Mac, linking the file removes them. If iTerm2 adds them back, don't commit them.
