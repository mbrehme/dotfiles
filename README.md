# dotfiles

Persönliche Dotfiles zur Individualisierung von Devcontainern (VS Code Dev Containers, GitHub Codespaces, DevPod etc.).

## Inhalt

- `git/gitconfig` – Git-Identität (`Martin Brehme`) und Default-Branch (`main`), eingebunden über `include.path`, damit Devcontainer-Credential-Helper erhalten bleiben.
- `shell/.zshrc` – Zsh-Konfiguration mit `oh-my-zsh` (`robbyrussell`, `git`-Plugin), `python`/`pip`-Aliases und `~/.local/bin` im `PATH`.
- `antigravity/settings.json` – Konfiguration für die Antigravity CLI (`agy`).
- `install.sh` – Idempotentes Setup-Skript: installiert bei Bedarf `zsh`, `oh-my-zsh` und `agy`, verlinkt `~/.zshrc`, kopiert `settings.json` (falls noch nicht vorhanden) und bindet `git/gitconfig` ein.

## Nutzung mit VS Code Dev Containers

In den VS Code User Settings (`settings.json`) eintragen:

```json
{
  "dotfiles.repository": "https://github.com/mbrehme/dotfiles.git",
  "dotfiles.targetPath": "~/dotfiles",
  "dotfiles.installCommand": "install.sh"
}
```

Alternativ manuell im Container ausführen:

```bash
./install.sh
```
