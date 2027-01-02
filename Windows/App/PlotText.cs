using SkiaSharp;
using SkiaSharp.HarfBuzz;

namespace OpenAnalysisStudio;

/// <summary>Text in Segoe UI, with another font for letters that it does not have.</summary>
public sealed class PlotText(float size, bool isBold = false) : IDisposable
{
    private static readonly SKTypeface Regular = SKTypeface.FromFamilyName("Segoe UI"), Bold = SKTypeface.FromFamilyName("Segoe UI", SKFontStyle.Bold);
    private readonly SKFont font = new(isBold ? Bold : Regular, size) { Subpixel = true, Hinting = SKFontHinting.None };

    public float Height => font.Metrics.Descent - font.Metrics.Ascent;
    private float Ascent => -font.Metrics.Ascent;

    /// <summary>Pieces that one font can show.</summary>
    private List<(string Text, SKFont Font)> Pieces(string text)
    {
        if (font.ContainsGlyphs(text)) return [(text, font)];
        var pieces = new List<(string, SKFont)>();
        SKTypeface? last = null;
        foreach (var rune in text.EnumerateRunes())
        {
            var face = font.Typeface.ContainsGlyph(rune.Value) ? last is not null && last.ContainsGlyph(rune.Value) && System.Text.Rune.IsWhiteSpace(rune) ? last : font.Typeface
                : last is not null && last.ContainsGlyph(rune.Value) ? last : SKFontManager.Default.MatchCharacter("Segoe UI", isBold ? SKFontStyle.Bold : SKFontStyle.Normal, null, rune.Value) ?? font.Typeface;
            if (pieces.Count > 0 && face == last) pieces[^1] = (pieces[^1].Item1 + rune, pieces[^1].Item2);
            else pieces.Add((rune.ToString(), face == font.Typeface ? font : new SKFont(face, size) { Subpixel = true, Hinting = SKFontHinting.None }));
            last = face;
        }
        return pieces;
    }

    /// <summary>Letters that change shape next to each other, from Hebrew to the scripts of South and South-East Asia.</summary>
    private static bool IsJoined(string text) => text.Any(c => c is >= '\u0300' and <= '\u036F' or >= '\u0590' and <= '\u1FFF' or >= '\uFB1D' and <= '\uFEFC');

    private static float Measure(string text, SKFont f)
    {
        if (!IsJoined(text)) return f.MeasureText(text);
        using var shaper = new SKShaper(f.Typeface);
        return shaper.Shape(text, f).Width;
    }

    public float Width(string text) => Pieces(text).Sum(p => Measure(p.Text, p.Font));

    public string Fitted(string text, float width)
    {
        if (Width(text) <= width) return text;
        while (text.Length > 1 && Width(text + "…") > width) text = text[..^(char.IsLowSurrogate(text[^1]) ? 2 : 1)];
        return text + "…";
    }

    /// <summary>Draws with the top of the line at y. The anchor is 0 for the left end at x, 0.5 for the middle and 1 for the right end.</summary>
    public void Draw(SKCanvas canvas, string text, float x, float y, SKColor color, float anchor = 0)
    {
        using var paint = new SKPaint { Color = color, IsAntialias = true };
        var pieces = Pieces(text);
        x -= anchor * pieces.Sum(p => Measure(p.Text, p.Font));
        foreach (var (part, f) in pieces)
        {
            if (IsJoined(part)) { using var shaper = new SKShaper(f.Typeface); canvas.DrawShapedText(shaper, part, x, y + Ascent, SKTextAlign.Left, f, paint); }
            else canvas.DrawText(part, x, y + Ascent, SKTextAlign.Left, f, paint);
            x += Measure(part, f);
        }
    }

    /// <summary>Draws text that reads upwards, or downwards to the left of it, centred on a point.</summary>
    public void DrawUpwards(SKCanvas canvas, string text, float x, float y, SKColor color, float anchor = 0.5f)
    {
        canvas.Save();
        canvas.Translate(x, y);
        canvas.RotateDegrees(-90);
        Draw(canvas, text, 0, -Height / 2, color, anchor);
        canvas.Restore();
    }

    public void Dispose() => font.Dispose();
}
