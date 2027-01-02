using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SkiaSharp;

namespace OpenAnalysisStudio;

/// <summary>A plot on screen. Shows values beside the pointer, keeps them on a click, and sums up a part that is dragged over.</summary>
public sealed class PlotView : Grid
{
    private readonly Image image = new() { Stretch = Stretch.Fill, SnapsToDevicePixels = true };
    private readonly Canvas over = new() { Background = Brushes.Transparent, ClipToBounds = true };
    private readonly Rectangle selection = new() { StrokeThickness = 1, Visibility = Visibility.Collapsed };
    private readonly Line guide = new() { StrokeThickness = 1, StrokeDashArray = [3, 3], Visibility = Visibility.Collapsed };
    private readonly Ellipse mark = new() { Width = 13, Height = 13, StrokeThickness = 1.5, Visibility = Visibility.Collapsed };
    private readonly StackPanel lines = new();
    private readonly Border tip;
    private PlotContent? content;
    private PlotDrawing? drawing;
    private (Point Point, int Panel, SKRect Area)? start;
    private bool isKept, isSelecting;

    public PlotView()
    {
        tip = new Border { Child = lines, Padding = new Thickness(9, 6, 9, 6), CornerRadius = new CornerRadius(8), BorderThickness = new Thickness(1), MaxWidth = 300, Visibility = Visibility.Collapsed };
        tip.SetResourceReference(Border.BackgroundProperty, "SolidBackgroundFillColorBaseBrush");
        tip.SetResourceReference(Border.BorderBrushProperty, "ControlStrongStrokeColorDefaultBrush");
        guide.SetResourceReference(Shape.StrokeProperty, "TextFillColorSecondaryBrush");
        mark.SetResourceReference(Shape.StrokeProperty, "TextFillColorPrimaryBrush");
        selection.Stroke = new SolidColorBrush(Color.FromRgb(0x0A, 0x84, 0xFF));
        selection.Fill = new SolidColorBrush(Color.FromArgb(36, 0x0A, 0x84, 0xFF));
        foreach (var part in new UIElement[] { selection, guide, mark, tip }) { part.IsHitTestVisible = false; over.Children.Add(part); }
        Children.Add(image);
        Children.Add(over);
        SizeChanged += (_, _) => Draw();
        over.MouseMove += OnMove;
        over.MouseLeave += (_, _) => { if (!isKept && !isSelecting) Hide(); };
        over.MouseLeftButtonDown += OnDown;
        over.MouseLeftButtonUp += OnUp;
    }

    public void Show(PlotContent? plot)
    {
        content = plot;
        Height = plot?.Height ?? double.NaN;
        (isKept, isSelecting) = (false, false);
        Hide();
        Draw();
    }

    public void Draw()
    {
        if (content is null || ActualWidth < 1 || ActualHeight < 1) { image.Source = null; return; }
        var dpi = VisualTreeHelper.GetDpi(this);
        int width = (int)Math.Ceiling(ActualWidth * dpi.DpiScaleX), height = (int)Math.Ceiling(ActualHeight * dpi.DpiScaleY);
        var bitmap = new WriteableBitmap(width, height, 96 * dpi.DpiScaleX, 96 * dpi.DpiScaleY, PixelFormats.Pbgra32, null);
        bitmap.Lock();
        using (var surface = SKSurface.Create(new SKImageInfo(width, height, SKColorType.Bgra8888, SKAlphaType.Premul), bitmap.BackBuffer, bitmap.BackBufferStride))
        {
            surface.Canvas.Clear(SKColors.Transparent);
            surface.Canvas.Scale((float)dpi.DpiScaleX, (float)dpi.DpiScaleY);
            var ink = (TryFindResource("TextFillColorPrimaryBrush") as SolidColorBrush)?.Color ?? System.Windows.Media.Colors.Black;
            SKColor Ink(double share) => new(ink.R, ink.G, ink.B, (byte)(ink.A * share));
            drawing = new PlotDrawing(content, new PlotLook(15, 13, 12, 12, 12, 11, Ink(1), Ink(0.72), Ink(0.14)), content.XLabel, content.YLabel);
            drawing.Draw(surface.Canvas, new SKRect(0, 0, (float)ActualWidth, (float)ActualHeight));
        }
        bitmap.AddDirtyRect(new Int32Rect(0, 0, width, height));
        bitmap.Unlock();
        image.Source = bitmap;
    }

#if DEBUG
    /// <summary>What the pointer shows at 21 by 21 places of each panel, and for the whole panel dragged over.</summary>
    public IEnumerable<string> Probe()
    {
        foreach (var (panel, a) in drawing!.Areas)
        {
            var found = new List<Found>();
            for (var i = 0; i <= 20; i++) for (var j = 0; j <= 20; j++)
                if (Engine.Ask<Found>(new { action = "plotFind", panel, x = a.Width * i / 20, y = a.Height * j / 20, width = a.Width, height = a.Height }) is { } f) found.Add(f);
            yield return $"{content!.Kind} panel {panel}: {found.Count} of 441 places, such as [{string.Join(" | ", found.Skip(found.Count / 2).FirstOrDefault()?.Lines ?? [])}]";
            if (content.CanSelect && Engine.Ask<Found>(new { action = "plotSelect", panel, x = 0, y = 0, right = a.Width, bottom = a.Height, width = a.Width, height = a.Height }) is { } all) yield return $"    all: [{string.Join(" | ", all.Lines)}]";
        }
    }
#endif

    // MARK: Pointer

    private (int Panel, SKRect Area)? PanelAt(Point p)
    {
        foreach (var a in drawing?.Areas ?? []) if (a.Area.Contains((float)p.X, (float)p.Y)) return a;
        return null;
    }

    private void OnMove(object sender, MouseEventArgs e)
    {
        if (content is not { ShowsHover: true }) return;
        var p = e.GetPosition(over);
        if (start is { } s && e.LeftButton == MouseButtonState.Pressed && content.CanSelect && Math.Max(Math.Abs(p.X - s.Point.X), Math.Abs(p.Y - s.Point.Y)) > 4) { Select(s.Point, p, s.Panel, s.Area); return; }
        if (!isKept && !isSelecting && start is null) Find(p);
    }

    private void OnDown(object sender, MouseButtonEventArgs e)
    {
        if (content is not { ShowsHover: true } || PanelAt(e.GetPosition(over)) is not { } place) return;
        start = (e.GetPosition(over), place.Panel, place.Area);
        over.CaptureMouse();
    }

    private void OnUp(object sender, MouseButtonEventArgs e)
    {
        over.ReleaseMouseCapture();
        if (start is not { } s) return;
        start = null;
        var p = e.GetPosition(over);
        if (Math.Max(Math.Abs(p.X - s.Point.X), Math.Abs(p.Y - s.Point.Y)) > 4) return;
        // A click keeps the values until the next one.
        var wasShown = isKept || isSelecting;
        (isKept, isSelecting) = (false, false);
        isKept = Find(p) && !wasShown;
    }

    private bool Find(Point p)
    {
        Hide();
        if (PanelAt(p) is not { } place) return false;
        var a = place.Area;
        var found = Engine.Ask<Found>(new { action = "plotFind", panel = place.Panel, x = p.X - a.Left, y = p.Y - a.Top, width = a.Width, height = a.Height });
        if (found is null) return false;
        var at = p;
        if (found.Guide is { } g)
        {
            guide.Visibility = Visibility.Visible;
            if (content!.FullAxis == "horizontal") (guide.X1, guide.X2, guide.Y1, guide.Y2) = (a.Left, a.Right, a.Top + g[1], a.Top + g[1]);
            else (guide.X1, guide.X2, guide.Y1, guide.Y2) = (a.Left + g[0], a.Left + g[0], a.Top, a.Bottom);
        }
        if (found.Mark is { } m)
        {
            at = new Point(a.Left + m[0], a.Top + m[1]);
            mark.Visibility = Visibility.Visible;
            Canvas.SetLeft(mark, at.X - 6.5);
            Canvas.SetTop(mark, at.Y - 6.5);
        }
        Tip(found.Lines, at);
        return true;
    }

    private void Select(Point from, Point to, int panel, SKRect a)
    {
        (isKept, isSelecting) = (false, true);
        Hide();
        double Within(double v, double low, double high) => Math.Clamp(v, low, high);
        double left = Within(Math.Min(from.X, to.X), a.Left, a.Right), right = Within(Math.Max(from.X, to.X), a.Left, a.Right), top = Within(Math.Min(from.Y, to.Y), a.Top, a.Bottom), bottom = Within(Math.Max(from.Y, to.Y), a.Top, a.Bottom);
        if (content!.FullAxis == "vertical") (top, bottom) = (a.Top, a.Bottom);
        if (content.FullAxis == "horizontal") (left, right) = (a.Left, a.Right);
        selection.Visibility = Visibility.Visible;
        Canvas.SetLeft(selection, left);
        Canvas.SetTop(selection, top);
        (selection.Width, selection.Height) = (right - left, bottom - top);
        var found = Engine.Ask<Found>(new { action = "plotSelect", panel, x = left - a.Left, y = top - a.Top, right = right - a.Left, bottom = bottom - a.Top, width = a.Width, height = a.Height });
        if (found is not null) Tip(found.Lines, new Point(right, top));
    }

    private void Hide() { foreach (UIElement part in over.Children) part.Visibility = Visibility.Collapsed; }

    /// <summary>Next to a point, and moved to stay inside.</summary>
    private void Tip(string[] text, Point p)
    {
        lines.Children.Clear();
        for (var i = 0; i < text.Length; i++) lines.Children.Add(new TextBlock { Text = text[i], FontSize = 12.5, FontWeight = i == 0 ? FontWeights.SemiBold : FontWeights.Normal, TextWrapping = TextWrapping.Wrap });
        tip.Visibility = Visibility.Visible;
        tip.Measure(new Size(300, double.PositiveInfinity));
        double w = tip.DesiredSize.Width, h = tip.DesiredSize.Height, x = p.X + 14, y = p.Y - h - 10;
        if (x + w > ActualWidth) x = p.X - w - 14;
        if (y < 0) y = p.Y + 16;
        Canvas.SetLeft(tip, Math.Max(0, Math.Min(x, ActualWidth - w)));
        Canvas.SetTop(tip, Math.Max(0, Math.Min(y, ActualHeight - h)));
    }
}
