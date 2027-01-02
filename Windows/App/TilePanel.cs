using System.Windows;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>Tiles of the same width in as many columns as fit. Each row is as high as its highest tile.</summary>
public sealed class TilePanel : Panel
{
    public double Least { get; init; } = 280;
    /// <summary>True if a tile that is alone in the last row takes all of it.</summary>
    public bool FillsLast { get; init; }

    private int Columns(double width) => double.IsInfinity(width) ? Math.Max(1, InternalChildren.Count) : Math.Max(1, (int)(width / Least));

    private IEnumerable<UIElement[]> Lines(int columns) => InternalChildren.Cast<UIElement>().Chunk(columns);

    private double WidthIn(UIElement[] line, int columns, double width) => FillsLast && line.Length == 1 ? width * columns : width;

    protected override Size MeasureOverride(Size available)
    {
        var columns = Columns(available.Width);
        var width = double.IsInfinity(available.Width) ? Least : available.Width / columns;
        foreach (var line in Lines(columns)) foreach (var child in line) child.Measure(new Size(WidthIn(line, columns, width), double.PositiveInfinity));
        return new Size(width * columns, Lines(columns).Sum(line => line.Max(c => c.DesiredSize.Height)));
    }

    protected override Size ArrangeOverride(Size size)
    {
        var columns = Columns(size.Width);
        double width = size.Width / columns, y = 0;
        foreach (var line in Lines(columns))
        {
            var height = line.Max(c => c.DesiredSize.Height);
            for (var i = 0; i < line.Length; i++) line[i].Arrange(new Rect(i * width, y, WidthIn(line, columns, width), height));
            y += height;
        }
        return size;
    }
}
