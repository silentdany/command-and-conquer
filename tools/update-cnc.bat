@echo off
rem Remplace par CnC.cmd : ce fichier le pose sur le Bureau et le lance.
rem Ensuite, seul CnC.cmd sert (rapport et mise a jour en un double-clic).
setlocal
set "AT=%~dp0"
if not defined CNC_URL set "CNC_URL=https://raw.githubusercontent.com/silentdany/command-and-conquer/main/tools/CnC.cmd"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';" ^
  "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12;" ^
  "$app = $env:CNC_APP; if (-not $app) { $app = Join-Path $env:LOCALAPPDATA 'CommandAndConquer' };" ^
  "$desk = $env:CNC_DESKTOP; if (-not $desk) { $desk = [Environment]::GetFolderPath('Desktop') };" ^
  "New-Item -ItemType Directory -Force -Path $app | Out-Null;" ^
  "[IO.File]::WriteAllText((Join-Path $app 'game.txt'), $env:AT);" ^
  "$got = Join-Path $app 'CnC.cmd';" ^
  "(New-Object Net.WebClient).DownloadFile($env:CNC_URL, $got);" ^
  "$text = [IO.File]::ReadAllText($got, [Text.Encoding]::UTF8) -replace '\r?\n', ([string][char]13 + [char]10);" ^
  "$to = Join-Path $desk 'CnC.cmd';" ^
  "[IO.File]::WriteAllText($to, $text);" ^
  "Write-Host '  CnC.cmd est sur ton Bureau : la prochaine fois, double-clique seulement lui.';" ^
  "& cmd.exe /c ([char]34 + [char]34 + $to + [char]34 + [char]34)"
if errorlevel 1 (
  echo   Le telechargement a echoue. Envoie une capture de cette fenetre dans la conversation.
  if not defined CNC_TEST pause
)
