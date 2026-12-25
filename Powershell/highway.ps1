# Highway: PowerShell Script

[CmdletBinding(DefaultParameterSetName = 'Open')]
param(
    [Parameter(Position = 0, ParameterSetName = 'Open')]
    [Parameter(Position = 0, ParameterSetName = 'NextFolder')]
    [Parameter(Position = 0, ParameterSetName = 'PreviousFolder')]
    [Parameter(Position = 0, ParameterSetName = 'Add', Mandatory)]
    [Parameter(Position = 0, ParameterSetName = 'Delete', Mandatory)]
    [Parameter(Position = 0, ParameterSetName = 'EditName', Mandatory)]
    [Parameter(Position = 0, ParameterSetName = 'EditPath', Mandatory)]
    [ArgumentCompleter({    
        param(
        [string]$commandName,
        [string]$parameterName,
        [string]$typedWord,
        $commandAST,
        $fakeBoundParameters
        )

        if ($fakeBoundParameters.Contains('addShortcut') -or $fakeBoundParameters.Contains('previousFolder') -or $fakeBoundParameters.Contains('nextFolder')) {
            return @()
        }

        $shortcutsFile = Join-Path $PSScriptRoot 'shortcuts.txt'

        if (-not (Test-Path -LiteralPath $shortcutsFile -PathType Leaf)) {
            return @()
        }

        $shortcutsList = @()

        foreach ($line in Get-Content -LiteralPath $shortcutsFile -Encoding utf8) {
            if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
            $key, $value = $line -split '=', 2
            $shortcutsList += $key.Trim()
        }

        $possibleList = @($shortcutsList | Sort-Object | Where-Object { $_.StartsWith($typedWord, [System.StringComparison]::OrdinalIgnoreCase)})

        return $possibleList
    })]
    [Alias('sn')]
    [string]$shortcutName,

    [Parameter(Position = 1, ParameterSetName = 'Add')]
    [Parameter(Position = 1, ParameterSetName = 'EditPath', Mandatory)]
    [Alias('sp')]
    [string]$shortcutPath,

    [Parameter(Position = 1, ParameterSetName = 'EditName', Mandatory)]
    [Alias('nn')]
    [string]$newName,

    [Parameter(ParameterSetName = 'Version', Mandatory)]
    [Alias('v', 'version')]
    [switch]$versionInfo,

    [Parameter(ParameterSetName = 'List', Mandatory)]
    [Alias('l', 'list')]
    [switch]$showList,

    [Parameter(ParameterSetName = 'List')]
    [Alias('o', 'order', 'sort')]
    [switch]$orderList,

    [Parameter(ParameterSetName = 'Open')]
    [Parameter(ParameterSetName = 'NextFolder')]
    [Parameter(ParameterSetName = 'PreviousFolder')]
    [Alias('n', 'new_tab')]
    [switch]$newTab,

    [Parameter(ParameterSetName = 'Help', Mandatory)]
    [Alias('h', 'help')]
    [switch]$helpUser,

    [Parameter(ParameterSetName = 'Add', Mandatory)]
    [Alias('a', 'add', 'append')]
    [switch]$addShortcut,

    [Parameter(ParameterSetName = 'Delete', Mandatory)]
    [Alias('d', 'r', 'delete', 'remove')]
    [switch]$deleteShortcut,

    [Parameter(ParameterSetName = 'ClearAll', Mandatory)]
    [Alias('ra', 'clear')]
    [switch]$clearAll,

    [Parameter(ParameterSetName = 'EditName', Mandatory)]
    [Alias('en', 'edit_name')]
    [switch]$editName,

    [Parameter(ParameterSetName = 'EditPath', Mandatory)]
    [Alias('ep', 'edit_path')]
    [switch]$editPath,

    [Parameter(ParameterSetName = 'NextFolder', Mandatory)]
    [Alias('nf', 'next_folder')]
    [switch]$nextFolder,

    [Parameter(ParameterSetName = 'PreviousFolder', Mandatory)]
    [Alias('pf', 'previous_folder')]
    [switch]$previousFolder,

    [Parameter(ParameterSetName = 'Where', Mandatory)]
    [Alias('w', 'where')]
    [switch]$whereAmI,

    [Parameter(ParameterSetName = 'Prune', Mandatory)]
    [Alias('p', 'prune')]
    [switch]$pruneList,

    [Parameter(ParameterSetName = 'Open')]
    [Alias('c', 'create')]
    [switch]$createSubFolder,

    [Parameter(ParameterSetName = 'Config', Mandatory)]
    [Alias('cfg', 'config')]
    [switch]$configure
)

Set-StrictMode -Version Latest

function Get-Shortcuts {
    $result = [ordered]@{}
    foreach ($line in Get-Content -LiteralPath $shortcutsFile -Encoding utf8) {
        if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
        $key, $value = $line -split '=', 2
        $result[$key.Trim()] = $value.Trim()
    }
    return $result
}

function Get-HighwayConfig {
    $config = @{ FuzzyEnabled = $false; Algorithm = 'default_fuzzy.py' }
    $file = Join-Path $PSScriptRoot 'highway.config.json'

    if (Test-Path -LiteralPath $file) {
        try {
            $saved = Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json
            foreach ($key in @($config.Keys)) {
                if ($saved.PSObject.Properties[$key]) { $config[$key] = $saved.$key }
            }
        } catch {
            Write-Warning "Config file is invalid. Using defaults."
        }
    }
    return $config
}

function Resolve-TargetFolder {
    param([string]$inputPath)

    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        return $null
    }

    $inputPath = $inputPath.Trim()

    if (-not (Test-Path -LiteralPath $inputPath -PathType Container)) {
        return $null
    }

    return (Resolve-Path -LiteralPath $inputPath).Path
}

function Test-ShortcutName {
    param(
        [string]$inputName,
        [switch]$AllowExisting
    )

    if ([string]::IsNullOrWhiteSpace($inputName)){
        Write-Error "Name of the new shortcut cannot be empty!"
        return $null
    }
    if ($inputName -match '[=#\s/\\]' -or $inputName.StartsWith('-')) {
        Write-Error "Name of the new shortcut cannot contain ('=', ' ', '#', '\', '/') or start with '-' !"
        return $null
    }
    if (-not $AllowExisting -and $shortcuts.Contains($inputName)){
        Write-Error "Given name already exists in the shortcut list!"
        return $null
    }

    return $inputName
}

function IsListEmpty {
    if ($shortcuts.Count -eq 0) {
        Write-Host "No shortcuts in the list."
        return $true
    }
    return $false
}

function Move-ToSibling {
    param(
        [int]$Direction = 1
    )

    if (-not (IsCurrentValidPath)) {
        return $null
    }

    $currentDir = Get-Item -LiteralPath (Get-Location).ProviderPath -Force

    if ($currentDir.Attributes -band [System.IO.FileAttributes]::Hidden) {
        Write-Error "Current folder is hidden. -nf, -pf feature does not support hidden folders."
        return $null
    }
    $parentDir = $currentDir.Parent

    if (-not $parentDir) {
        Write-Error "Already at root folder; no parent directory found!"
        return $null
    }

    $siblings = @(Get-ChildItem -LiteralPath $parentDir.FullName -Directory | Sort-Object Name)

    if ($siblings.Count -le 1) {
        Write-Host "No other sibling directories found!"
        return $currentDir.FullName
    }

    $currentIndex = -1
    for ($i = 0; $i -lt $siblings.Count; $i++) {
        if ($siblings[$i].FullName -ieq $currentDir.FullName) {
            $currentIndex = $i
            break
        }
    }

    if ($currentIndex -eq -1) {
        Write-Host "Current folder could not be found in parent listing."
        return $null
    }

    $rawIndex = ($currentIndex + $Direction) % $siblings.Count
    $targetIndex = ($rawIndex + $siblings.Count) % $siblings.Count

    return $siblings[$targetIndex].FullName
}

function Remove-Shortcut {
    param([string]$inputName)

    if ([string]::IsNullOrWhiteSpace($inputName)) {
        Write-Error "Deleting requires name entry!"
        exit 1
    }

    $lines = Get-Content -LiteralPath $shortcutsFile -Encoding utf8
    $newLines = @()
    $found = $false

    foreach ($line in $lines) {
        if ($line -match '^\s*#' -or $line -notmatch '=') {
            $newLines+=$line
            continue 
        }
        $key, $value = $line -split '=', 2
        if ($key.Trim() -ieq $inputName) {
            $found = $true
        }
        else{
            $newLines+=$line
        }
    }

    if ($found){
        SaveShortcuts -Lines $newLines
    }

    return $found
}

function IsDrivePath {
    param([string]$targetPath)

    return $targetPath.EndsWith(":\")
}

function IsCurrentValidPath {
    $currentDir = (Get-Location)

    if (-not ($currentDir.Provider.Name -ieq "FileSystem")) {
        Write-Error "Current folder is not a valid path"
        return $false
    }

    return $true
}

function SaveShortcuts {
    param([AllowEmptyCollection()][string[]]$Lines)

    $tempFile = "$shortcutsFile.tmp"
    Set-Content -LiteralPath $tempFile -Value $lines -Encoding utf8 -ErrorAction Stop
    Move-Item -LiteralPath $tempFile -Destination $shortcutsFile -Force -ErrorAction Stop
}

function Invoke-FuzzySearch {
    param([string]$typed, [string]$algorithm)

    $names = @($shortcuts.Keys)
    if ($names.Count -eq 0) { return $null }

    $file = Join-Path $folder $algorithm
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        Write-Warning "Algorithm '$algorithm' not found. Run 'highway -config'."
        return $null
    }

    try {
        $global:LASTEXITCODE = 0
        if ($file -like '*.py') { $output = & python $file $typed @names }
        else { $output = & $file $typed @names }
    } catch {
        Write-Warning "Fuzzy search failed: $($_.Exception.Message)"
        return $null
    }

    $index = 0
    if ($global:LASTEXITCODE -eq 0 -and [int]::TryParse("$output", [ref]$index) -and
        $index -ge 0 -and $index -lt $names.Count) {
        return $names[$index]
    }
    return $null
}

function Mode_Help {
    @'
highway - folder shortcut manager

USAGE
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
    highway -config                    Enable/disable fuzzy search and choose an algorithm

SWITCHES AND ALIASES
    -l   -list                         List shortcuts
    -v   -version                      Show version information
    -w   -where                        Show the current folder's shortcut name(s)
    -o   -order, -sort                 Sort the listed shortcuts alphabetically
    -n   -new_tab                      Open in a new Windows Terminal tab
    -a   -add, -append                 Add a shortcut
    -d   -r, -delete, -remove          Delete a shortcut
    -p   -prune                        Prune invalid shortcuts from the list
    -ra  -clear                        Clear the whole list
    -ep  -edit_path                    Edit the path of a shortcut
    -en  -edit_name                    Edit the name of a shortcut
    -h   -help                         Show this help
    -nf  -next_folder                  Go to the next sibling folder
    -pf  -previous_folder              Go to the previous sibling folder
    -c   -create                       Create the subfolder if it does not exist
    -cfg -config                       Configure fuzzy search

FUZZY SEARCH
    Off by default. If a name is not found, the chosen algorithm suggests
    the closest one, and you confirm it before Highway uses it.

NAME RULES
    Names cannot be empty, cannot contain spaces, '=', '#', '/' or '\',
    cannot start with '-', and must be unique (case-insensitive).

TAB COMPLETION
    Press Tab after 'highway' (or after -n, -d, -ep, -en) to cycle through
    existing shortcut names. Completion is intentionally off for -a, -nf and
    -pf, because those expect a new name or a number. Paths (the second
    argument of -a and -ep) use PowerShell's normal folder completion.

EXAMPLES
    highway -a work D:\Projects        Save D:\Projects as "work"
    highway work                       Go to D:\Projects
    highway -n work                    Open D:\Projects in a new tab
    highway -ep work D:\Projects\New   Point "work" to a different folder
    highway -en work job               Rename "work" to "job"
    highway -d job                     Remove "job"
    highway -p                         Clean up dead/missing shortcuts
    highway -nf 3                      Jump three sibling folders forward
    highway work/src                   Go to D:\Projects\src
    highway -c work/build/out          Create D:\Projects\build\out if missing, then go there

NOTES
    Paths are saved as full paths. Shortcuts are stored in shortcuts.txt
    next to the script; lines starting with # are comments.
    -nf and -pf wrap around: going past the last sibling folder returns
    to the first one, and the reverse.
    -create only creates subfolders, never the shortcut's own folder, and rejects '..' in the subpath.
'@ | Write-Host
    exit 0
}

function Mode_Version {
    @'
Name: Highway
Version: 1.4.0
Last Updated: 2026-12-25
Developer: Alafrano
'@ | Write-Host
    exit 0
}

function Mode_Where {
    if (IsListEmpty) {
        exit 0
    }

    if (-not (IsCurrentValidPath)){
        exit 1
    }

    $currentPath = (Get-Location).ProviderPath
    $nameMatches = @()

    foreach ($key in $shortcuts.Keys) {
        if ($shortcuts[$key] -ieq $currentPath) {
            $nameMatches += $key
        }
    }
    
    if ($nameMatches.Count -gt 0) {
        $names = $nameMatches -join ", "
        Write-Host "This directory is saved as '$names' in the shortcut list."
    } else {
        Write-Host "This directory is not saved in shortcut list."
    }

    exit 0
}

function Mode_List {
    if (IsListEmpty) {
        exit 0
    }
    $keys = $shortcuts.Keys
    if ($orderList) { # -l -o
        $keys = $keys | Sort-Object
    }
    foreach ($key in $keys) {
        Write-Host ("{0,-15} {1}" -f $key, $shortcuts[$key])
    }
    exit 0
}

function Mode_Prune {
    if (IsListEmpty) {
        exit 0
    }

    $invalidKeys = @() 

    foreach ($key in $shortcuts.Keys) {
        $path = $shortcuts[$key]
        $resolved = Resolve-TargetFolder $path
        if (-not $resolved) {
            $invalidKeys += $key
        }
    }

    if ($invalidKeys.Count -ieq 0) {
        Write-Host "No invalid shortcuts found."
        exit 0
    }

    foreach ($key in $invalidKeys) {
        $invalidPath = $shortcuts[$key]
        Write-Host "Invalid shortcut '$key' -> '$invalidPath'"
    }

    $choice = Read-Host "Choose action Prune All [A] | Cancel [X]"

    if ([string]::IsNullOrWhiteSpace($choice)) {
        Write-Host "Pruning canceled."
        exit 0
    }

    if (-not ($choice.Trim().ToUpper() -ieq 'A')) {
        Write-Host "Pruning canceled."
        exit 0
    } 

    $removedCount = 0

    foreach ($invalidKey in $invalidKeys) {
        if (Remove-Shortcut -inputName $invalidKey) {
            $removedCount++
        }
    }

    Write-Host "Pruned $removedCount invalid shortcut(s) successfully."
    exit 0
}

function Mode_Add {
    $validatedName = Test-ShortcutName $shortcutName
    if (-not $validatedName){
        exit 1
    }
    $shortcutName = $validatedName
    if ([string]::IsNullOrWhiteSpace($shortcutPath)){
        if (-not (IsCurrentValidPath)) {
            exit 1
        }

        $shortcutPath = (Get-Location).ProviderPath
        $resolved = Resolve-TargetFolder $shortcutPath
    }
    else {
        $resolved = Resolve-TargetFolder $shortcutPath
    }

    if (-not $resolved) {
        Write-Error "Folder not found: $shortcutPath"
        exit 1
    }

    $shortcutPath = $resolved

    $prevLines = @(Get-Content -LiteralPath $shortcutsFile -Encoding utf8)
    $newLines = $prevLines + "$shortcutName=$shortcutPath"

    SaveShortcuts -Lines $newLines
    Write-Host "New shortcut named" $shortcutName "added to shortcut list successfully."
    exit 0
}

function Mode_Delete {
    if (-not (Remove-Shortcut -inputName $shortcutName)) {
        Write-Error "No shortcut with given name found!"
        exit 1
    }

    Write-Host "Shortcut named" $shortcutName "removed from shortcut list successfully."
    exit 0
}

function Mode_Clear_All {
    if (IsListEmpty) {
        exit 0
    }
    $confirmation = Read-Host "This action will clear all of the shortcut list. Are you sure? (y/n)"
    if (-not ($confirmation -ieq 'y' -or $confirmation -ieq 'Yes')) {
        Write-Host "Clearing canceled."
        exit 0
    }
    $lines = Get-Content -LiteralPath $shortcutsFile -Encoding utf8
    $newLines = @()
    foreach ($line in $lines) {
        if ($line -match '^\s*#' -or $line -notmatch '=') {
            $newLines+=$line
            continue 
        }
    }
    
    SaveShortcuts -Lines $newLines
    Write-Host "Shortcut list cleared."
    exit 0
}

function Mode_Edit_Name {
    if ($shortcutName -ceq $newName) {
        Write-Error "New name is identical to the current name!"
        exit 1
    }

    $caseOnlyChange = ($shortcutName -ieq $newName)
    $validatedNewName = Test-ShortcutName -inputName:$newName -AllowExisting:$caseOnlyChange
    if (-not $validatedNewName){
        exit 1
    }

    $lines = Get-Content -LiteralPath $shortcutsFile -Encoding utf8
    $newLines = @()
    $found = $false

    foreach ($line in $lines) {
        if ($line -match '^\s*#' -or $line -notmatch '=') {
            $newLines+=$line
            continue 
        }
        $key, $value = $line -split '=', 2
        if ($key.Trim() -ieq $shortcutName) {
            $line = "$validatedNewName=$($value.Trim())"
            $found = $true
        }
        $newLines+=$line
    }

    if (-not $found){
        Write-Error "No shortcut with given name found!"
        exit 1
    }

    SaveShortcuts -Lines $newLines
    Write-Host "Renamed shortcut" $shortcutName "to" $validatedNewName "successfully."
    exit 0
}

function Mode_Edit_Path {
    $lines = Get-Content -LiteralPath $shortcutsFile -Encoding utf8
    $newLines = @()
    $nameFound = $false
    $resolvedPath = Resolve-TargetFolder $shortcutPath

    if (-not $resolvedPath) {
        Write-Error "Folder not found: $shortcutPath"
        exit 1
    }
    $shortcutPath = $resolvedPath

    foreach ($line in $lines) {
        if ($line -match '^\s*#' -or $line -notmatch '=') {
            $newLines+=$line
            continue 
        }
        $key, $value = $line -split '=', 2
        if ($key.Trim() -ieq $shortcutName) {
            $nameFound = $true
            $line = "$($key.Trim())=$shortcutPath"
        }
        $newLines+=$line
    }

    if ($nameFound -eq $false){
        Write-Error "No shortcut with given name found!"
        exit 1
    }

    SaveShortcuts -Lines $newLines
    Write-Host "Path of shortcut named" $shortcutName "changed to" $shortcutPath "successfully."
    exit 0
}

function Mode_Move_Folder {
    $step = 1
    if (-not [string]::IsNullOrWhiteSpace($shortcutName)) {
        if (-not [int]::TryParse($shortcutName, [ref]$step) -or $step -lt 1) {
            Write-Error "Invalid step count: '$shortcutName'. Must be a positive integer!"
            exit 1
        }
    }

    $direction = if ($nextFolder) { $step } else { -$step }
    $result = Move-ToSibling -Direction $direction
    if (-not $result) {
        exit 1
    }
    return $result
}

function Mode_Config {
    $config = Get-HighwayConfig
    $folder = Join-Path (Split-Path $PSScriptRoot -Parent) 'Algorithms'
    $files = @(Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.py', '.ps1', '.exe'} | Sort-Object Name)

    Write-Host "Fuzzy search enabled: $($config.FuzzyEnabled)"
    if ($config.FuzzyEnabled){
        Write-Host "Current algorithm: $($config.Algorithm)"
    }

    $answer = Read-Host "Enable fuzzy search? (y/n, Enter = keep)"
    if ($answer -eq 'y') {
        $config.FuzzyEnabled = $true 
    }
    if ($answer -eq 'n') {
        $config.FuzzyEnabled = $false 
    }

    if (-not $config.FuzzyEnabled) {
        Write-Host "Settings saved."
        $config | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'highway.config.json') -Encoding utf8
        exit 0
    }

    if ($files.Count -eq 0) {
        Write-Error "No algorithms found in $folder"
        exit 1
    }

    for ($i = 0; $i -lt $files.Count; $i++) {
        Write-Host "  [$($i + 1)] $($files[$i].Name)"
    }

    $choice = Read-Host "Choose algorithm number (Enter = keep)"
    $number = 0
    if ([int]::TryParse($choice, [ref]$number) -and $number -ge 1 -and $number -le $files.Count) {
        $config.Algorithm = $files[$number - 1].Name
    } elseif ($choice) {
        Write-Warning "Invalid choice. Keeping current algorithm."
    }

    $config | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'highway.config.json') -Encoding utf8

    Write-Host "Settings saved."
    exit 0
}

function Resolve-ShortcutTarget {
    param([string]$shortcutName)

    $parts = $shortcutName -split '[\\/]', 2
    $base = $parts[0]
    $subpath = if ($parts.Count -eq 2) { $parts[1] } else { '' }

    if (-not $shortcuts.Contains($base)) {
        $config = Get-HighwayConfig
        $match = $null

        if ($config.FuzzyEnabled) {
            $match = Invoke-FuzzySearch $base $config.Algorithm
        }

        if ($match -and (Read-Host "Did you mean '$match'? (y/n)") -eq 'y') {
            $base = $match
        }
        else {
            Write-Error "No shortcut named ${base}"
            exit 1
        }
    }

    $resolvedBase = Resolve-TargetFolder $shortcuts[$base]

    if ([string]::IsNullOrWhiteSpace($resolvedBase)) {
        Write-Error "$base has no valid path in the shortcut list. Run 'highway -p' to prune invalid shortcuts."
        exit 1
    }

    if ([string]::IsNullOrWhiteSpace($subpath)) {
        $fullPath = $resolvedBase
    }
    else {
        $fullPath = Join-Path $resolvedBase $subpath
    }

    if ($createSubFolder) {
        if ([string]::IsNullOrWhiteSpace($subpath)) {
            Write-Host "No subpath to create."
            return $fullPath
        }
        if (($subpath -split '[\\/]') -contains '..') {
            Write-Error "'..' (parent directory) cannot be used as subpath in Create."
            exit 1
        }
        if (Test-Path -LiteralPath $fullPath -PathType Container) {
            return $fullPath
        }

        try {
            $null = [System.IO.Directory]::CreateDirectory($fullPath)
        } catch {
            Write-Error "Could not create folder: $($_.Exception.Message)"
            exit 1
        }
        Write-Host "Subpath folder created: $fullPath"
    }

    return $fullPath

}

function Get-ShortcutTarget {
    if ([string]::IsNullOrWhiteSpace($shortcutName)) {
        Write-Error "Shortcut name cannot be empty. Run 'highway -h' for usage."
        exit 1
    }

    $fullPath = Resolve-ShortcutTarget $shortcutName

    return $fullPath
}

function Open-NewTab {
    param([string]$folder)

    if (-not (Get-Command wt -ErrorAction SilentlyContinue)) {
        Write-Error "Windows Terminal (wt) is required for opening shortcuts in new tab!"
        exit 1
    }

    if (IsDrivePath -targetPath $folder) {
        $folder += "\"
    }
    else {
        $folder = $folder.TrimEnd("\")
    }

    $folder = $folder.Replace(";", "\;")
    wt -w 0 new-tab -d $folder
}

function Open-Target {
    param([string]$folder)

    if (-not (Test-Path -LiteralPath $folder -PathType Container)) {
        Write-Error "Folder not found: $folder!"
        exit 1
    }

    if ($newTab) {
        Open-NewTab $folder
    }
    else {
        Set-Location -LiteralPath $folder
    }
    exit 0
}

$shortcutsFile = Join-Path $PSScriptRoot 'shortcuts.txt'

if (-not (Test-Path -LiteralPath $shortcutsFile -PathType Leaf)) {
    New-Item -ItemType File -Path $shortcutsFile | Out-Null
}

$shortcuts = Get-Shortcuts

switch ($PSCmdlet.ParameterSetName) {
    'Help'           { Mode_Help }
    'Version'        { Mode_Version }
    'Where'          { Mode_Where }
    'List'           { Mode_List }
    'Prune'          { Mode_Prune }
    'Add'            { Mode_Add }
    'Delete'         { Mode_Delete }
    'ClearAll'       { Mode_Clear_All }
    'EditName'       { Mode_Edit_Name }
    'EditPath'       { Mode_Edit_Path }
    'NextFolder'     { Open-Target (Mode_Move_Folder) }
    'PreviousFolder' { Open-Target (Mode_Move_Folder) }
    'Config'         { Mode_Config }
    default          { Open-Target (Get-ShortcutTarget) }
}