using System.Globalization;
using System.IO;
using System.Windows;
using System.Windows.Data;
using System.Windows.Media;

namespace OpenAnalysisStudio;

public partial class App : Application
{
    protected override async void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        DispatcherUnhandledException += (_, problem) =>
        {
            MessageBox.Show(problem.Exception.Message, "Open Analysis Studio", MessageBoxButton.OK, MessageBoxImage.Error);
            problem.Handled = true;
        };
        var window = new MainWindow();
        // Help may stay open beside it, but not without it.
        (MainWindow, ShutdownMode) = (window, ShutdownMode.OnMainWindowClose);
        window.Show();
        if (e.Args.FirstOrDefault(File.Exists) is { } path) await window.Open(path);
#if DEBUG
        if (Environment.GetEnvironmentVariable("OAS_SHOTS") is { Length: > 0 } folder) 
        {
            try { await Shots.Take(window, folder); }
            catch (Exception problem) { System.IO.File.WriteAllText(System.IO.Path.Combine(folder, "crash.txt"), problem.ToString()); Shutdown(3); }
        }
#endif
    }
}

/// <summary>The color of a type of variable, as in the Mac app.</summary>
public sealed class KindBrush : IValueConverter
{
    private static readonly Dictionary<string, SolidColorBrush> Brushes = new()
    {
        ["numeric"] = Make(0x2F, 0x7C, 0xF6), ["binary"] = Make(0x9B, 0x51, 0xE0), ["categorical"] = Make(0x1F, 0x9E, 0xA8), ["date"] = Make(0xE8, 0x3E, 0x6B), ["empty"] = Make(0x8E, 0x8E, 0x93),
    };
    private static SolidColorBrush Make(byte r, byte g, byte b) { var x = new SolidColorBrush(Color.FromRgb(r, g, b)); x.Freeze(); return x; }
    public object Convert(object? value, Type type, object? parameter, CultureInfo culture) => Brushes[value as string ?? "empty"];
    public object ConvertBack(object? value, Type type, object? parameter, CultureInfo culture) => throw new NotSupportedException();
}

public sealed class KindGlyph : IValueConverter
{
    public object Convert(object? value, Type type, object? parameter, CultureInfo culture) =>
        value switch { "numeric" => "\uE8EF", "binary" => "\uF08C", "categorical" => "\uE80A", "date" => "\uE787", _ => "\uE711" };
    public object ConvertBack(object? value, Type type, object? parameter, CultureInfo culture) => throw new NotSupportedException();
}

public sealed class ShownIfText : IValueConverter
{
    public object Convert(object? value, Type type, object? parameter, CultureInfo culture) => value is string { Length: > 0 } ? Visibility.Visible : Visibility.Collapsed;
    public object ConvertBack(object? value, Type type, object? parameter, CultureInfo culture) => throw new NotSupportedException();
}
