# Highway

Highway is a cross-platform shell utility for saving, managing, and jumping between directory shortcuts without repeatedly typing long `cd` paths.

> **Updating from an older version?** The folder structure has changed. Read [Upgrading](#upgrading) first, or `highway` may no longer be found.

## What's New
- **Fuzzy search (PowerShell):** mistype a shortcut name and Highway can suggest the right one.
- **Pluggable algorithms:** use the included ones or write your own.
- **Local LLM support:** let a model on your own machine make the suggestion.
- **New folder layout:** each shell has its own folder.
- **Shared shortcut list:** PowerShell and Bash use the same file, including from WSL.

## Features
- **Quick Navigation:** Jump to saved directory shortcuts from anywhere in your shell.
- **Sibling Traversal:** Step forward or backward through adjacent folders (`-nf`, `-pf`).
- **Shortcut Management:** Add, rename, edit paths, list, delete, or prune broken shortcuts.
- **New Tabs:** Open shortcuts or sibling folders in a new Windows Terminal tab (`-n`).

## Folder Structure
```text
.highway/
├── Algorithms/
│   ├── default_fuzzy.py
│   └── llm_fuzzy.ps1
├── Bash/
│   └── highway.sh
├── Powershell/
│   ├── highway.ps1
│   └── highway.config.json    (created by highway -config)
├── shortcuts.txt              (your shortcut list)
└── README.md
```

Keep this layout. `highway.ps1` looks for `Algorithms` and `shortcuts.txt` **one level above its own folder**, so copying only the script elsewhere will not work.

## Requirements
- **Windows:** PowerShell 5.1 or PowerShell 7+. Windows Terminal (`wt`) is only needed for `-n`.
- **Linux / macOS / WSL 2 / Git Bash:** Bash
- **Optional:** Python, for the default fuzzy search algorithm
- **Optional:** [Ollama](https://ollama.com), for the local LLM algorithm

## Installation

### PowerShell (Windows)

1. Clone the repository:
   ```powershell
   git clone https://github.com/AhmetCelikagi/Highway.git $HOME\.highway
   ```

2. Allow local scripts to run:
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

3. Add the **`Powershell`** folder to your user `PATH`:
   ```powershell
   $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
   [Environment]::SetEnvironmentVariable('Path', "$userPath;$HOME\.highway\Powershell", 'User')
   ```

4. Open a new terminal and verify:
   ```powershell
   highway -h
   ```

### Bash (Linux, macOS, WSL 2, Git Bash)
`highway.sh` changes your current directory, so it must be sourced from your shell profile, not run as a standalone script.

1. Clone the repository:
   ```bash
   git clone https://github.com/AhmetCelikagi/Highway.git ~/.highway
   ```

2. Add it to your shell profile and reload:
   ```bash
   # Linux / WSL 2 / Git Bash
   echo 'source ~/.highway/Bash/highway.sh' >> ~/.bashrc && source ~/.bashrc

   # macOS (Bash login shell)
   echo 'source ~/.highway/Bash/highway.sh' >> ~/.bash_profile && source ~/.bash_profile
   ```

3. Verify:
   ```bash
   highway -h
   ```

## Upgrading
Run `git pull` in your Highway folder, then point your shell to the new location.

**PowerShell:** open *Edit environment variables for your account*, edit `Path`, and change your Highway entry so it ends in `\Powershell`. If it isn't there, check the *System variables* `Path`.

**Bash:** in `~/.bashrc` or `~/.bash_profile`, change the `source` line to:
```bash
source ~/.highway/Bash/highway.sh
```

Then open a new terminal. `shortcuts.txt` belongs in the main Highway folder, not inside `Powershell` or `Bash`.

## Sharing Shortcuts Between PowerShell and Bash
Both scripts read and write the same `shortcuts.txt` in the main Highway folder.

| Where you add the shortcut | Works in PowerShell? |
|---|---|
| PowerShell | Yes |
| WSL, Windows folder (`/mnt/c/...`) | Yes, saved as `C:\...` |
| WSL, Linux folder (`/home/...`) | Yes, saved as `\\wsl.localhost\<distro>\...` |
| Git Bash | Not reliably, saved as `/c/...` |
| Native Linux or macOS | No, Linux-style paths only |

- WSL shortcuts to Linux folders stop working if the distro is renamed or removed.
- Before using `highway -p`, check the listed entries. A path that is valid in another shell may be reported as invalid.
- If you added Linux folder shortcuts earlier, save them again with `highway -ep <name> <path>`.

## Usage

### PowerShell
```text
highway <name>                     Jump to the shortcut's folder
highway <name>/<subfolder>         Jump to a subfolder of the shortcut's folder
highway -c <name>/<subfolder>      Create the subfolder (and missing parents), then jump
highway -n <name>                  Open the shortcut in a new terminal tab
highway -n -c <name>/<subfolder>   Create it, then open it in a new terminal tab
highway -a <name> [path]           Add a shortcut (no path = current folder)
highway -d <name>                  Delete a shortcut
highway -en <name> <newname>       Rename a shortcut
highway -ep <name> <newpath>       Change the path of a shortcut
highway -l                         List all shortcuts
highway -l -o                      List all shortcuts alphabetically
highway -w                         Show the current folder's shortcut name(s)
highway -p                         Find and remove invalid shortcuts
highway -ra                        Delete ALL shortcuts (asks for confirmation)
highway -nf [count]                Jump to the next sibling folder
highway -pf [count]                Jump to the previous sibling folder
highway -n -nf [count]             Open the next sibling folder in a new tab
highway -n -pf [count]             Open the previous sibling folder in a new tab
highway -config                    Configure fuzzy search
highway -v                         Show version information
highway -h                         Show help
```

> **Note:** Conflicting flags (such as `-nf -pf`) are intentionally rejected.

### Bash
```text
highway <name>                     Jump to the shortcut's folder
highway -n <name>                  Open the shortcut in a new terminal tab
highway -a <name> [path]           Add a shortcut (no path = current folder)
highway -d <name>                  Delete a shortcut
highway -en <name> <newname>       Rename a shortcut
highway -ep <name> <newpath>       Change the path of a shortcut
highway -l                         List all shortcuts
highway -l -o                      List all shortcuts alphabetically
highway -w                         Show the current folder's shortcut name(s)
highway -p                         Find and remove invalid shortcuts
highway -ra                        Delete ALL shortcuts (asks for confirmation)
highway -nf [count]                Jump to the next sibling folder
highway -pf [count]                Jump to the previous sibling folder
highway -n -nf [count]             Open the next sibling folder in a new tab
highway -n -pf [count]             Open the previous sibling folder in a new tab
highway -v                         Show version information
highway -h                         Show help
```

## Fuzzy Search (PowerShell)
Fuzzy search is **off by default**. To turn it on:

```powershell
highway -config
```

Enable it and choose an algorithm. When a name isn't found, Highway asks before using the suggestion:

```text
Did you mean 'work'? (y/n)
```

### Using a Local LLM
1. Install [Ollama](https://ollama.com).
2. Download the model:
   ```powershell
   ollama pull llama3.2:3b
   ```
3. Run `highway -config` and choose `llm_fuzzy.ps1`.

To use another model, change the `$model` line in `Algorithms\llm_fuzzy.ps1`. The first search can be slow while the model loads.

### Writing Your Own Algorithm
Put a `.py`, `.ps1`, or `.exe` file in the `Algorithms` folder, then select it with `highway -config`. Compile languages such as Rust or C++ to `.exe` first.

Your program must follow these rules:

| | |
|---|---|
| **Arguments** | The mistyped name, followed by all shortcut names |
| **Output** | Only the position of the best match, starting at `0` |
| **No match** | Print nothing |
| **Failure** | Exit with a non-zero code |

A minimal Python example that matches on the first two letters:

```python
import sys

typed = sys.argv[1].lower()
names = sys.argv[2:]

for index, name in enumerate(names):
    if name.lower().startswith(typed[:2]):
        print(index)
        break
```

> **Security warning:** An algorithm is a program with the same access to your computer as you. Only add files you have read or trust.

## Known Bugs
None currently reported. If you run into any issues, please open an issue on GitHub.

## Roadmap
- [x] Typo checker for shortcut names (PowerShell)
- [ ] Bring Bash to feature parity with PowerShell (subpath navigation, fuzzy search)
- [ ] Shortcut tags
- [ ] General code and UX polishing

## Dev Notes
I built Highway both to learn shell scripting and to solve a daily annoyance: repeatedly typing `cd` commands to jump between the same project directories. I use it every day and wanted to share it with anyone running into the same friction.

Feedback, improvement ideas, and bug reports are always welcome.
