using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Threading;
using Microsoft.Win32;

namespace OpenAnalysisStudio;

/// <summary>A class and not a record: the list finds its rows by what they equal, which must not change with the badge.</summary>
public sealed class Step(string id, string title, string glyph) : System.ComponentModel.INotifyPropertyChanged
{
    public string Id => id;
    public string Title => title;
    public string Glyph => glyph;
    private string badge = "";
    /// <summary>The number of fitted models, at the end of their row.</summary>
    public string Badge { get => badge; set { if (badge == value) return; badge = value; PropertyChanged?.Invoke(this, new(nameof(Badge))); } }
    public event System.ComponentModel.PropertyChangedEventHandler? PropertyChanged;
}

public partial class MainWindow : Window
{
    private DataFile? file;
    /// <summary>True while the screens are filled, so that they do not take it for a choice of the user.</summary>
    private bool isUpdating;
    private bool isLoading;

    public MainWindow()
    {
        InitializeComponent();
        // The same screens in the same order as in the Mac app.
        Steps.ItemsSource = new Step[]
        {
            new("data", "Data", "\uE80A"), new("types", "Data Types", "\uE9E9"), new("statistics", "Descriptive Statistics", "\uE8EF"), new("distributions", "Distribution Fitter", "\uE9D9"),
            new("tests", "Hypothesis Tests", "\uE9D5"), new("beforeAfter", "Before and After", "\uE8AB"), new("visualize", "Visualize", "\uE9D2"), new("model", "Model", "\uE950"),
            new("results", "Results", "\uE9F9"), new("fitted", "Fitted Models", "\uE81E"),
        };
        Steps.SelectedIndex = 0;
        foreach (var topic in Engine.Ask<HelpList>(new { action = "helpList" })!.Topics)
        {
            var item = new MenuItem { Header = topic.Title };
            item.Click += (_, _) => HelpWindow.Open(topic.Id);
            HelpItem.Items.Add(item);
        }
        HelpItem.Items.Add(new Separator());
        var about = new MenuItem { Header = "_About Open Analysis Studio" };
        about.Click += OnAbout;
        HelpItem.Items.Add(about);
        ModelScreen.Started += Watch;
        ResultsScreen.Changed += Watch;
        FittedScreen.Opened += Watch;
        FittedScreen.Removed += Count;
        Fitting.Stopped += () => { Engine.Ask<ModelState>(new { action = "modelStop" }); Watch(); };
        clock.Tick += (_, _) => Watch();
    }

    public async Task Open(string path) { if (MayLoseModels("Open this file in place of your data?")) await Load(new { action = "open", path }); }

    // MARK: Fitting

    private readonly DispatcherTimer clock = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private FitStatus? status;
    private int presented;
    /// <summary>False while the app is checked without anyone to answer.</summary>
    public bool Asks { get; set; } = true;
    public FitStatus? Status => status;

    /// <summary>Follows a calculation until it ends, and then shows what came out of it.</summary>
    private void Watch()
    {
        var old = status;
        status = Engine.Ask<FitStatus>(new { action = "modelStatus" })!;
        clock.IsEnabled = status.IsFitting || status.IsChecking;
        Count(status.Kept);
        Fitting.Show(status);
        var isOver = old?.IsFitting == true && !status.IsFitting;
        if (status.Presented != presented)
        {
            presented = status.Presented;
            if ((Steps.SelectedItem as Step)?.Id == "results") ResultsScreen.Refresh(file?.IsExample == true); else Show("results");
        }
        else if (isOver || status.Error != old?.Error || status.IsFitting != (old?.IsFitting ?? false) || old?.IsChecking == true && !status.IsChecking)
        {
            if (ModelScreen.IsVisible) ModelScreen.Refresh(status.IsFitting);
            if (ResultsScreen.IsVisible) ResultsScreen.Refresh(file?.IsExample == true);
        }
    }

    private int kept;
    private void Count() => Count(Engine.Ask<FitStatus>(new { action = "modelStatus" })!.Kept);
    private void Count(int models)
    {
        if (kept == models) return;
        kept = models;
        Steps.Items.Cast<Step>().Last().Badge = models > 0 ? $"{models}" : "";
        CommandManager.InvalidateRequerySuggested();
    }

    /// <summary>Other data end the model and its results.</summary>
    private bool MayLoseModels(string question)
    {
        var now = Engine.Ask<FitStatus>(new { action = "modelStatus" })!;
        return !Asks || now.Kept == 0 && !now.IsFitting
            || MessageBox.Show(this, "The model and its results are cleared too. The file on your computer is not changed.", question, MessageBoxButton.OKCancel, MessageBoxImage.Question, MessageBoxResult.Cancel) == MessageBoxResult.OK;
    }

    public void Show(string step) => Steps.SelectedItem = Steps.Items.Cast<Step>().First(s => s.Id == step);

    /// <summary>Reads off the main thread. A failure leaves the data on screen untouched.</summary>
    private async Task<bool> Load(object request)
    {
        if (isLoading) return false;
        isLoading = true;
        Loading.Visibility = Visibility.Visible;
        try
        {
            SetFile(await Engine.AskAsync<DataFile>(request), isNew: true);
            Steps.SelectedIndex = 0;
            // A file with one saved model opens its results, and one with several opens the list.
            Watch();
            if (status!.Kept > 0 && (Steps.SelectedItem as Step)?.Id == "data") Show("fitted");
            return true;
        }
        catch (EngineException problem)
        {
            MessageBox.Show(this, problem.Message, "The file could not be opened", MessageBoxButton.OK, MessageBoxImage.Warning);
            return false;
        }
        finally
        {
            isLoading = false;
            Loading.Visibility = Visibility.Collapsed;
            Update();
        }
    }

    private void SetFile(DataFile? new_, bool isNew)
    {
        isUpdating = true;
        file = new_;
        DataScreen.DataContext = TypesScreen.DataContext = file;
        Sheets.ItemsSource = file?.Sheets;
        Sheets.SelectedItem = file?.Sheet;
        if (isNew) FillTable();
        isUpdating = false;
    }

    private void FillTable()
    {
        Table.ItemsSource = null;
        Table.Columns.Clear();
        if (file is null) return;
        Table.Columns.Add(new DataGridTextColumn { Header = "", Binding = new Binding("Number"), ElementStyle = CellStyle(true, null), MinWidth = 44 });
        for (var i = 0; i < file.Variables.Length; i++)
        {
            var v = file.Variables[i];
            // A text block, so that an underscore in a name is not taken for a shortcut.
            Table.Columns.Add(new DataGridTextColumn
            {
                Header = new TextBlock { Text = v.Name }, Binding = new Binding($"Cells[{i}].Text"), ElementStyle = CellStyle(v.Kind.Id == "numeric", i), Width = new DataGridLength(120), MinWidth = 60,
            });
        }
        Table.FrozenColumnCount = 1;
        Table.ItemsSource = new RowList(file.RowCount);
    }

    private static Style CellStyle(bool isNumber, int? column)
    {
        var style = new Style(typeof(TextBlock));
        style.Setters.Add(new Setter(TextBlock.TextAlignmentProperty, isNumber ? TextAlignment.Right : TextAlignment.Left));
        style.Setters.Add(new Setter(TextBlock.TextTrimmingProperty, TextTrimming.CharacterEllipsis));
        style.Setters.Add(new Setter(VerticalAlignmentProperty, VerticalAlignment.Center));
        style.Setters.Add(new Setter(MarginProperty, new Thickness(8, 0, 8, 0)));
        if (column is { } i)
        {
            var missing = new DataTrigger { Binding = new Binding($"Cells[{i}].IsMissing"), Value = true };
            missing.Setters.Add(new Setter(OpacityProperty, 0.45));
            style.Triggers.Add(missing);
        }
        else style.Setters.Add(new Setter(OpacityProperty, 0.5));
        return style;
    }

    private void Update()
    {
        if (Steps.SelectedItem is not Step step) return;
        static Visibility Shown(bool x) => x ? Visibility.Visible : Visibility.Collapsed;
        var isReady = step.Id is "data" or "types" or "statistics" or "distributions" or "tests" or "visualize" or "model" or "results" or "fitted" or "beforeAfter";
        Heading.Text = step.Id == "data" && file is not null ? file.Name : step.Title;
        Sheets.Visibility = Shown(step.Id == "data" && file?.HasSheets == true);
        ExampleBanner.Visibility = Shown(file?.IsExample == true);
        GuideButton.Visibility = Shown(file?.Guide is not null);
        RemoveItem.IsEnabled = file is not null;
        Count();
        DropZone.Visibility = Shown(step.Id == "data" && file is null);
        DataScreen.Visibility = Shown(step.Id == "data" && file is not null);
        TypesScreen.Visibility = Shown(step.Id == "types" && file is not null);
        StatisticsScreen.Visibility = Shown(step.Id == "statistics" && file is not null);
        VisualizeScreen.Visibility = Shown(step.Id == "visualize" && file is not null);
        if (step.Id == "visualize" && file is not null) VisualizeScreen.Refresh(file.IsExample);
        DistributionsScreen.Visibility = Shown(step.Id == "distributions" && file is not null);
        if (step.Id == "distributions" && file is not null) DistributionsScreen.Refresh(file.IsExample);
        TestsScreen.Visibility = Shown(step.Id == "tests" && file is not null);
        if (step.Id == "tests" && file is not null) TestsScreen.Refresh();
        ModelScreen.Visibility = Shown(step.Id == "model" && file is not null);
        if (step.Id == "model" && file is not null) ModelScreen.Refresh(status?.IsFitting == true);
        ResultsScreen.Visibility = Shown(step.Id == "results" && file is not null);
        if (step.Id == "results" && file is not null) ResultsScreen.Refresh(file.IsExample);
        FittedScreen.Visibility = Shown(step.Id == "fitted" && file is not null);
        if (step.Id == "fitted" && file is not null) FittedScreen.Refresh();
        StudyScreen.Visibility = Shown(step.Id == "beforeAfter" && file is not null);
        if (step.Id == "beforeAfter" && file is not null) StudyScreen.Refresh(file.IsExample);
        EmptyScreen.Visibility = Shown(step.Id != "data" && (file is null || !isReady));
        EmptyTitle.Text = isReady ? "No data yet" : "Not in this version yet";
        EmptyText.Text = isReady ? "Load an Excel or CSV file first." : $"{step.Title} works in the Mac app and is still being built for Windows.";
        EmptyButton.Visibility = Shown(isReady);
        if (step.Id == "statistics" && file is not null)
        {
            var statistics = Engine.Ask<Statistics>(new { action = "statistics" })!;
            StatisticsScreen.DataContext = statistics;
            NumericCard.Visibility = Shown(statistics.Numeric.Length > 0);
            DatesCard.Visibility = Shown(statistics.Dates.Length > 0);
        }
    }

    private void OnStep(object sender, SelectionChangedEventArgs e) => Update();
    private void OnGoToData(object sender, RoutedEventArgs e) => Steps.SelectedIndex = 0;

    private async void OnChoose(object sender, ExecutedRoutedEventArgs e)
    {
        var dialog = new OpenFileDialog { Title = "Open Data File", Filter = "Data and saved models (*.xlsx;*.csv;*.tsv;*.txt;*.oasmodel)|*.xlsx;*.csv;*.tsv;*.txt;*.oasmodel|All files|*.*" };
        if (dialog.ShowDialog(this) == true) await Open(dialog.FileName);
    }

    private async void OnExample(object sender, RoutedEventArgs e) => await OpenExample((string)((Button)sender).Tag);

    /// <summary>Opens the screen that the example is for, with its choices filled in, once that screen is there.</summary>
    public async Task OpenExample(string name, string? kind = null)
    {
        if (!await MayOpenExample()) return;
        if (await Load(new { action = "example", name, field = kind }) && name is ("plot" or "test" or "model" or "study" or "series")) Show(name switch { "plot" => "visualize", "test" => "tests", "study" => "beforeAfter", _ => "model" });
    }

    /// <summary>Own data and models are not cleared without asking, and the models can be saved first.</summary>
    private async Task<bool> MayOpenExample()
    {
        if (!Asks || file is null || file.IsExample && Engine.Ask<FitStatus>(new { action = "modelStatus" })!.Kept == 0) return true;
        var hasModels = Engine.Ask<FitStatus>(new { action = "modelStatus" })!.Kept > 0;
        var question = new QuestionWindow("Open the example in place of your data?",
            (hasModels ? "Your data, choices and fitted models are cleared from the app." : "Your data and choices are cleared from the app.") + " The file on your computer is not changed.",
            hasModels ? ["Save Fitted Models First…", "Open Example"] : ["Open Example"]) { Owner = this };
        question.ShowDialog();
        return question.Answer == "Open Example" || question.Answer is not null && await Ui.SaveModels(this, "");
    }

    private void CanSaveModels(object sender, CanExecuteRoutedEventArgs e) => e.CanExecute = kept > 0;
    private async void OnSaveModels(object sender, ExecutedRoutedEventArgs e) => await Ui.SaveModels(this, "");
    private void OnExit(object sender, RoutedEventArgs e) => Close();
    private void OnHelpStart(object sender, RoutedEventArgs e) => HelpWindow.Open("topic.start");
    private void OnHelp(object sender, ExecutedRoutedEventArgs e) => HelpWindow.Open(HelpTopic);
    /// <summary>The page for the screen that is shown.</summary>
    public string HelpTopic => Engine.Ask<string>(new { action = "helpTopic", name = (Steps.SelectedItem as Step)?.Id ?? "data" })!;
    public string? Guide => file?.Guide;
    public string Summary => file is null ? "no data" : $"{file.Name} {file.RowCount} rows, {file.Variables.Length} variables";
    private void OnGuide(object sender, RoutedEventArgs e) { if (file?.Guide is { } page) HelpWindow.Open(page); }
    private void OnAbout(object sender, RoutedEventArgs e) => new AboutWindow { Owner = this }.ShowDialog();

    private void OnRemove(object sender, RoutedEventArgs e)
    {
        if (!MayLoseModels("Remove the data?")) return;
        Engine.Ask<DataFile>(new { action = "remove" });
        SetFile(null, isNew: true);
        Watch();
        Update();
    }

    private async void OnSheet(object sender, SelectionChangedEventArgs e)
    {
        if (isUpdating || Sheets.SelectedItem is not string name) return;
        if (MayLoseModels("Open this worksheet in place of the other one?")) await Load(new { action = "selectSheet", name });
        // Shows the sheet that is still open if the chosen one could not be read.
        isUpdating = true;
        Sheets.SelectedItem = file?.Sheet;
        isUpdating = false;
    }

    private void OnKind(object sender, SelectionChangedEventArgs e)
    {
        var box = (ComboBox)sender;
        if (!isUpdating && box.DataContext is Variable v && box.SelectedValue is string kind && kind != v.Kind.Id) SetKind(v, kind);
    }

    private void OnResetKind(object sender, RoutedEventArgs e)
    {
        if (((Hyperlink)sender).DataContext is Variable v) SetKind(v, v.Detected.Id);
    }

    private void SetKind(Variable v, string kind)
    {
        SetFile(Engine.Ask<DataFile>(new { action = "setKind", variable = v.Id, kind }), isNew: false);
        for (var i = 0; i < file!.Variables.Length; i++) Table.Columns[i + 1].SetCurrentValueStyle(CellStyle(file.Variables[i].Kind.Id == "numeric", i));
    }

    private static string? DroppedFile(DragEventArgs e) => e.Data.GetData(DataFormats.FileDrop) is string[] { Length: > 0 } files ? files[0] : null;

    private void OnDragOver(object sender, DragEventArgs e)
    {
        var isFile = DroppedFile(e) is not null;
        e.Effects = isFile ? DragDropEffects.Copy : DragDropEffects.None;
        DropFrame.StrokeThickness = isFile ? 4 : 2;
        e.Handled = true;
    }

    private void OnDragLeave(object sender, DragEventArgs e) => DropFrame.StrokeThickness = 2;

    private async void OnDrop(object sender, DragEventArgs e)
    {
        DropFrame.StrokeThickness = 2;
        if (DroppedFile(e) is { } path) await Open(path);
    }
}

file static class ColumnStyle
{
    public static void SetCurrentValueStyle(this DataGridColumn column, Style style) => ((DataGridTextColumn)column).ElementStyle = style;
}
