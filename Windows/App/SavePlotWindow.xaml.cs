using System.Globalization;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Microsoft.Win32;

namespace OpenAnalysisStudio;

/// <summary>Asks for the size, resolution and axis labels before a plot is saved, and shows the result.</summary>
public partial class SavePlotWindow : Window
{
    private readonly PlotContent plot;
    private readonly string fileName;
    private readonly bool isExample;
    private readonly DispatcherTimer pause = new() { Interval = TimeSpan.FromMilliseconds(200) };
    private double width, height;
    private bool isFilling = true;

    public SavePlotWindow(PlotContent plot, string fileName, bool isExample)
    {
        (this.plot, this.fileName, this.isExample) = (plot, fileName, isExample);
        InitializeComponent();
        var s = Settings.Current;
        Format.SelectedIndex = s.PlotIsPdf ? 1 : 0;
        Unit.SelectedIndex = s.PlotUsesInches ? 1 : 0;
        Fill(s.PlotWidth, s.PlotHeight, s.PlotResolution, s.PlotTextScale, s.PlotLabelSize, s.PlotTickSize);
        foreach (var (name, box, isShown) in new[] { (XName, XLabel, plot.XLabel.Length > 0), (YName, YLabel, plot.YLabel.Length > 0), (LabelName, LabelSize, HasAxes), (TickName, TickSize, HasAxes) })
            name.Visibility = box.Visibility = isShown ? Visibility.Visible : Visibility.Collapsed;
        if (!HasAxes) ScaleName.Text = "Text and lines";
        foreach (var box in new[] { PlotWidth, PlotHeight, LabelSize, TickSize, XLabel, YLabel }) box.TextChanged += (_, _) => Changed();
        foreach (var box in new[] { Format, TextScale }) box.SelectionChanged += (_, _) => Changed();
        Resolution.AddHandler(System.Windows.Controls.Primitives.TextBoxBase.TextChangedEvent, new TextChangedEventHandler((_, _) => Changed()));
        Unit.SelectionChanged += (_, _) => { isFilling = true; ShowSize(); isFilling = false; Changed(); };
        pause.Tick += (_, _) => { pause.Stop(); ShowPreview(); };
        Closed += (_, _) => { pause.Stop(); Remember(); };
        isFilling = false;
        Changed();
    }

    private bool HasAxes => plot.XLabel.Length > 0 || plot.YLabel.Length > 0;
    private bool IsPdf => Format.SelectedIndex == 1;
    private double UnitPoints => Unit.SelectedIndex == 1 ? 72 : 72 / 2.54;

    private void Fill(double width, double height, double resolution, double scale, double label, double tick)
    {
        (this.width, this.height) = (width, height);
        ShowSize();
        Resolution.Text = resolution.ToString("0", CultureInfo.CurrentCulture);
        TextScale.SelectedItem = TextScale.Items.Cast<ComboBoxItem>().FirstOrDefault(i => double.Parse((string)i.Tag, CultureInfo.InvariantCulture) == scale) ?? TextScale.Items[1];
        LabelSize.Text = label.ToString("0.#", CultureInfo.CurrentCulture);
        TickSize.Text = tick.ToString("0.#", CultureInfo.CurrentCulture);
        (XLabel.Text, YLabel.Text) = (plot.XLabel, plot.YLabel);
    }

    private void ShowSize()
    {
        PlotWidth.Text = (width / UnitPoints).ToString("0.##", CultureInfo.CurrentCulture);
        PlotHeight.Text = (height / UnitPoints).ToString("0.##", CultureInfo.CurrentCulture);
    }

    private static double Number(string text) => double.TryParse(text, NumberStyles.Float | NumberStyles.AllowThousands, CultureInfo.CurrentCulture, out var v) && double.IsFinite(v) ? v : 0;

    private PlotOptions Options => new()
    {
        Width = width, Height = height, DotsPerInch = Number(Resolution.Text), TextScale = double.Parse((string)((ComboBoxItem)TextScale.SelectedItem).Tag, CultureInfo.InvariantCulture),
        LabelSize = Math.Clamp(Number(LabelSize.Text), 4, 48), TickSize = Math.Clamp(Number(TickSize.Text), 4, 48), XLabel = XLabel.Text, YLabel = YLabel.Text,
        Note = isExample ? "Example data, not for research. These numbers are made up." : null,
    };

    private void Changed()
    {
        if (isFilling) return;
        // Only what was typed is read back, so that changing the unit does not round the size.
        if (PlotWidth.Text != (width / UnitPoints).ToString("0.##", CultureInfo.CurrentCulture)) width = Number(PlotWidth.Text) * UnitPoints;
        if (PlotHeight.Text != (height / UnitPoints).ToString("0.##", CultureInfo.CurrentCulture)) height = Number(PlotHeight.Text) * UnitPoints;
        var o = Options;
        Resolution.Visibility = ResolutionName.Visibility = IsPdf ? Visibility.Collapsed : Visibility.Visible;
        SaveButton.IsEnabled = o.HasAllowedSize && (IsPdf || o.HasAllowedPixels);
        CopyButton.IsEnabled = o.HasAllowedSize && o.HasAllowedPixels;
        Pixels.Text = IsPdf ? "A PDF is sharp at any size, so it needs no DPI." : o.HasAllowedSize && o.DotsPerInch <= 100_000 ? $"{o.PixelWidth} × {o.PixelHeight} pixels" : "";
        string End(double points) => (points / UnitPoints).ToString("0.#", CultureInfo.CurrentCulture);
        Problem.Text = !o.HasAllowedSize ? $"Choose a width and a height between {End(PlotOptions.SmallestSide)} and {End(PlotOptions.LargestSide)} {(Unit.SelectedIndex == 1 ? "inches" : "cm")}."
            : !IsPdf && !o.HasAllowedPixels ? "Choose a DPI between 72 and 1200, or a smaller size: this image would be too large." : "";
        pause.Stop();
        pause.Start();
    }

    private void ShowPreview()
    {
        var o = Options;
        if (!o.HasAllowedSize) return;
        var picture = new BitmapImage();
        picture.BeginInit();
        picture.CacheOption = BitmapCacheOption.OnLoad;
        picture.StreamSource = new MemoryStream(PlotImage.Png(plot, o with { DotsPerInch = Math.Min(144, 72 * 800 / Math.Max(o.Width, o.Height)) }));
        picture.EndInit();
        Preview.Source = picture;
    }

    private void Remember()
    {
        var (o, s) = (Options, Settings.Current);
        if (o.HasAllowedSize) (s.PlotWidth, s.PlotHeight) = (o.Width, o.Height);
        if (o.HasAllowedPixels) s.PlotResolution = o.DotsPerInch;
        (s.PlotTextScale, s.PlotLabelSize, s.PlotTickSize, s.PlotUsesInches, s.PlotIsPdf) = (o.TextScale, o.LabelSize, o.TickSize, Unit.SelectedIndex == 1, IsPdf);
        s.Save();
    }

    private void OnReset(object sender, RoutedEventArgs e)
    {
        var o = new PlotOptions();
        isFilling = true;
        Fill(o.Width, o.Height, 300, 1, 10, 10);
        isFilling = false;
        Changed();
    }

    private void OnSave(object sender, RoutedEventArgs e)
    {
        var name = string.Concat(fileName.Select(c => Path.GetInvalidFileNameChars().Contains(c) ? '-' : c));
        var dialog = new SaveFileDialog { FileName = name, DefaultExt = IsPdf ? ".pdf" : ".png", Filter = IsPdf ? "PDF|*.pdf" : "PNG image|*.png" };
        if (dialog.ShowDialog(this) != true) return;
        try
        {
            File.WriteAllBytes(dialog.FileName, IsPdf ? PlotImage.Pdf(plot, Options) : PlotImage.Png(plot, Options));
            Close();
        }
        catch (Exception problem) when (problem is IOException or UnauthorizedAccessException or InvalidOperationException)
        {
            MessageBox.Show(this, problem.Message, "The plot could not be saved", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void OnCopy(object sender, RoutedEventArgs e)
    {
        try
        {
            var png = PlotImage.Png(plot, Options);
            var data = new DataObject();
            // PNG keeps the resolution; the bitmap is for programs that do not read it.
            data.SetData("PNG", new MemoryStream(png));
            data.SetImage(BitmapFrame.Create(new MemoryStream(png), BitmapCreateOptions.None, BitmapCacheOption.OnLoad));
            Clipboard.SetDataObject(data, true);
            Close();
        }
        catch (Exception problem) when (problem is System.Runtime.InteropServices.ExternalException or InvalidOperationException)
        {
            MessageBox.Show(this, problem.Message, "The plot could not be copied", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }
}
