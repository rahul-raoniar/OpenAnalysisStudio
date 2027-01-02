# Builds the Windows app: the Swift engine as a DLL, then the screens with everything they need beside them.
#   .\Windows\build-app.ps1               makes Windows\dist\app\OpenAnalysisStudio.exe
#   .\Windows\build-app.ps1 -Installer    and Windows\dist\OpenAnalysisStudioSetup.exe, with Inno Setup 6
param([switch]$Installer, [int]$Workers = [Math]::Max(1, [Environment]::ProcessorCount - 2))
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path (Join-Path $PSScriptRoot '..\Engine')).Path
$version = [regex]::Match((& swift --version | Out-String), 'Swift version (\d+\.\d+(\.\d+)?)').Groups[1].Value

Push-Location $engine
try {
    & swift build -j $Workers -c release --scratch-path .build\bridge --product OASBridge
    if ($LASTEXITCODE -ne 0) { throw 'The engine could not be built.' }
} finally { Pop-Location }

$parts = Join-Path $engine '.build\windows-app'
New-Item -ItemType Directory -Force $parts | Out-Null
Copy-Item (Join-Path $engine '.build\bridge\out\Products\Release-windows-x86_64\OASBridge.dll') $parts
# Swift's runtime, with Microsoft's C++ runtime that comes with it.
$runtime = Resolve-Path (Join-Path $env:SDKROOT "..\..\..\..\..\..\Runtimes\$version\usr\bin")
Get-ChildItem $runtime -Filter *.dll | Where-Object Name -NotIn 'swiftRemoteMirror.dll', 'FoundationNetworking.dll', 'swiftDistributed.dll', 'swift_Differentiation.dll' | Copy-Item -Destination $parts

$app = Join-Path $PSScriptRoot 'dist\app'
# Publishing leaves the files of earlier builds, which would go into the installer.
if (Test-Path $app) { Remove-Item -Recurse -Force $app }
& dotnet publish (Join-Path $PSScriptRoot 'App\OpenAnalysisStudio.csproj') -c Release --self-contained -o $app -nologo
if ($LASTEXITCODE -ne 0) { throw 'The app could not be built.' }

if ($Installer) {
    $inno = "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $inno) { throw 'Inno Setup 6 is not installed.' }
    & $inno /Qp (Join-Path $PSScriptRoot 'installer.iss')
    if ($LASTEXITCODE -ne 0) { throw 'The installer could not be built.' }
}
