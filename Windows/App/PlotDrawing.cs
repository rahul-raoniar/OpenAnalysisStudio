using System.Globalization;
using SkiaSharp;

namespace OpenAnalysisStudio;

/// <summary>The sizes of the text, in the unit of the drawing, and its colors.</summary>
public sealed record PlotLook(float Title, float PanelTitle, float Label, float Tick, float Legend, float Bar, SKColor Ink, SKColor Quiet, SKColor Grid);

/// <summary>Draws a prepared plot: its panels, one pair of axis labels for all of them, and the legend. The screen, PNG and PDF all use this.</summary>
public sealed class PlotDrawing(PlotContent content, PlotLook look, string xLabel, string yLabel)
{
    /// <summary>The plot's own area of each panel, for the pointer.</summary>
    public List<(int Panel, SKRect Area)> Areas { get; } = [];

    private bool IsPie => content.Kind == "pie";
    private bool IsMap => content.Kind is "heatmap" or "correlation" or "cramersV" or "theilsU";
    private byte Opacity => Alpha(content.Opacity);
    private static byte Alpha(double x) => (byte)Math.Round(255 * Math.Clamp(x, 0, 1));
    private SKColor Series(int s) => SKColor.Parse(content.Series.Length == 0 && s == 0 ? content.Color : content.Colors[s % content.Colors.Length]);

    public void Draw(SKCanvas canvas, SKRect all)
    {
        Areas.Clear();
        float left = all.Left, top = all.Top, right = all.Right, bottom = all.Bottom;
        if (content.Title.Length > 0)
        {
            using var text = new PlotText(look.Title, true);
            text.Draw(canvas, text.Fitted(content.Title, all.Width), all.MidX, top, look.Ink, 0.5f);
            top += text.Height + 8;
        }
        if (content.ShowsLegend && content.Series.Length > 0) bottom -= Legend(canvas, all) + 8;
        using var label = new PlotText(look.Label);
        if (xLabel.Length > 0)
        {
            label.Draw(canvas, label.Fitted(xLabel, all.Width), all.MidX, bottom - label.Height, look.Quiet, 0.5f);
            bottom -= label.Height + 6;
        }
        if (yLabel.Length > 0)
        {
            label.DrawUpwards(canvas, label.Fitted(yLabel, bottom - top), left + label.Height / 2, (top + bottom) / 2, look.Quiet);
            left += label.Height + 6;
        }
        var panels = content.Panels;
        if (panels.Length == 0) return;
        int across = panels.Length == 1 ? 1 : panels.Length <= 4 ? 2 : 3, down = (panels.Length + across - 1) / across;
        float width = (right - left - 14 * (across - 1)) / across, height = (bottom - top - 10 * (down - 1)) / down;
        using var name = new PlotText(look.PanelTitle, true);
        for (var i = 0; i < panels.Length; i++)
        {
            var x = left + i % across * (width + 14);
            var y = top + i / across * (height + 10);
            var place = new SKRect(x, y, x + width, y + height);
            if (panels[i].Title.Length > 0)
            {
                name.Draw(canvas, name.Fitted(panels[i].Title, width), place.MidX, y, look.Ink, 0.5f);
                place.Top += name.Height + 4;
            }
            if (place.Width < 20 || place.Height < 20) continue;
            if (IsPie) Pie(canvas, panels[i], place); else Panel(canvas, panels[i], place);
        }
    }

    /// <summary>Centred rows at the bottom. Returns their height.</summary>
    private float Legend(SKCanvas canvas, SKRect all)
    {
        using var text = new PlotText(look.Legend);
        var rows = new List<(List<(int Series, string Name, float Width)> Items, float Width)>();
        for (var i = 0; i < content.Series.Length; i++)
        {
            var name = text.Fitted(content.Series[i], all.Width - 14);
            var width = text.Width(name) + 14;
            if (rows.Count > 0 && rows[^1].Width + 14 + width <= all.Width) { rows[^1].Items.Add((i, name, width)); rows[^1] = (rows[^1].Items, rows[^1].Width + 14 + width); }
            else rows.Add(([(i, name, width)], width));
        }
        var total = rows.Count * text.Height + 4 * (rows.Count - 1);
        var y = all.Bottom - total;
        foreach (var (items, rowWidth) in rows)
        {
            var x = all.MidX - rowWidth / 2;
            foreach (var (s, name, width) in items)
            {
                using var fill = Fill(Series(s));
                canvas.DrawCircle(x + 4.5f, y + text.Height / 2, 4.5f, fill);
                text.Draw(canvas, name, x + 14, y, look.Ink);
                x += width + 14;
            }
            y += text.Height + 4;
        }
        return total;
    }

    private void Pie(SKCanvas canvas, PlotPanel panel, SKRect place)
    {
        Areas.Add((panel.Id, place));
        var radius = Math.Min(place.Width, place.Height) / 2;
        var circle = new SKRect(place.MidX - radius, place.MidY - radius, place.MidX + radius, place.MidY + radius);
        using var text = new PlotText(look.Legend, true);
        var turn = -90.0;
        // Clear gaps between the sectors, which also show on any background.
        var gap = panel.Sectors.Count(s => s.Share > 0) > 1 ? 1f : 0f;
        for (var i = 0; i < panel.Sectors.Length; i++)
        {
            var share = panel.Sectors[i].Share;
            if (share <= 0) continue;
            var sweep = 360 * share;
            using var shape = new SKPath();
            if (share > 0.9999) shape.AddOval(circle);
            else
            {
                double middle = (turn + sweep / 2) * Math.PI / 180, half = sweep * Math.PI / 360;
                // Moves the sector outwards until both edges stand back by half the gap.
                var back = (float)Math.Min(radius / 2, gap / 2 / Math.Max(0.02, Math.Sin(Math.Min(half, Math.PI / 2))));
                var tip = new SKPoint(circle.MidX + back * (float)Math.Cos(middle), circle.MidY + back * (float)Math.Sin(middle));
                var edge = gap / 2 / radius * 180 / Math.PI;
                shape.MoveTo(tip);
                shape.ArcTo(circle, (float)(turn + edge), (float)Math.Max(0.01, sweep - 2 * edge), false);
                shape.Close();
            }
            using var fill = Fill(SKColor.Parse(content.Colors[i % content.Colors.Length]).WithAlpha(Opacity));
            canvas.DrawPath(shape, fill);
            if (content.ShowsValues && share >= 0.04)
            {
                var middle = (turn + sweep / 2) * Math.PI / 180;
                var far = share > 0.9999 ? 0 : radius * 0.6f;
                text.Draw(canvas, share.ToString("0.#%", CultureInfo.CurrentCulture), circle.MidX + far * (float)Math.Cos(middle), circle.MidY + far * (float)Math.Sin(middle) - text.Height / 2, look.Ink, 0.5f);
            }
            turn += sweep;
        }
    }

    private static SKPaint Fill(SKColor color, bool isSmooth = true) => new() { Color = color, IsAntialias = isSmooth, Style = SKPaintStyle.Fill };
    private static SKPaint Stroke(SKColor color, double width, bool isDashed = false) => new()
    {
        Color = color, IsAntialias = true, Style = SKPaintStyle.Stroke, StrokeWidth = (float)width, StrokeJoin = SKStrokeJoin.Round, StrokeCap = SKStrokeCap.Butt, PathEffect = isDashed ? SKPathEffect.CreateDash([5, 4], 0) : null,
    };

    // MARK: Axes

    private static double Share(double v, double[] range, bool isLog) => isLog ? Math.Log(Math.Max(v, double.Epsilon) / range[0]) / Math.Log(range[1] / range[0]) : (v - range[0]) / (range[1] - range[0]);

    /// <summary>Even steps of 1, 2, 2.5 or 5, or round numbers on a logarithmic axis.</summary>
    public static List<PlotTick> Ticks(double low, double high, bool isLog, int most)
    {
        most = Math.Max(2, most);
        var ticks = new List<PlotTick>();
        if (isLog)
        {
            int first = (int)Math.Floor(Math.Log10(low)), last = (int)Math.Ceiling(Math.Log10(high)), every = Math.Max(1, (int)Math.Ceiling((last - first) / (double)most));
            // Over many powers of ten, only these, as evenly as they fit.
            for (; every > 1; every--)
            {
                ticks = [];
                for (var e = (int)Math.Ceiling(Math.Log10(low) - 1e-6); e <= last; e += every) { var v = Math.Pow(10, e); if (v <= high * 1.000001) ticks.Add(new(v, Number(v, v))); }
                if (ticks.Count >= 2) return ticks;
            }
            foreach (var parts in new[] { new[] { 1.0 }, [1, 3], [1, 2, 5], [1, 2, 3, 4, 5, 6, 7, 8, 9] })
            {
                ticks = [];
                for (var e = first; e <= last; e += every) foreach (var part in parts) { var v = part * Math.Pow(10, e); if (v >= low * 0.999999 && v <= high * 1.000001) ticks.Add(new(v, Number(v, v))); }
                if (ticks.Count >= 3) break;
            }
            if (ticks.Count >= 2) return ticks;
            ticks = [];
        }
        var rough = (high - low) / most;
        if (!(rough > 0) || !double.IsFinite(rough)) return [new(low, Number(low, 1))];
        var power = Math.Pow(10, Math.Floor(Math.Log10(rough)));
        var step = new[] { 1, 2, 2.5, 5, 10 }.Select(m => m * power).First(s => s >= rough * 0.999999);
        for (var k = Math.Ceiling(low / step - 1e-9); k * step <= high + 1e-9 * step; k++) ticks.Add(new(k * step, Number(k * step, step)));
        return ticks;
    }

    private static string Number(double v, double step)
    {
        if (Math.Abs(v) < step * 1e-6) return "0";
        if (Math.Abs(v) >= 1e9 || step < 1e-4) return v.ToString("0.###E0", CultureInfo.CurrentCulture);
        var decimals = Math.Clamp((int)Math.Ceiling(-Math.Log10(step) - 1e-9) + (step * Math.Pow(10, Math.Ceiling(-Math.Log10(step) - 1e-9)) % 1 > 1e-6 ? 1 : 0), 0, 6);
        return v.ToString("#,0." + new string('#', decimals), CultureInfo.CurrentCulture);
    }

    private void Panel(SKCanvas canvas, PlotPanel panel, SKRect place)
    {
        using var text = new PlotText(look.Tick);
        var rangeY = panel.Range ?? content.Y;
        List<PlotTick> Inside(PlotTick[] ticks, double[] r) => [.. ticks.Where(t => t.Value >= r[0] && t.Value <= r[1])];
        var ys = content.YTicks is { } namedY ? Inside(namedY, rangeY) : Ticks(rangeY[0], rangeY[1], content.YIsLog, Math.Clamp((int)(place.Height / (4 * text.Height)), 2, 8));
        // Long names may take up to a third of the panel.
        var yNames = ys.Select(t => text.Fitted(t.Name, place.Width / 3)).ToList();
        var area = place;
        area.Left += yNames.Select(text.Width).DefaultIfEmpty(0).Max() + 8;
        area.Right -= 2;
        area.Top += content.YTicks is null ? text.Height / 2 : 0;

        var xs = content.XTicks is { } namedX ? Inside(namedX, content.X) : Ticks(content.X[0], content.X[1], content.XIsLog, Math.Clamp((int)(area.Width / (6 * look.Tick)), 2, 10));
        float X(double v) => area.Left + (float)Share(v, content.X, content.XIsLog) * area.Width;
        var isCrowded = false;
        if (content.XTicks is not null)
            for (var i = 1; i < xs.Count; i++) isCrowded |= (text.Width(xs[i - 1].Name) + text.Width(xs[i].Name)) / 2 + 6 > X(xs[i].Value) - X(xs[i - 1].Value);
        var xNames = xs.Select(t => isCrowded ? text.Fitted(t.Name, place.Height / 3) : t.Name).ToList();
        area.Bottom -= (isCrowded ? xNames.Select(text.Width).DefaultIfEmpty(0).Max() : text.Height) + 8;
        if (area.Width < 10 || area.Height < 10) return;
        float Y(double v) => area.Bottom - (float)Share(v, rangeY, content.YIsLog) * area.Height;
        Areas.Add((panel.Id, area));

        using var line = Stroke(look.Grid, 0.75);
        var lastEnd = float.NegativeInfinity;
        for (var i = 0; i < xs.Count; i++)
        {
            var x = X(xs[i].Value);
            if (content.ShowsGrid && (content.XTicks is null || content.Kind == "timeSeries")) canvas.DrawLine(x, area.Top, x, area.Bottom, line);
            if (isCrowded)
            {
                // Names closer together than a line of text would cover each other.
                if (x - lastEnd < text.Height * 0.9f) continue;
                lastEnd = x;
                text.DrawUpwards(canvas, xNames[i], x, area.Bottom + 5, look.Quiet, 1);
                continue;
            }
            if (content.XTicks is null) canvas.DrawLine(x, area.Bottom, x, area.Bottom + 3, line);
            var width = text.Width(xNames[i]);
            var start = Math.Clamp(x - width / 2, place.Left, Math.Max(place.Left, place.Right - width));
            if (start < lastEnd + 4) continue;
            text.Draw(canvas, xNames[i], start, area.Bottom + 5, look.Quiet);
            lastEnd = start + width;
        }
        var lastY = float.PositiveInfinity;
        for (var i = 0; i < ys.Count; i++)
        {
            var y = Y(ys[i].Value);
            if (content.ShowsGrid && content.YTicks is null) canvas.DrawLine(area.Left, y, area.Right, y, line);
            if (Math.Abs(lastY - y) < text.Height * 0.9f) continue;
            text.Draw(canvas, yNames[i], area.Left - 6, y - text.Height / 2, look.Quiet, 1);
            lastY = y;
        }

        canvas.Save();
        canvas.ClipRect(area, antialias: true);
        Shapes(canvas, panel, X, Y);
        canvas.Restore();
    }

    // MARK: Shapes

    private void Shapes(SKCanvas canvas, PlotPanel panel, Func<double, float> x, Func<double, float> y)
    {
        foreach (var band in panel.Bands)
        {
            if (band.At.Length == 0) continue;
            using var shape = new SKPath();
            for (var i = 0; i < band.At.Length; i++) { var p = band.IsUpright ? new SKPoint(x(band.High[i]), y(band.At[i])) : new SKPoint(x(band.At[i]), y(band.High[i])); if (i == 0) shape.MoveTo(p); else shape.LineTo(p); }
            for (var i = band.At.Length - 1; i >= 0; i--) shape.LineTo(band.IsUpright ? new SKPoint(x(band.Low[i]), y(band.At[i])) : new SKPoint(x(band.At[i]), y(band.Low[i])));
            shape.Close();
            using var fill = Fill(Series(band.Series).WithAlpha(band.IsFaint ? Alpha(0.2) : Opacity));
            canvas.DrawPath(shape, fill);
        }
        foreach (var r in panel.Rects)
        {
            var box = new SKRect(x(r.X[0]), y(r.Y[1]), x(r.X[1]), y(r.Y[0]));
            // One color for counts; two for correlations, from -1 to 1.
            var color = r.Level is { } level ? SKColor.Parse(level < 0 ? content.Colors[1] : content.Color).WithAlpha(Alpha(0.06 + 0.94 * Math.Abs(level) * content.Opacity)) : Series(r.Series).WithAlpha(Opacity);
            // Without smoothing, cells that touch leave no thin lines between them.
            using var fill = Fill(color, !IsMap);
            canvas.DrawRect(box, fill);
        }
        foreach (var path in panel.Paths)
        {
            if (path.X.Length == 0) continue;
            using var shape = new SKPath();
            for (var i = 0; i < path.X.Length; i++) { if (i == 0) shape.MoveTo(x(path.X[i]), y(path.Y[i])); else shape.LineTo(x(path.X[i]), y(path.Y[i])); }
            var color = path.IsInk ? look.Ink : Series(path.Series).WithAlpha(path.IsFaint ? Alpha(0.45) : (byte)255);
            using var stroke = Stroke(color, path.IsThin ? Math.Max(1, content.LineWidth / 2) : content.LineWidth, path.IsDashed);
            canvas.DrawPath(shape, stroke);
        }
        for (var i = 0; i < panel.X.Length; i++)
        {
            // The size is an area, as in Swift Charts.
            var size = panel.Sizes.Length > 0 ? 8 + 12 * content.PointSize * panel.Sizes[i] : content.PointSize;
            using var fill = Fill(Series(panel.Series[i]).WithAlpha(Opacity));
            canvas.DrawCircle(x(panel.X[i]), y(panel.Y[i]), (float)Math.Sqrt(size / Math.PI), fill);
        }
        using var text = new PlotText(look.Bar);
        foreach (var r in panel.Rects) if (r.Text.Length > 0) BarText(canvas, text, r.Text, new SKRect(x(r.X[0]), y(r.Y[1]), x(r.X[1]), y(r.Y[0])));
    }

    private void BarText(SKCanvas canvas, PlotText text, string words, SKRect box)
    {
        var lines = words.Split('\n');
        float height = lines.Length * text.Height, width = lines.Max(text.Width), x = box.MidX, top = box.MidY - height / 2;
        if (content.HasBars)
        {
            (x, top) = (content.BarLabelPlace, content.IsFlipped) switch
            {
                ("above", false) => (x, box.Top - height - 3),
                ("above", true) => (box.Right + 3 + width / 2, top),
                ("top", false) => (x, box.Top + 3),
                ("top", true) => (box.Right - 3 - width / 2, top),
                ("base", false) => (x, box.Bottom - height - 3),
                ("base", true) => (box.Left + 3 + width / 2, top),
                _ => (x, top),
            };
        }
        foreach (var line in lines) { text.Draw(canvas, line, x, top, look.Ink, 0.5f); top += text.Height; }
    }
}
