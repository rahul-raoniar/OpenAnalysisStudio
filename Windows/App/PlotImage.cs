using System.Buffers.Binary;
using System.IO;
using System.Text;
using SkiaSharp;

namespace OpenAnalysisStudio;

/// <summary>How a plot is saved, in points, 72 to the inch. The same limits as in the Mac app.</summary>
public sealed record PlotOptions
{
    public const double SmallestSide = 72, LargestSide = 1440, MostPixels = 150_000_000;
    public double Width { get; init; } = 17 / 2.54 * 72;
    public double Height { get; init; } = 12 / 2.54 * 72;
    public double DotsPerInch { get; init; } = 300;
    /// <summary>1 prints the plot as large as on screen: its lines, points and all text but that of the axes.</summary>
    public double TextScale { get; init; } = 1;
    public double LabelSize { get; init; } = 10;
    public double TickSize { get; init; } = 10;
    public string XLabel { get; init; } = "";
    public string YLabel { get; init; } = "";
    /// <summary>Printed under the plot.</summary>
    public string? Note { get; init; }

    public int PixelWidth => (int)Math.Ceiling(Width / 72 * DotsPerInch - 1e-9);
    public int PixelHeight => (int)Math.Ceiling(Height / 72 * DotsPerInch - 1e-9);
    public bool HasAllowedSize => Width is >= SmallestSide and <= LargestSide && Height is >= SmallestSide and <= LargestSide;
    public bool HasAllowedPixels => DotsPerInch is >= 72 and <= 1200 && (double)PixelWidth * PixelHeight <= MostPixels;
}

/// <summary>Draws a plot for print: on white whatever the app's appearance.</summary>
public static class PlotImage
{
    public static void Draw(SKCanvas canvas, PlotContent content, PlotOptions o)
    {
        using (var paper = new SKPaint { Color = SKColors.White }) canvas.DrawRect(0, 0, (float)o.Width + 1, (float)o.Height + 1, paper);
        // Laid out larger or smaller and then scaled, which changes the text with it.
        var scale = (float)o.TextScale;
        canvas.Scale(scale);
        var area = new SKRect(12, 12, (float)o.Width / scale - 12, (float)o.Height / scale - 12);
        if (o.Note is { } note)
        {
            using var text = new PlotText(8 / scale);
            text.Draw(canvas, text.Fitted(note, area.Width), area.Left, area.Bottom - text.Height, SKColors.Black);
            area.Bottom -= text.Height + 6;
        }
        var look = new PlotLook(13, 11, (float)o.LabelSize / scale, (float)o.TickSize / scale, 10, 10, SKColors.Black, SKColors.Black, new SKColor(0, 0, 0, 38));
        new PlotDrawing(content, look, o.XLabel, o.YLabel).Draw(canvas, area);
    }

    public static byte[] Png(PlotContent content, PlotOptions o)
    {
        using var surface = SKSurface.Create(new SKImageInfo(o.PixelWidth, o.PixelHeight, SKColorType.Rgba8888, SKAlphaType.Opaque)) ?? throw new InvalidOperationException("There is not enough memory for an image of this size.");
        surface.Canvas.Scale((float)(o.DotsPerInch / 72));
        Draw(surface.Canvas, content, o);
        using var image = surface.Snapshot();
        using var data = image.Encode(SKEncodedImageFormat.Png, 100);
        return WithResolution(data.ToArray(), o.DotsPerInch);
    }

    public static byte[] Pdf(PlotContent content, PlotOptions o)
    {
        using var stream = new MemoryStream();
        using (var document = SKDocument.CreatePdf(stream, new SKDocumentPdfMetadata { Title = content.Title, Creator = "Open Analysis Studio" }))
        {
            Draw(document.BeginPage((float)o.Width, (float)o.Height), content, o);
            document.EndPage();
            document.Close();
        }
        return stream.ToArray();
    }

    /// <summary>Programs that place the image read its resolution from the chunk pHYs, in pixels per metre. It stands right after the first chunk.</summary>
    private static byte[] WithResolution(byte[] png, double dpi)
    {
        const int afterHeader = 8 + 25;
        var chunk = new byte[21];
        var perMetre = (uint)Math.Round(dpi / 0.0254);
        BinaryPrimitives.WriteUInt32BigEndian(chunk, 9);
        Encoding.ASCII.GetBytes("pHYs").CopyTo(chunk, 4);
        BinaryPrimitives.WriteUInt32BigEndian(chunk.AsSpan(8), perMetre);
        BinaryPrimitives.WriteUInt32BigEndian(chunk.AsSpan(12), perMetre);
        chunk[16] = 1;
        var crc = 0xFFFFFFFFu;
        foreach (var b in chunk.AsSpan(4, 13)) { crc ^= b; for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? crc >> 1 ^ 0xEDB88320u : crc >> 1; }
        BinaryPrimitives.WriteUInt32BigEndian(chunk.AsSpan(17), ~crc);
        return [.. png.AsSpan(0, afterHeader), .. chunk, .. png.AsSpan(afterHeader)];
    }
}
