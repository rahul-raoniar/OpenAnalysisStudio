using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Threading;

namespace OpenAnalysisStudio;

/// <summary>The Hypothesis Tests screen: every test, the choices of the one that is used, and its result.</summary>
public sealed class TestsView : UserControl
{
    private readonly StackPanel chooser = new(), setup = new(), results = new();
    private readonly FormView form = new() { IsWide = true };
    private readonly DispatcherTimer pause = new() { Interval = TimeSpan.FromMilliseconds(150) };
    private TestList? list;
    private TestState? state;
    private string family = "", shownTest = "";
    private bool isRunning, isOld;

    public TestsView()
    {
        Content = Ui.Page(new StackPanel { Children = { chooser, setup, results } });
        form.Chosen += (field, value) => Show(Engine.Ask<TestState>(new { action = "testSet", field, value }));
        pause.Tick += (_, _) => { pause.Stop(); _ = Run(); };
    }

    /// <summary>When the screen opens: other data, or other types, may change what can be chosen.</summary>
    public void Refresh()
    {
        list ??= Engine.Ask<TestList>(new { action = "tests" });
        results.Children.Clear();
        (shownTest, family) = ("", "");
        Show(Engine.Ask<TestState>(new { action = "test" }));
    }

    private void Use(string test) => Show(Engine.Ask<TestState>(new { action = "testUse", name = test }));

    private void Show(TestState? new_)
    {
        if (new_ is null) return;
        var isOther = new_.Test != shownTest || new_.IsChoosing != state?.IsChoosing;
        state = new_;
        if (isOther)
        {
            (shownTest, family) = (state.Test, state.Family);
            ShowChooser();
            ShowSetup();
        }
        form.Show(state.Form);
        pause.Stop();
        pause.Start();
    }

    private void ShowChooser()
    {
        chooser.Children.Clear();
        if (!state!.IsChoosing)
        {
            var change = new Button { Content = "Change" };
            change.Click += (_, _) => Show(Engine.Ask<TestState>(new { action = "testChoose" }));
            var line = Ui.Labelled(state.Title, state.FamilyTitle);
            line.VerticalAlignment = VerticalAlignment.Center;
            chooser.Children.Add(Ui.Card("Test", change, line));
            return;
        }
        var tabs = new UniformGrid { Columns = 3, Margin = new Thickness(-3, 0, -3, 6) };
        var topics = new StackPanel();
        foreach (var f in list!.Families)
        {
            var tab = new RadioButton { GroupName = "Families", Template = Choice, Margin = new Thickness(3), Padding = new Thickness(13, 9, 13, 9), MinWidth = 0, HorizontalAlignment = HorizontalAlignment.Stretch, IsChecked = f.Id == family };
            var name = new TextBlock { Text = f.Title, FontWeight = FontWeights.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis };
            tab.Content = name;
            AutomationProperties.SetName(tab, f.Title);
            void Color()
            {
                tab.Background = Ui.Tint(f.Color, tab.IsChecked == true ? 1 : 0.13);
                tab.BorderBrush = Ui.Tint(f.Color, 0.45);
                if (tab.IsChecked == true) name.Foreground = Brushes.White; else name.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorPrimaryBrush");
            }
            Color();
            tab.Checked += (_, _) => { family = f.Id; Color(); ShowTopics(topics, f); };
            tab.Unchecked += (_, _) => Color();
            tabs.Children.Add(tab);
        }
        ShowTopics(topics, list.Families.First(f => f.Id == family));
        chooser.Children.Add(Ui.Card("Choose a test", null, tabs, topics));
    }

    private void ShowTopics(StackPanel topics, TestFamily f)
    {
        topics.Children.Clear();
        foreach (var topic in f.Topics)
        {
            var tests = new UniformGrid { Columns = 2, Margin = new Thickness(-3, 0, -3, 0) };
            tests.SizeChanged += (_, e) => tests.Columns = Math.Max(1, (int)(e.NewSize.Width / 340));
            foreach (var t in topic.Tests)
            {
                var isChosen = t.Id == state!.Test;
                var row = new DockPanel();
                if (t.Badge is { } badge) { var b = Ui.Badge(badge, t.IsParametric); DockPanel.SetDock(b, Dock.Right); row.Children.Add(b); }
                row.Children.Add(new TextBlock { Text = (isChosen ? "●  " : "○  ") + t.Title, TextWrapping = TextWrapping.Wrap, FontWeight = isChosen ? FontWeights.SemiBold : FontWeights.Normal, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0) });
                var button = new Button { Template = Choice, Content = row, Margin = new Thickness(3), Padding = new Thickness(11, 8, 11, 8), MinHeight = 44, HorizontalAlignment = HorizontalAlignment.Stretch, HorizontalContentAlignment = HorizontalAlignment.Stretch,
                    Background = Ui.Tint(f.Color, isChosen ? 0.17 : 0.045), BorderBrush = Ui.Tint(f.Color, isChosen ? 0.9 : 0.2), ToolTip = t.Use };
                button.SetResourceReference(ForegroundProperty, "TextFillColorPrimaryBrush");
                AutomationProperties.SetName(button, t.Title);
                AutomationProperties.SetAutomationId(button, "test." + t.Id);
                button.Click += (_, _) => Use(t.Id);
                tests.Children.Add(button);
            }
            var title = Ui.Text(topic.Title, 15, true);
            title.Foreground = Ui.Tint(f.Color);
            topics.Children.Add(new Border { BorderThickness = new Thickness(1), BorderBrush = Ui.Tint(f.Color, 0.28), CornerRadius = new CornerRadius(8), Padding = new Thickness(12), Margin = new Thickness(0, 0, 0, 10), Child = new StackPanel { Children = { title, tests } } });
        }
    }

    /// <summary>A flat button in the colors of its family, which shows the focus of the keyboard.</summary>
    internal static readonly ControlTemplate Choice = (ControlTemplate)System.Windows.Markup.XamlReader.Parse("""
        <ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="ButtonBase">
            <Border x:Name="Face" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}"><ContentPresenter VerticalAlignment="Center" HorizontalAlignment="Stretch" /></Border>
            <ControlTemplate.Triggers>
                <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="Opacity" Value="0.85" /></Trigger>
                <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Face" Property="BorderThickness" Value="2" /></Trigger>
            </ControlTemplate.Triggers>
        </ControlTemplate>
        """);

    private void ShowSetup()
    {
        setup.Children.Clear();
        ((Panel?)form.Parent)?.Children.Remove(form);
        var about = new WrapPanel { Margin = new Thickness(0, 4, 0, 8) };
        if (state!.Badge is { } badge) about.Children.Add(Ui.Badge(badge, state.IsParametric));
        if (state.Others.Length > 0) about.Children.Add(new TextBlock { Text = state.OthersTitle, Opacity = 0.7, Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center });
        foreach (var other in state.Others) { var link = Ui.Link(other.Title, () => Use(other.Id)); link.Margin = new Thickness(8, 0, 0, 0); about.Children.Add(link); }
        setup.Children.Add(Ui.Card(state.Title, Ui.Guide(() => "test." + state.Test), Ui.Text(state.Use), Ui.Labelled("Null hypothesis:", state.Null), Ui.Labelled("It assumes:", state.Assumes, isQuiet: true), about, form));
    }

    /// <summary>One test at a time. A change in the meantime starts another one afterwards.</summary>
    private async Task Run()
    {
        if (isRunning) { isOld = true; return; }
        isRunning = true;
        try
        {
            do
            {
                isOld = false;
                TestResult? result = null;
                string? problem = null;
                try { result = await Engine.AskAsync<TestResult>(new { action = "testRun" }); }
                catch (EngineException e) { problem = e.Message; }
                if (!isOld) Present(result, problem);
            } while (isOld);
        }
        finally { isRunning = false; }
    }

    private void Present(TestResult? r, string? problem)
    {
        results.Children.Clear();
        if (r is null) { if (problem is not null) results.Children.Add(Ui.Card("Result", null, Ui.Text(problem, isQuiet: true))); return; }
        var copy = Ui.CopyButton("Copy Summary", "Copy the answer in words", () => { var data = new DataObject(); data.SetText($"{r.Title}. {r.Conclusion} {r.Citation}"); return data; });
        copy.Margin = new Thickness(0, 0, 8, 0);
        var side = new StackPanel { Orientation = Orientation.Horizontal, Children = { copy, Ui.SaveMenu("test") } };
        var words = new DockPanel();
        var sign = new TextBlock { Text = r.IsClear ? "\uE7BA" : "\uE946", FontSize = 18, Margin = new Thickness(0, 1, 10, 0), VerticalAlignment = VerticalAlignment.Top, Opacity = r.IsClear ? 1 : 0.7 };
        sign.SetResourceReference(TextBlock.FontFamilyProperty, "Icons");
        if (r.IsClear) sign.Foreground = Ui.Tint("orange");
        words.Children.Add(sign);
        words.Children.Add(Ui.Selectable(r.Conclusion));
        results.Children.Add(Ui.Card("In plain words", side, [words, Ui.Selectable(r.Citation, isQuiet: true), .. r.Notes.Select(Ui.Note)]));
        foreach (var t in r.Tables) results.Children.Add(Ui.Card(t.Title, Ui.CopyTable(t), Ui.Table(t)));
    }

#if DEBUG
    public bool IsReady => !isRunning && !pause.IsEnabled;
#endif
}
