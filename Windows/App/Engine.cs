using System.Runtime.InteropServices;
using System.Text.Json;

namespace OpenAnalysisStudio;

/// <summary>An answer of the engine that the user should read.</summary>
public sealed class EngineException(string message) : Exception(message);

/// <summary>Calls the Swift engine. Requests and replies are JSON; see Bridge.swift.</summary>
public static partial class Engine
{
    private static readonly JsonSerializerOptions Options = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    [LibraryImport("OASBridge", EntryPoint = "oas_call", StringMarshalling = StringMarshalling.Utf8)]
    private static partial IntPtr Call(string request);

    [LibraryImport("OASBridge", EntryPoint = "oas_free")]
    private static partial void Free(IntPtr text);

    private sealed record Reply<T>(T? Value, string? Error);

    public static T? Ask<T>(object request)
    {
        var text = Call(JsonSerializer.Serialize(request, Options));
        try
        {
            var reply = JsonSerializer.Deserialize<Reply<T>>(Marshal.PtrToStringUTF8(text) ?? "{}", Options)!;
            return reply.Error is null ? reply.Value : throw new EngineException(reply.Error);
        }
        finally { Free(text); }
    }

    /// <summary>For requests that can take a while, so that the window keeps responding.</summary>
    public static Task<T?> AskAsync<T>(object request) => Task.Run(() => Ask<T>(request));
}

public sealed record Kind(string Id, string Title);
public sealed record Hint(string Text, string Symbol);
public sealed record Cell(string Text, bool IsMissing);

public sealed record Variable(int Id, string Name, Kind Kind, Kind Detected, Kind[] Allowed, string Summary, string? Missing, int[] Bars, Hint[] Hints)
{
    /// <summary>Heights for the small chart, up to 34.</summary>
    public double[] BarHeights => Bars.Length < 2 ? [] : [.. Bars.Select(b => b == 0 ? 0 : Math.Max(1, 34.0 * b / Bars.Max()))];
    public bool HasBars => Bars.Length > 1;
    public bool CanChange => Allowed.Length > 1;
    public bool IsChanged => Kind.Id != Detected.Id;
    public string ResetText => $"Changed by you. Reset to {Detected.Title}";
    public string PickerName => $"Type of {Name}";
}

public sealed record DataFile(string Name, bool IsExample, string? Guide, int RowCount, int MissingCount, string[] Warnings, string? Sheet, string[] Sheets, Variable[] Variables)
{
    public string RowText => RowCount.ToString("N0");
    public string VariableText => Variables.Length.ToString("N0");
    public string MissingText => MissingCount.ToString("N0");
    public bool HasSheets => Sheets.Length > 1;
}

public sealed record StatisticsRow(string Name, string Detail, string[] Values);
public sealed record Level(string Name, double Share, string Rows, string Percent);
public sealed record Frequency(string Name, string Detail, string Kind, Level[] Levels, string? Note);
public sealed record Statistics(string[] NumericHeaders, StatisticsRow[] Numeric, Frequency[] Frequencies, StatisticsRow[] Dates);
