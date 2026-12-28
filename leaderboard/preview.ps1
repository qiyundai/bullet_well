param(
    [switch]$Test,
    [switch]$Wide,
    [string]$Godot
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$keyPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'QuietAtlas/BulletWell/leaderboard-preview.dpapi'
if (-not (Test-Path -LiteralPath $keyPath)) {
    throw 'Private preview access has not been configured for this Windows user.'
}
if (-not $Godot) {
    $Godot = Join-Path $root 'build/monetization/engine/Godot_v4.7.2-stable_win64_console.exe'
    if (-not (Test-Path -LiteralPath $Godot)) {
        $Godot = (Get-Command godot -CommandType Application).Source
    }
}
$start = [System.Diagnostics.ProcessStartInfo]::new()
$start.FileName = $Godot
$start.WorkingDirectory = $root
$start.UseShellExecute = $false
$start.Environment['BULLET_WELL_PREVIEW_KEY'] = Get-Content -LiteralPath $keyPath | ConvertTo-SecureString | ConvertFrom-SecureString -AsPlainText
if ($Test) {
    $start.ArgumentList.Add('--headless')
    $start.ArgumentList.Add('res://tests/leaderboard.tscn')
}
$start.ArgumentList.Add('--')
$start.ArgumentList.Add('leaderboard-preview')
if ($Wide) {
    $start.ArgumentList.Add('wide')
}
$game = [System.Diagnostics.Process]::Start($start)
$game.WaitForExit()
exit $game.ExitCode
