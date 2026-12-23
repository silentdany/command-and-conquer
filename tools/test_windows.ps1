# Runs tools/CnC.cmd, then the old tools/update-cnc.bat, against a fake game
# folder (.github/workflows/windows.yml).
$ErrorActionPreference = 'Stop'
function Check($what, $ok) {
  if (-not $ok) { throw "FAILED: $what" }
  Write-Host "ok  $what"
}

$repo = (Get-Location).Path
$box = Join-Path $env:RUNNER_TEMP "it's a (test) box"
$forever = "$box\World of Warcraft\_forever_"
$other = "$box\World of Warcraft\_retail_"
$account = "$forever\WTF\Account\12345678#1"
foreach ($dir in "$forever\Interface\AddOns\CommandAndConquer", "$forever\Interface\AddOns\Other", "$other\Interface\AddOns",
  "$account\SavedVariables", "$account\Realm\Test-One\SavedVariables", "$box\desk") {
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
}
Set-Content "$forever\Interface\AddOns\CommandAndConquer\Old.lua" 'old'
Set-Content "$forever\Interface\AddOns\Other\Keep.lua" 'keep'
$accent = "CnCProbeDB = { zone = `"Bassin d'Arathi, $([char]0xE9)t$([char]0xE9)`" }`n"
[IO.File]::WriteAllText("$account\SavedVariables\CnCProbe.lua", $accent)
[IO.File]::WriteAllText("$account\SavedVariables\CommandAndConquer.lua", "CnCDB = {}`n")
[IO.File]::WriteAllText("$account\SavedVariables\Other.lua", "SECRET`n")

# What GitHub gives: one folder in a zip.
& git archive --format=zip --prefix=command-and-conquer-main/ -o "$env:RUNNER_TEMP\main.zip" HEAD
if ($LASTEXITCODE -ne 0) { throw 'git archive' }

# Not the version of the zip: it must replace itself.
Copy-Item "$repo\tools\CnC.cmd" "$box\CnC.cmd"
Add-Content "$box\CnC.cmd" '# older'

$env:CNC_TEST = '1'
$env:CNC_ZIP = "$env:RUNNER_TEMP\main.zip"
$env:CNC_APP = "$box\app"
$env:CNC_DESKTOP = "$box\desk"
$env:CNC_GAMES = "$box\World of Warcraft"

function CheckAll($script) {
  $said = (& cmd.exe /c "`"$script`"") -join "`n"
  Write-Host $said
  Check 'says it is ready' ($said.Contains('Glisse CommandAndConquer-rapport.txt'))
  $report = [IO.File]::ReadAllText("$box\desk\CommandAndConquer-rapport.txt", [Text.Encoding]::UTF8)
  Check 'both files are there' (([regex]::Matches($report, '(?m)^--@@ account1/')).Count -eq 2)
  Check 'accents survive' ($report.Contains($accent))
  Check 'nothing of the other add-ons, nor the account' (-not $report.Contains('SECRET') -and -not $report.Contains('12345678'))
  Check 'the old version is gone' (-not (Test-Path "$forever\Interface\AddOns\CommandAndConquer\Old.lua"))
  Check 'both add-ons are in' ((Test-Path "$forever\Interface\AddOns\CommandAndConquer\Media\icon_ring.tga") -and (Test-Path "$forever\Interface\AddOns\CnCProbe\Recorder.lua"))
  Check 'other add-ons and other games are left alone' ((Test-Path "$forever\Interface\AddOns\Other\Keep.lua") -and -not (Test-Path "$other\Interface\AddOns\CommandAndConquer"))
  Check 'saved data is left alone' ((Get-Content -Raw "$account\SavedVariables\CommandAndConquer.lua") -eq "CnCDB = {}`n")
}

foreach ($round in 1, 2) {
  Write-Host "--- round $round"
  Remove-Item "$box\desk\*"
  CheckAll "$box\CnC.cmd"
  Check 'it renewed itself' ((Get-FileHash "$box\CnC.cmd").Hash -eq (Get-FileHash "$repo\tools\CnC.cmd").Hash)
}

Write-Host '--- the old updater hands over'
Remove-Item "$box\desk\*"
Remove-Item "$box\app" -Recurse -Force
Set-Content "$forever\Interface\AddOns\CommandAndConquer\Old.lua" 'old'
$env:CNC_GAMES = "$box\nowhere" # it tells where the game is
$env:CNC_URL = ([Uri]"$repo\tools\CnC.cmd").AbsoluteUri
Copy-Item "$repo\tools\update-cnc.bat" "$forever\Interface\AddOns\update-cnc.bat"
CheckAll "$forever\Interface\AddOns\update-cnc.bat"
Check 'the new one is on the desktop' ((Get-FileHash "$box\desk\CnC.cmd").Hash -eq (Get-FileHash "$repo\tools\CnC.cmd").Hash)

Write-Host '--- no game'
Remove-Item "$box\app\game.txt"
$said = (& cmd.exe /c "`"$box\CnC.cmd`"") -join "`n"
Check 'says that the game is missing' ($said.Contains('Dossier du jeu introuvable') -and -not $said.Contains('Glisse'))
exit 0
