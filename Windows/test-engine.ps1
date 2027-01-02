# Builds the engine and runs its tests on Windows. Fails if a test fails, or if none was run.
#   .\Windows\test-engine.ps1          without the slowest comparisons, as on GitHub
#   .\Windows\test-engine.ps1 -All     all of them, which can take an hour or more
#   -Workers 10                        how many cores to use; without it, all but two
#   -Only OASCoreTests                 just these groups
param([switch]$All, [string[]]$Only = @('OASCoreTests', 'OASDataTests', 'OASDistributionsTests', 'OASAppTests', 'OASModelsTests'), [int]$Workers = [Math]::Max(1, [Environment]::ProcessorCount - 2))
$ErrorActionPreference = 'Stop'
$engine = Join-Path $PSScriptRoot '..\Engine'
$version = [regex]::Match((& swift --version | Out-String), 'Swift version (\d+\.\d+(\.\d+)?)').Groups[1].Value
$library = Join-Path $env:SDKROOT '..\..\Library' | Resolve-Path
$testing = Join-Path $library "Testing-$version\usr"
$env:Path = "$testing\bin64;$(Join-Path $library "XCTest-$version\usr\bin64");$env:Path"

$env:OAS_WORKERS = $Workers

Push-Location $engine
try {
    & swift build -j $Workers --build-tests -c release -Xswiftc -enable-testing
    if ($LASTEXITCODE -ne 0) { throw 'The build failed.' }
    $products = Join-Path $engine '.build\out\Products\Release-windows-x86_64' | Resolve-Path
    $testHost = Join-Path $engine '.build\TestHost.exe'
    & swiftc -O (Join-Path $PSScriptRoot 'TestHost\main.swift') -o $testHost -I "$testing\lib\swift\windows" -L "$testing\lib\swift\windows\x86_64"
    if ($LASTEXITCODE -ne 0) { throw 'The test host could not be built.' }

    $slow = 'randomParametersMatch', 'correlatedParametersMatch', 'multinomialParametersMatch', 'multinomialGroupsMatch', 'placedDrawsMatch',
        'multinomialProbitMatches', 'zeroInflatedParametersMatch', 'cmpParametersMatch', 'lindleyMatch',
        'groupedDerivatives' # over an hour on two cores
    $skipped = if ($All) { @() } else { $slow | ForEach-Object { '--skip'; $_ } }
    $failed = @()
    foreach ($tests in $Only) {
        $env:OAS_TEST_DLL = Join-Path $products "$tests.dll"
        # One after another: the models already use several cores each.
        # Swift Testing writes to the error stream, which Windows PowerShell only passes on safely through a file.
        $log = Join-Path $engine ".build\$tests.log"
        $run = Start-Process $testHost -ArgumentList (@('--no-parallel') + $skipped) -NoNewWindow -PassThru -RedirectStandardOutput "$log.out" -RedirectStandardError $log
        $null = $run.Handle # keeps the exit code
        $run.WaitForExit()
        $code = $run.ExitCode
        $lines = Get-Content $log, "$log.out" -Encoding utf8 | ForEach-Object { $_ -replace '\x1b\[[0-9;]*m' }
        $lines | Where-Object { $_ -match 'recorded an issue|failed after|Test run with' } | Write-Output
        if ($code -ne 0 -or -not ($lines -match 'Test run with [1-9]\d* tests? .*passed')) { $failed += $tests }
    }
    if ($failed) { throw "Failed: $($failed -join ', ')" }
    'All tests passed.'
} finally { Pop-Location }
