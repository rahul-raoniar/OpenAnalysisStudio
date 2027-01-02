using System.IO;
using SkiaSharp;

namespace OpenAnalysisStudio;

/// <summary>Lays a report out on pages, from the top down, as the Mac app does. Its plots stay sharp at any size.</summary>
public static class ReportPdf
{
    private const float Margin = 54;

    public static PlotOptions Options(Report report, PlotContent plot) => new() { Width = report.PlotWidth, Height = report.PlotHeight, DotsPerInch = 200, XLabel = plot.XLabel, YLabel = plot.YLabel };

    public static byte[] Make(Report report)
    {
        using var stream = new MemoryStream();
        using (var document = SKDocument.CreatePdf(stream, new SKDocumentPdfMetadata { Title = report.Title, Creator = "Open Analysis Studio" }))
        {
            new Writer(document, report).Write();
            document.Close();
        }
        return stream.ToArray();
    }

    private sealed class Writer(SKDocument document, Report report)
    {
        private readonly float width = (float)report.Width - 2 * Margin;
        private SKCanvas canvas = null!;
        private float y;
        private int number;

        private float Left => (float)report.Height - Margin - y;

        private void StartPage()
        {
            if (number > 0) EndPage();
            number++;
            canvas = document.BeginPage((float)report.Width, (float)report.Height);
            y = Margin;
        }

        private void EndPage()
        {
            using var text = new PlotText(9);
            text.Draw(canvas, number.ToString(), (float)report.Width / 2, (float)report.Height - 36, SKColors.DarkGray, 0.5f);
            document.EndPage();
        }

        /// <summary>Breaks between words, and within one that is wider than the line.</summary>
        private static List<string> Lines(PlotText font, string text, float width)
        {
            var lines = new List<string>();
            foreach (var paragraph in text.Split('\n'))
            {
                var line = "";
                foreach (var word in paragraph.Split(' '))
                {
                    var longer = line.Length == 0 ? word : line + " " + word;
                    if (font.Width(longer) <= width) { line = longer; continue; }
                    if (line.Length > 0) lines.Add(line);
                    line = word;
                    while (line.Length > 1 && font.Width(line) > width)
                    {
                        var n = line.Length - 1;
                        while (n > 1 && font.Width(line[..n]) > width) n--;
                        if (char.IsHighSurrogate(line[n - 1]) && n > 1) n--;
                        lines.Add(line[..n]);
                        line = line[n..];
                    }
                }
                lines.Add(line);
            }
            return lines;
        }

        private void Put(string text, float size, float after, bool isBold = false, bool isQuiet = false)
        {
            using var font = new PlotText(size, isBold);
            foreach (var line in Lines(font, text, width))
            {
                if (Left < font.Height) StartPage();
                font.Draw(canvas, line, Margin, y, isQuiet ? new SKColor(85, 85, 85) : SKColors.Black);
                y += font.Height;
            }
            y += after;
        }

        public void Write()
        {
            StartPage();
            Put(report.Title, 18, 10, isBold: true);
            for (var i = 0; i < report.Parts.Length; i++)
            {
                var part = report.Parts[i];
                switch (part.Kind)
                {
                    case "heading":
                        y += 10;
                        // A heading stays with the first lines of what follows.
                        if (Left < (i + 1 < report.Parts.Length && report.Parts[i + 1].Plot is not null ? (float)report.PlotHeight + 60 : 60)) StartPage();
                        Put(part.Text, 13, 6, isBold: true);
                        break;
                    case "paragraph": Put(part.Text, 10.5f, 6); break;
                    case "note": Put(part.Text, 9, 4, isQuiet: true); break;
                    case "table": Table(part); break;
                    case "plot":
                        var (wide, high) = ((float)report.PlotWidth, (float)report.PlotHeight);
                        if (Left < high + 30) StartPage();
                        Put(part.Text, 10.5f, 6);
                        canvas.Save();
                        canvas.Translate(Margin + (width - wide) / 2, y);
                        PlotImage.Draw(canvas, part.Plot!, Options(report, part.Plot!));
                        canvas.Restore();
                        y += high + 10;
                        break;
                }
            }
            EndPage();
        }

        private void Table(ReportPart table)
        {
            var columns = table.Headers.Length;
            if (columns == 0) return;
            var size = columns > 8 ? 7.5f : 8.5f;
            using var plain = new PlotText(size);
            using var bold = new PlotText(size, true);
            List<List<string>> Cells(string[] row, PlotText font) => [.. Enumerable.Range(0, columns).Select(j => Lines(font, j < row.Length ? row[j] : "", (float)table.Widths[j] - 6))];
            float Height(List<List<string>> cells, PlotText font) => cells.Max(c => c.Count) * font.Height + 6;
            void Rule(float thickness) { using var line = new SKPaint { Color = SKColors.Black, StrokeWidth = thickness, Style = SKPaintStyle.Stroke, IsAntialias = true }; canvas.DrawLine(Margin, y, Margin + width, y, line); }
            void Row(List<List<string>> cells, PlotText font)
            {
                var x = Margin;
                for (var j = 0; j < columns; j++)
                {
                    var w = (float)table.Widths[j];
                    for (var k = 0; k < cells[j].Count; k++) font.Draw(canvas, cells[j][k], table.IsNumber[j] ? x + w - 3 : x + 3, y + 3 + k * font.Height, SKColors.Black, table.IsNumber[j] ? 1 : 0);
                    x += w;
                }
                y += Height(cells, font);
            }
            var top = Cells(table.Headers, bold);
            void Header() { Rule(0.8f); Row(top, bold); Rule(0.4f); }
            if (Left < Height(top, bold) + 20) StartPage();
            Header();
            foreach (var row in table.Rows)
            {
                var cells = Cells(row, plain);
                if (Left < Height(cells, plain)) { Rule(0.8f); StartPage(); Header(); }
                Row(cells, plain);
            }
            Rule(0.8f);
            y += 10;
        }
    }
}
