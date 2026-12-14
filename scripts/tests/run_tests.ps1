param(
    [string]$Godot = $env:GODOT_PATH
)

if (-not $Godot) {
    $Godot = (Get-Command godot -ErrorAction Stop).Source
}
$project = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$logDir = Join-Path ([IO.Path]::GetTempPath()) ('evolution-tests-' + [Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($logDir) | Out-Null
Write-Output "Logs: $logDir"
& $Godot --headless --path $project --log-file (Join-Path $logDir 'import.log') --import | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }

$cases = [ordered]@{
    'res://scenes/tests/genome_test.tscn' = 'GENOME TESTS PASSED'
    'res://scenes/tests/phenotype_test.tscn' = 'PHENOTYPE TESTS PASSED'
    'res://scenes/tests/stats_test.tscn' = 'STATS TESTS PASSED'
    'res://scripts/tests/food_catalog_test.gd' = 'FOOD CATALOG TESTS PASSED'
    'res://scripts/tests/food_distribution_test.gd' = 'FOOD DISTRIBUTION TESTS PASSED'
    'res://scripts/tests/perception_test.gd' = 'PERCEPTION TESTS PASSED'
    'res://scripts/tests/ecology_test.gd' = 'ECOLOGY TESTS PASSED'
    'res://scripts/tests/mvp_test.gd' = 'MVP TESTS PASSED'
    'res://scripts/tests/world_test.gd' = 'WORLD TESTS PASSED'
    'res://scripts/tests/lifecycle_test.gd' = 'LIFECYCLE TESTS PASSED'
    'res://scenes/tests/simulation_flow_test.tscn' = 'SIMULATION FLOW TESTS PASSED'
    'res://scenes/tests/world_configuration_test.tscn' = 'WORLD CONFIGURATION TEST PASSED'
    'res://scenes/tests/world_settlement_test.tscn' = 'WORLD SETTLEMENT TEST PASSED'
    'res://scenes/tests/ecosystem_behavior_test.tscn' = 'ECOSYSTEM BEHAVIOR TEST PASSED'
    'res://scenes/tests/world_environment_navigator_test.tscn' = 'WORLD ENVIRONMENT & NAVIGATOR TEST PASSED'
}
foreach ($resource in $cases.Keys) {
    $name = [IO.Path]::GetFileNameWithoutExtension($resource)
    $log = Join-Path $logDir ($name + '.log')
    $arguments = @('--headless', '--path', $project, '--log-file', $log, '--quit-after', '100')
    if ($resource.EndsWith('.gd')) { $arguments += '--script' }
    $arguments += $resource
    & $Godot @arguments | Out-Null
    $code = $LASTEXITCODE
    $content = Get-Content -Raw -Encoding UTF8 -LiteralPath $log
    $marker = $cases[$resource]
    if ($code -ne 0 -or -not $content.Contains($marker) -or $content.Contains('SCRIPT ERROR')) {
        throw "$name failed. See $log"
    }
    ($content -split '\r?\n' | Where-Object { $_.Contains($marker) }) | Write-Output
}
