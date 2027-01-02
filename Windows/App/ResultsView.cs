using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>The Results screen: one model with its sections, or a comparison of several.</summary>
public sealed class ResultsView : UserControl
{
    /// <summary>A choice that may have started a calculation.</summary>
    public event Action? Changed;

    private readonly StackPanel top = new(), empty = new() { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, Visibility = Visibility.Collapsed };
    private readonly CardsView notes = new(), cards = new();
    private readonly ScrollViewer page;
    private readonly SemaphoreSlim turn = new(1);
    private int waiting;
    private string shownTop = "", key = "";
    public ResultsState? State { get; private set; }
    public bool IsReady => waiting == 0;

    public ResultsView()
    {
        page = Ui.Page(new StackPanel { Children = { top, notes, cards } });
        var title = Ui.Text("No results yet", 20, true);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        var go = new Button { Content = "Go to Model", HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 10, 0, 0) };
        go.Click += (_, _) => ((MainWindow)Window.GetWindow(this)).Show("model");
        empty.Children.Add(title);
        empty.Children.Add(Ui.Text("Choose a model and its variables, then fit it.", isQuiet: true));
        empty.Children.Add(go);
        Content = new Grid { Children = { page, empty } };
        cards.Chosen += Set;
        notes.Chosen += Set;
    }

    public void Refresh(bool isExample)
    {
        cards.IsExample = isExample;
        _ = Ask(new { action = "results" });
    }

    private async void Set(string field, string value)
    {
        await Ask(new { action = "resultSet", field, value });
        Changed?.Invoke();
    }

    /// <summary>Each choice counts, and only the last answer is drawn.</summary>
    private async Task Ask(object request)
    {
        waiting++;
        await turn.WaitAsync();
        try
        {
            var new_ = await Engine.AskAsync<ResultsState>(request);
            if (waiting == 1) Present(new_);
        }
        finally { turn.Release(); waiting--; }
    }

    private void Present(ResultsState? r)
    {
        State = r;
        (page.Visibility, empty.Visibility) = r is null ? (Visibility.Collapsed, Visibility.Visible) : (Visibility.Visible, Visibility.Collapsed);
        if (r is null) return;
        if (r.Key != shownTop) { shownTop = r.Key; ShowTop(r); }
        notes.Show(r.Notes, r.Key);
        cards.Show(r.Cards, r.Key);
        if (r.Key != key) { key = r.Key; page.ScrollToTop(); }
    }

    private void ShowTop(ResultsState r)
    {
        top.Children.Clear();
        var header = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
        if (!r.IsComparison) { var save = Ui.SaveMenu("model"); save.VerticalAlignment = VerticalAlignment.Top; DockPanel.SetDock(save, Dock.Right); header.Children.Add(save); }
        var title = Ui.Text(r.Title, 20, true);
        title.Margin = new Thickness(0);
        AutomationProperties.SetHeadingLevel(title, AutomationHeadingLevel.Level1);
        header.Children.Add(title);
        if (r.CanGoBack)
        {
            var back = new Button { Content = "Back to Comparison", Margin = new Thickness(0, 0, 0, 10) };
            back.Click += (_, _) => Set("back", "");
            top.Children.Add(back);
        }
        top.Children.Add(header);
        foreach (var p in r.Top) top.Children.Add(cards.Make(p));
        if (r.Sections.Length == 0) { top.Children.Add(new Border { Height = 12 }); return; }
        var tabs = new WrapPanel { Margin = new Thickness(0, 8, 0, 14) };
        foreach (var s in r.Sections)
        {
            var tab = new RadioButton { GroupName = "Sections", Template = TestsView.Choice, IsChecked = s.Id == r.Section, Margin = new Thickness(0, 0, 6, 6), Padding = new Thickness(14, 7, 14, 7), MinWidth = 0,
                Background = Ui.Tint("blue", s.Id == r.Section ? 0.22 : 0.05), BorderBrush = Ui.Tint("blue", s.Id == r.Section ? 0.9 : 0.25), Content = new TextBlock { Text = s.Title, FontWeight = s.Id == r.Section ? FontWeights.SemiBold : FontWeights.Normal } };
            AutomationProperties.SetName(tab, s.Title);
            AutomationProperties.SetAutomationId(tab, "section." + s.Id);
            tab.Checked += (_, _) => Set("section", s.Id);
            tabs.Children.Add(tab);
        }
        top.Children.Add(tabs);
    }

#if DEBUG
    public void Tell() => Changed?.Invoke();
    public Task Choose(string field, string value) => Ask(new { action = "resultSet", field, value });

    /// <summary>The whole page, also what is below the window.</summary>
    public Task Picture(string folder, string name) => Picture(page, folder, name);

    public static async Task Picture(ScrollViewer page, string folder, string name)
    {
        await page.Dispatcher.InvokeAsync(() => { }, System.Windows.Threading.DispatcherPriority.ApplicationIdle);
        var content = (FrameworkElement)page.Content;
        var picture = new System.Windows.Media.DrawingVisual();
        int width = (int)content.ActualWidth, height = Math.Min(6000, (int)content.ActualHeight);
        using (var c = picture.RenderOpen())
        {
            var area = new Rect(0, 0, width, height);
            c.DrawRectangle(page.TryFindResource("SolidBackgroundFillColorBaseBrush") as System.Windows.Media.Brush, null, area);
            c.DrawRectangle(new System.Windows.Media.VisualBrush(content) { Stretch = System.Windows.Media.Stretch.None, AlignmentX = System.Windows.Media.AlignmentX.Left, AlignmentY = System.Windows.Media.AlignmentY.Top }, null, area);
        }
        var bitmap = new System.Windows.Media.Imaging.RenderTargetBitmap(width, height, 96, 96, System.Windows.Media.PixelFormats.Pbgra32);
        bitmap.Render(picture);
        var png = new System.Windows.Media.Imaging.PngBitmapEncoder();
        png.Frames.Add(System.Windows.Media.Imaging.BitmapFrame.Create(bitmap));
        using var file = System.IO.File.Create(System.IO.Path.Combine(folder, name + ".png"));
        png.Save(file);
    }
#endif
}
