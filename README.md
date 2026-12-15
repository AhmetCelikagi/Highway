# Highway

Highway is a cross-platform shell utility for saving, managing, and jumping between directory shortcuts without repeatedly typing long `cd` paths.

## Features
- **Quick Navigation:** Jump straight to saved directory shortcuts from anywhere in your shell.
- **Sibling Traversal:** Step forward or backward through adjacent folders (`-nf`, `-pf`).
- **Shortcut Management:** Add, rename, edit paths, list, delete, or prune broken shortcuts directly from the command line.
- **Tab Support:** Open saved shortcuts or sibling folders directly in a new Windows Terminal tab (`-n`).

## Dev Notes
I built Highway both to learn shell scripting and to solve a daily annoyance: repeatedly typing `cd` commands to jump between the same project directories. I use it every day and wanted to share it with anyone running into the same friction.

Feedback, improvement ideas, and bug reports are always welcome. Currently, the Bash implementation is behind the PowerShell version and lacks several features, though both are actively being improved toward feature parity.

## Requirements
- **Windows:** PowerShell 5.1 or PowerShell 7+ (Windows Terminal `wt` is only required when using `-n` to open shortcuts in a new tab)
- **Linux / macOS / WSL 2:** Bash

## Installation
Clone the repository and follow the instructions for your shell, then verify the setup with `highway -h`.

### For PowerShell (Windows)
The PowerShell script is added to your `PATH` and runs like a normal command while still changing the working directory of your active terminal session.

1. Clone the repository:
   ```powershell
   git clone [https://github.com/AhmetCelikagi/Highway.git](https://github.com/AhmetCelikagi/Highway.git) $HOME\.highway
   ```

2. Allow local scripts to run:
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

3. Add the Highway folder to your user `PATH`:
   ```powershell
   $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
   [Environment]::SetEnvironmentVariable('Path', "$userPath;$HOME\.highway", 'User')
   ```

4. Restart your terminal and verify:
   ```powershell
   highway -h
   ```

### For Bash (Linux, macOS, WSL 2, Git Bash)
Because `highway.sh` changes your active working directory, it must be sourced into your shell profile rather than executed as a standalone script.

1. Clone the repository:
   ```bash
   git clone [https://github.com/AhmetCelikagi/Highway.git](https://github.com/AhmetCelikagi/Highway.git) ~/.highway
   ```

2. Add it to your shell profile and reload:
   ```bash
   # Linux / WSL 2 / Git Bash
   echo 'source ~/.highway/highway.sh' >> ~/.bashrc && source ~/.bashrc

   # macOS (Bash login shell)
   echo 'source ~/.highway/highway.sh' >> ~/.bash_profile && source ~/.bash_profile
   ```

3. Verify:
   ```bash
   highway -h
   ```

## Usage

### PowerShell
```text
highway <name>/<subfolder>         Jump to a subfolder of the shortcut's folder
highway -c <name>/<subfolder>      Create the subfolder (and missing parents), then jump
highway -n -c <name>/<subfolder>   Create it, then open it in a new terminal tab
highway <name>                     Jump to the shortcut's folder
highway -n <name>                  Open the shortcut in a new terminal tab
highway -v                         Show version information
highway -w                         Show the current folder's name(s) in the shortcut list
highway -l                         List all shortcuts
highway -l -o                      List all shortcuts alphabetically
highway -a <name> [path]           Add a shortcut (no path = current folder)
highway -d <name>                  Delete a shortcut
highway -p                         Find and remove invalid shortcuts
highway -ra                        Delete ALL shortcuts (asks for confirmation)
highway -ep <name> <newpath>       Change the path of a shortcut
highway -en <name> <newname>       Rename an existing shortcut
highway -h                         Show this help
highway -nf [count]                Jump to the next sibling folder (or [count] folders forward)
highway -pf [count]                Jump to the previous sibling folder (or [count] folders back)
highway -n -nf [count]             Open the next sibling folder in a new terminal tab
highway -n -pf [count]             Open the previous sibling folder in a new terminal tab
```

> **Note:** Conflicting flags (such as `-nf -pf`) are intentionally rejected.

### Bash
```text
highway <name>                     Jump to the shortcut's folder
highway -n <name>                  Open the shortcut in a new terminal tab
highway -v                         Show version information
highway -w                         Show the current folder's name(s) in the shortcut list
highway -l                         List all shortcuts
highway -l -o                      List all shortcuts alphabetically
highway -a <name> [path]           Add a shortcut (no path = current folder)
highway -d <name>                  Delete a shortcut
highway -p                         Find and remove invalid shortcuts
highway -ra                        Delete ALL shortcuts (asks for confirmation)
highway -ep <name> <newpath>       Change the path of a shortcut
highway -en <name> <newname>       Rename an existing shortcut
highway -h                         Show this help
highway -nf [count]                Jump to the next sibling folder (or [count] forward)
highway -pf [count]                Jump to the previous sibling folder (or [count] back)
highway -n -nf [count]             Open the next sibling folder in a new terminal tab
highway -n -pf [count]             Open the previous sibling folder in a new terminal tab
```

## Known Bugs
None currently reported—if you run into any issues, please open an issue on GitHub.

## Roadmap
- [ ] Bring Bash feature parity up to PowerShell
- [ ] Typo checker for shortcut names
- [ ] Shortcut tags
- [ ] General code and UX polishing

## Version Update
### Powershell: 
Subpath navigation added.
Caution: If your shortcut names contain '\' or '/' you should change it in text editor.

### Bash:
All features that Powershell had added except subpath navigation.
