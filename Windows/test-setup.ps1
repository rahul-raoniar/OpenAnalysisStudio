# Makes a Setup file under another name from dist\app, installs it into a folder of its own, uses the app as a person would, and uninstalls it again.
# It shares no shortcut, file type or entry in Windows' list of apps with the real app, which can stay installed.
param([string]$Folder = (Join-Path $env:TEMP 'OpenAnalysisStudioTest'))
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$inno = "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $inno) { throw 'Inno Setup 6 is not installed.' }
& $inno /Q /DTest "/O$env:TEMP" /FOpenAnalysisStudioTestSetup (Join-Path $PSScriptRoot 'installer.iss')
if ($LASTEXITCODE -ne 0) { throw 'The installer could not be made.' }
$package = Join-Path $env:TEMP 'OpenAnalysisStudioTestSetup.exe'
if (Test-Path $Folder) { throw "$Folder exists already." }
# No Swift or .NET on the path, as on another computer.
$env:Path = "$env:SystemRoot\System32;$env:SystemRoot"; $env:SDKROOT = $null; $env:DOTNET_ROOT = $null
$script:failed = 0
function Test-That($what, $isTrue) { if ($isTrue) { "ok      $what" } else { "FAILED  $what"; $script:failed++ } }

$setup = Start-Process $package -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/MERGETASKS="!desktopicon"', "/DIR=`"$Folder`"" -Wait -PassThru
Test-That 'installs' ($setup.ExitCode -eq 0)
"        $([int]((Get-ChildItem $Folder -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)) MB installed"

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Dialogs {
    delegate bool Each(IntPtr window, IntPtr data);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, Each each, IntPtr data);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr window, StringBuilder name, int length);
    [DllImport("user32.dll")] static extern int GetDlgCtrlID(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr GetDlgItem(IntPtr window, int id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr window, int message, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr window, int message, IntPtr w, StringBuilder text);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr window, int message, IntPtr w, IntPtr l);
    public static IntPtr NameField(IntPtr dialog) {
        IntPtr found = IntPtr.Zero;
        EnumChildWindows(dialog, (w, _) => { var c = new StringBuilder(64); GetClassName(w, c, 64); if (c.ToString() == "Edit" && GetDlgCtrlID(w) == 1001) { found = w; return false; } return true; }, IntPtr.Zero);
        return found;
    }
// Letter by letter: the dialog ignores a name that is set all at once, and would save under its own in Documents.
    public static void Type(IntPtr field, string path) { SendMessage(field, 0x00B1, IntPtr.Zero, (IntPtr)(-1)); SendMessage(field, 0x0102, (IntPtr)8, IntPtr.Zero); foreach (char c in path) SendMessage(field, 0x0102, (IntPtr)c, IntPtr.Zero); }
    public static string Read(IntPtr field) { var b = new StringBuilder(1000); SendMessage(field, 0x000D, (IntPtr)1000, b); return b.ToString(); }
    public static void Save(IntPtr dialog) { PostMessage(GetDlgItem(dialog, 1), 0x00F5, IntPtr.Zero, IntPtr.Zero); }
}
'@
$element = [System.Windows.Automation.AutomationElement]; $below = [System.Windows.Automation.TreeScope]::Descendants
function New-Condition($property, $value) { New-Object System.Windows.Automation.PropertyCondition($property, $value) }
# The name may end in *.
function Find-Part($name, $type) { $window.FindAll($below, (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::$type))) | Where-Object { $_.Current.Name -like $name } | Select-Object -First 1 }
function Get-Text { ($window.FindAll($below, (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::Text))) | ForEach-Object { $_.Current.Name }) -join ' | ' }
function Wait-Text($pattern, $seconds = 10) { $end = (Get-Date).AddSeconds($seconds); do { if ((Get-Text) -match $pattern) { return $true }; Start-Sleep -Milliseconds 250 } while ((Get-Date) -lt $end); $false }
function Select-Part($part) { $part.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select(); Start-Sleep -Milliseconds 500 }
function Push-Button($name) { (Find-Part $name 'Button').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Milliseconds 500 }
function Save-As($path) {
    # UI Automation does not see the name field of this dialog, so it is filled in with window messages.
    foreach ($i in 1..40) {
        $dialog = $window.FindFirst($below, (New-Condition $element::ClassNameProperty '#32770'))
        $name = if ($dialog) { [Dialogs]::NameField([IntPtr]$dialog.Current.NativeWindowHandle) } else { [IntPtr]::Zero }
        if ($name -ne [IntPtr]::Zero) { break }; Start-Sleep -Milliseconds 250
    }
    if ($name -eq [IntPtr]::Zero) { throw 'The name of the file could not be typed.' }
    [Dialogs]::Type($name, $path)
    Start-Sleep -Milliseconds 500
    if ([Dialogs]::Read($name) -ne $path) { throw "The name of the file reads $([Dialogs]::Read($name))." }
    [Dialogs]::Save([IntPtr]$dialog.Current.NativeWindowHandle)
    foreach ($i in 1..80) { if (Test-Path $path) { break }; Start-Sleep -Milliseconds 250 }
    Start-Sleep -Milliseconds 500
}

$app = Start-Process (Join-Path $Folder 'app\OpenAnalysisStudio.exe') -ArgumentList "`"$root\Validation\data\crashes.xlsx`"" -PassThru
try {
    foreach ($i in 1..60) { $app.Refresh(); if ($app.HasExited -or $app.MainWindowHandle -ne 0) { break }; Start-Sleep -Milliseconds 500 }
    if ($app.HasExited) { throw "The app closed by itself, code $($app.ExitCode)." }
    $window = $element::FromHandle($app.MainWindowHandle)
    Test-That 'opens an Excel file' (Wait-Text 'crashes\.xlsx.*600 \| Rows')
    Select-Part (Find-Part 'Data Types' 'ListItem')
    $box = Find-Part 'Type of speed_limit' 'ComboBox'
    $box.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand(); Start-Sleep -Milliseconds 500
    Select-Part ($box.FindAll($below, (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::ListItem)))[1])
    Test-That 'changes a type' (Wait-Text 'Changed by you')
    Select-Part (Find-Part 'Descriptive Statistics' 'ListItem')
    Test-That 'statistics follow the type' (Wait-Text 'speed_limit \| 600 values \| Category')
    Test-That 'statistics of numbers' (Wait-Text '14,250\.2 \| 13,811\.9')
    Select-Part (Find-Part 'Data' 'ListItem'); Push-Button 'Remove'
    Test-That 'removes the data' (Wait-Text 'Drop an Excel or CSV file here')
    Push-Button 'Fit a Model'
    Test-That 'the model example opens Model with its choices' (Wait-Text 'Choose a model.*Explanatory variables')
    Push-Button 'Fit Model'
    Test-That 'fits a model and shows the results' (Wait-Text 'Rows used.*In plain words.*Coefficients')
    Select-Part (Find-Part 'Tests and VIF' 'RadioButton')
    Test-That 'tests of each variable' (Wait-Text 'Each variable.*VIF')
    Select-Part (Find-Part 'Predict' 'RadioButton')
    Test-That 'predicts' (Wait-Text 'Prediction.*')
    # Saves the model, and opens it again further down.
    Select-Part (Find-Part 'Fitted Models' 'ListItem')
    Test-That 'lists the fitted model' (Wait-Text 'Fitted models.*AIC')
    $saved = Join-Path $env:TEMP 'OpenAnalysisStudioTest model.oasmodel'
    Remove-Item $saved -ErrorAction SilentlyContinue
    (Find-Part 'Save All Models*' 'Button').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 1
    Save-As $saved
    Test-That 'saves the model' ((Test-Path $saved) -and (Get-Item $saved).Length -gt 1000)
    # A model would be lost, so the app asks first. The question waits for an answer, so the button is pressed from elsewhere.
    Select-Part (Find-Part 'Data' 'ListItem')
    (Find-Part 'Remove' 'Button').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 1
    $question = $window.FindFirst($below, (New-Condition $element::ClassNameProperty '#32770'))
    Test-That 'asks before a model is lost' ($null -ne $question)
    [Dialogs]::Save([IntPtr]$question.Current.NativeWindowHandle); Start-Sleep 1
    Test-That 'removes the data and the model' (Wait-Text 'Drop an Excel or CSV file here')
    Push-Button 'Compare Before and After'
    Test-That 'the example for before and after shows its effect' (Wait-Text 'Choose a method.*Effect of the intervention.*effect ratio is')
    Select-Part (Find-Part 'Comparison group' 'RadioButton')
    Test-That 'another method gives its own result' (Wait-Text 'Comparison group, before')
    Push-Button 'Open in Model'
    Test-That 'the interrupted time series opens in Model' (Wait-Text 'Choose a model.*What was introduced, and when')
    Select-Part (Find-Part 'Data' 'ListItem'); Push-Button 'Remove'
    Push-Button 'Forecast a Series'
    Test-That 'the time series example opens Model with its choices' (Wait-Text 'Choose a model.*ARIMA.*Steps ahead')
    Push-Button 'Fit Model'
    Test-That 'forecasts a time series' (Wait-Text 'ARIMA.*In plain words.*Forecasts.*2025-12.*Residuals over time' 120)
    Select-Part (Find-Part 'Data' 'ListItem')
    (Find-Part 'Remove' 'Button').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 1
    [Dialogs]::Save([IntPtr]$window.FindFirst($below, (New-Condition $element::ClassNameProperty '#32770')).Current.NativeWindowHandle); Start-Sleep 1
    Test-That 'removes the time series' (Wait-Text 'Drop an Excel or CSV file here')
    Push-Button 'Draw a Plot'
    Test-That 'the plot example opens Visualize' (Wait-Text 'Kind of plot.*price_thousands')
    foreach ($kind in 'Histogram', 'Density', 'Cumulative share', 'Box plot', 'Violin plot', 'Strip plot', 'Means', 'Bar chart', 'Pie chart', 'Line chart', 'Time series', 'Bubble chart', 'Heat map', 'Correlations', 'Scatter plot') {
        Select-Part (Find-Part $kind 'RadioButton'); Start-Sleep -Milliseconds 700
        if (-not (Find-Part 'Save Plot*' 'Button').Current.IsEnabled) { Test-That "draws $kind" $false }
    }
    Test-That 'every kind of plot can be chosen and saved' $true
    # Writes a file through the same windows as a person.
    (Find-Part 'Save Plot*' 'Button').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 2
    Push-Button 'Save*'; Start-Sleep 2
    $picture = Join-Path $env:TEMP 'OpenAnalysisStudioTest plot.png'
    Remove-Item $picture -ErrorAction SilentlyContinue
    Save-As $picture
    Test-That 'saves a plot as PNG' ((Test-Path $picture) -and (Get-Item $picture).Length -gt 10000)
    Remove-Item $picture -ErrorAction SilentlyContinue

    Select-Part (Find-Part 'Data' 'ListItem'); Push-Button 'Remove'; Push-Button 'Run a Test'
    Test-That 'the test example opens its result' (Wait-Text 'Null hypothesis.*In plain words.*Groups')
    # Help is a window of its own. Its page is a document, and its button brings the example back to the main window.
    $main = $window
    function Get-Help { foreach ($i in 1..40) { $found = $element::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, (New-Condition $element::ProcessIdProperty $app.Id)) | Where-Object { $_.Current.Name -eq 'Help' } | Select-Object -First 1; if ($found) { return $found }; Start-Sleep -Milliseconds 250 } }
    function Get-Page { $help.FindFirst($below, (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::Document))).GetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern).DocumentRange.GetText(-1) }
    Push-Button 'Guide'
    $help = Get-Help
    Test-That 'the guide of the test opens in Help' ((Get-Page) -match '(?s)^Welch.*When to use it.*Step by step.*With the example sheet')
    $window = $help
    (Find-Part 'Search Help' 'Edit').GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue('Holt-Winters'); Start-Sleep 1
    Test-That 'Help finds words' ((Get-Page) -match 'Holt')
    $help.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
    $window = $main; Start-Sleep -Milliseconds 500
    Push-Button 'Change'; Push-Button 'Mann*'
    Test-That 'another test can be chosen' (Wait-Text '^(?!.*Choose a test).*Mann.*In plain words')
    foreach ($format in 'Word', 'PDF', 'Excel', 'CSV') {
        $file = Join-Path $env:TEMP ('OpenAnalysisStudioTest result.' + @{ Word = 'docx'; PDF = 'pdf'; Excel = 'xlsx'; CSV = 'csv' }[$format])
        Remove-Item $file -ErrorAction SilentlyContinue
        Push-Button 'Save Results*'
        # The menu is a window of its own.
        $ours = New-Object System.Windows.Automation.AndCondition((New-Condition $element::ProcessIdProperty $app.Id), (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::MenuItem)))
        $item = $element::RootElement.FindAll($below, $ours) | Where-Object { $_.Current.Name -like "* to $format*" } | Select-Object -First 1
        $item.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 1
        Save-As $file
        Test-That "saves the result for $format" ((Test-Path $file) -and (Get-Item $file).Length -gt 200)
        Remove-Item $file -ErrorAction SilentlyContinue
    }
    Select-Part (Find-Part 'Distribution Fitter' 'ListItem')
    $box = Find-Part 'Variable' 'ComboBox'
    $box.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand(); Start-Sleep -Milliseconds 500
    Select-Part ($box.FindAll($below, (New-Condition $element::ControlTypeProperty ([System.Windows.Automation.ControlType]::ListItem))) | Select-Object -Last 1)
    Push-Button 'Fit Distributions'
    Test-That 'fits and ranks distributions' (Wait-Text 'Ranking.*AICc')
    Test-That 'draws the fitted distribution' (Wait-Text 'Cumulative distribution|Observed and fitted counts')
} catch { "FAILED  $($_.Exception.Message)"; $script:failed++ }
finally { if (-not $app.HasExited) { $null = $app.CloseMainWindow(); if (-not $app.WaitForExit(5000)) { $app.Kill() } } }

# A double-click on the file of a saved model starts the app with that file.
$command = (Get-ItemProperty 'HKCU:\Software\Classes\OpenAnalysisStudioTest.Models\shell\open\command' -ErrorAction SilentlyContinue).'(default)'
Test-That 'saved models belong to the app' ($command -like "*$Folder\app\OpenAnalysisStudio.exe*")
$app = Start-Process (Join-Path $Folder 'app\OpenAnalysisStudio.exe') -ArgumentList "`"$saved`"" -PassThru
try {
    foreach ($i in 1..60) { $app.Refresh(); if ($app.HasExited -or $app.MainWindowHandle -ne 0) { break }; Start-Sleep -Milliseconds 500 }
    $window = $element::FromHandle($app.MainWindowHandle)
    Test-That 'a saved model opens with its results' (Wait-Text 'Rows used.*In plain words.*Coefficients')
} catch { "FAILED  $($_.Exception.Message)"; $script:failed++ }
finally { if (-not $app.HasExited) { $null = $app.CloseMainWindow(); if (-not $app.WaitForExit(5000)) { $app.Kill() } } }
Remove-Item $saved -ErrorAction SilentlyContinue

$remove = Start-Process (Join-Path $Folder 'unins000.exe') -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -Wait -PassThru
Start-Sleep 2
Test-That 'uninstalls and leaves nothing behind' ($remove.ExitCode -eq 0 -and -not (Test-Path $Folder))
Remove-Item $package
if ($script:failed) { exit 1 }
