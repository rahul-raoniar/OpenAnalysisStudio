using System.IO;
using System.Text.Json;

namespace OpenAnalysisStudio;

/// <summary>What the app remembers between starts. Never any data.</summary>
public sealed class Settings
{
    public double PlotWidth { get; set; } = new PlotOptions().Width;
    public double PlotHeight { get; set; } = new PlotOptions().Height;
    public double PlotResolution { get; set; } = 300;
    public double PlotTextScale { get; set; } = 1;
    public double PlotLabelSize { get; set; } = 10;
    public double PlotTickSize { get; set; } = 10;
    public bool PlotUsesInches { get; set; } = !System.Globalization.RegionInfo.CurrentRegion.IsMetric;
    public bool PlotIsPdf { get; set; }

    private static readonly string File = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "OpenAnalysisStudio", "settings.json");
    public static Settings Current { get; } = Load();

    private static Settings Load()
    {
        try { return JsonSerializer.Deserialize<Settings>(System.IO.File.ReadAllText(File)) ?? new(); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return new(); }
    }

    /// <summary>Settings that cannot be saved are not worth an error.</summary>
    public void Save()
    {
        try { Directory.CreateDirectory(Path.GetDirectoryName(File)!); System.IO.File.WriteAllText(File, JsonSerializer.Serialize(this)); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}
