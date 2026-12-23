<# : Double-click me. Batch above, PowerShell below, in one file.
@echo off
chcp 65001 >nul
title Command and Conquer
set "CNC_SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:CNC_SELF, [Text.Encoding]::UTF8))" & (if not defined CNC_TEST pause) & exit /b
#>

# For the player (Windows). One double-click:
#   1. copies what the add-ons saved into one file on the desktop;
#   2. puts the latest version of the add-ons in the game;
#   3. replaces itself by its latest version.
# It sends nothing anywhere. CNC_* variables are for the automatic test.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$zipUrl  = 'https://github.com/silentdany/command-and-conquer/archive/refs/heads/main.zip'
$app     = if ($env:CNC_APP) { $env:CNC_APP } else { Join-Path $env:LOCALAPPDATA 'CommandAndConquer' }
$desktop = if ($env:CNC_DESKTOP) { $env:CNC_DESKTOP } else { [Environment]::GetFolderPath('Desktop') }
$memory  = Join-Path $app 'game.txt'
$addons  = [ordered]@{ 'CommandAndConquer' = 'CommandAndConquer'; 'CnCProbe' = 'probe\CnCProbe' }
$reportName = 'CommandAndConquer-rapport.txt'

function Say($text, $color = 'Gray') { Write-Host "  $text" -ForegroundColor $color }

# The folder that holds Interface and WTF, from that folder or one inside it.
function GameOf($path) {
  $path = "$path".Trim().Trim('"')
  while ($path) {
    if (Test-Path -LiteralPath (Join-Path $path 'Interface\AddOns') -PathType Container) { return $path }
    $path = Split-Path $path -Parent
  }
}

function FindGame {
  if (Test-Path -LiteralPath $memory) {
    $known = GameOf ([IO.File]::ReadAllText($memory))
    if ($known) { return $known }
  }
  # Dropped in the game's own folder.
  $here = GameOf (Split-Path $env:CNC_SELF -Parent)
  if ($here) { return $here }
  $roots = @()
  if ($env:CNC_GAMES) { $roots += $env:CNC_GAMES }
  else {
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft', 'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
      $entry = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
      if ($entry -and $entry.InstallPath) { $roots += Split-Path $entry.InstallPath.TrimEnd('\') -Parent }
    }
    foreach ($drive in Get-PSDrive -PSProvider FileSystem) {
      foreach ($place in '', 'Program Files (x86)\', 'Program Files\', 'Games\', 'Jeux\', 'Battle.net\') {
        $roots += "$($drive.Root)$($place)World of Warcraft"
      }
    }
  }
  # Several games share the root (_retail_, _classic_...): ours has our add-on.
  $flavors = $roots | Select-Object -Unique | Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
    ForEach-Object { Get-ChildItem -LiteralPath $_ -Directory -Filter '_*_' }
  foreach ($flavor in $flavors) {
    if (Test-Path -LiteralPath (Join-Path $flavor.FullName 'Interface\AddOns\CommandAndConquer')) { return $flavor.FullName }
  }
  if ($env:CNC_TEST) { return $null }
  Say "Je ne trouve pas le jeu. Colle ici le chemin du dossier AddOns de Forever, puis Entrée." Yellow
  return GameOf (Read-Host '  Chemin')
}

function Collect($game) {
  $wtf = Join-Path $game 'WTF\Account'
  $files = @()
  if (Test-Path -LiteralPath $wtf) {
    $files = @(Get-ChildItem -LiteralPath $wtf -Recurse -File -Filter 'C*.lua' |
      Where-Object { $_.Directory.Name -eq 'SavedVariables' -and $_.BaseName -in 'CommandAndConquer', 'CnCProbe' } | Sort-Object FullName)
  }
  if ($files.Count -eq 0) {
    Say "Rien à récupérer pour l'instant : joue un peu, quitte le jeu, puis relance-moi." Yellow
    return $null
  }
  # The name of the account folder stays on this computer.
  $accounts = @{}
  $text = New-Object Text.StringBuilder
  foreach ($file in $files) {
    $parts = $file.FullName.Substring($wtf.Length).TrimStart('\').Split('\')
    if (-not $accounts.ContainsKey($parts[0])) { $accounts[$parts[0]] = "account$($accounts.Count + 1)" }
    $parts[0] = $accounts[$parts[0]]
    [void]$text.Append("--@@ $($parts -join '/')`n").Append([IO.File]::ReadAllText($file.FullName, [Text.Encoding]::UTF8)).Append("`n")
    Say ("{0}  ({1:dd/MM HH:mm})" -f $file.Name, $file.LastWriteTime)
  }
  $out = Join-Path $desktop $reportName
  [IO.File]::WriteAllText($out, $text.ToString())
  return $out
}

# Downloads the latest version and returns its folder.
function Download {
  $work = Join-Path $app 'download'
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $work | Out-Null
  $zip = Join-Path $work 'latest.zip'
  if ($env:CNC_ZIP) { Copy-Item -LiteralPath $env:CNC_ZIP -Destination $zip }
  else { Invoke-WebRequest -UseBasicParsing -Uri $zipUrl -OutFile $zip }
  $out = Join-Path $work 'files'
  Expand-Archive -LiteralPath $zip -DestinationPath $out
  $root = (Get-ChildItem -LiteralPath $out -Directory | Select-Object -First 1).FullName
  foreach ($name in $addons.Keys) {
    if (-not (Test-Path -LiteralPath (Join-Path $root "$($addons[$name])\$name.toc"))) { throw "$name manque dans le téléchargement" }
  }
  return $root
}

function Install($root, $game) {
  foreach ($name in $addons.Keys) {
    $to = Join-Path $game "Interface\AddOns\$name"
    if (Test-Path -LiteralPath $to) {
      $linked = (Get-Item -LiteralPath $to -Force).Attributes -band [IO.FileAttributes]::ReparsePoint
      if ($linked -or (Test-Path -LiteralPath (Join-Path $to '.git'))) {
        Say "$name : dossier de développement, je n'y touche pas." Yellow
        continue
      }
      Remove-Item -LiteralPath $to -Recurse -Force
    }
    Copy-Item -LiteralPath (Join-Path $root $addons[$name]) -Destination $to -Recurse
    $version = (Select-String -LiteralPath (Join-Path $to "$name.toc") -Pattern '^## Version:\s*(\S+)').Matches[0].Groups[1].Value
    Say "$name $version installé" Green
  }
}

function RenewMyself($root) {
  $new = Join-Path $root 'tools\CnC.cmd'
  if (-not (Test-Path -LiteralPath $new)) { return }
  if ((Get-FileHash -LiteralPath $new).Hash -ne (Get-FileHash -LiteralPath $env:CNC_SELF).Hash) {
    Copy-Item -LiteralPath $new -Destination $env:CNC_SELF -Force
  }
}

try {
  Write-Host "`n  COMMAND & CONQUER`n" -ForegroundColor Red
  $game = FindGame
  if (-not $game) { throw 'Dossier du jeu introuvable.' }
  New-Item -ItemType Directory -Force -Path $app | Out-Null
  [IO.File]::WriteAllText($memory, $game)
  Say $game
  $running = Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'WowUp*' }

  Write-Host "`n  1. Tes données" -ForegroundColor White
  if ($running) { Say 'Le jeu est ouvert : il n''écrit ses fichiers qu''en quittant ou avec /reload.' Yellow }
  $report = Collect $game

  Write-Host "`n  2. Les add-ons" -ForegroundColor White
  $root = Download
  Install $root $game
  RenewMyself $root

  if ($report) {
    Write-Host "`n  C'est prêt. Glisse $reportName (sur ton Bureau) dans la conversation.`n" -ForegroundColor Green
    if (-not $env:CNC_TEST) { Start-Process explorer.exe "/select,`"$report`"" }
  } else { Write-Host "`n  C'est prêt. Bon jeu !`n" -ForegroundColor Green }
  # The game lists the files of the add-ons when it starts, not at /reload.
  if ($running) { Write-Host "  IMPORTANT : ferme complètement le jeu et relance-le. Un /reload ne suffit pas.`n" -ForegroundColor Yellow }
  exit 0
} catch {
  Write-Host "`n  Ça n'a pas marché : $($_.Exception.Message)" -ForegroundColor Red
  Write-Host "  Envoie une capture de cette fenêtre dans la conversation.`n"
  exit 1
}
