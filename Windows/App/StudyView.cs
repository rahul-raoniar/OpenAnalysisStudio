using System.Windows;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>The Before and After screen: the method, its choices, and the result, which follows each choice.</summary>
public sealed class StudyView : UserControl
{
    private readonly FormView form = new() { IsWide = true, AsCards = true };
    private readonly CardsView cards = new();
    private readonly ProgressBar busy = new() { IsIndeterminate = true, Margin = new Thickness(0, 10, 0, 20) };
    private readonly Button save = Ui.SaveMenu("study");
    private readonly SemaphoreSlim turn = new(1);
    private int waiting;
    public StudyResult? Result { get; private set; }
    public bool IsReady => waiting == 0;

    public StudyView()
    {
        (save.HorizontalAlignment, save.Margin, save.Visibility) = (HorizontalAlignment.Right, new Thickness(0, 0, 0, 10), Visibility.Collapsed);
        busy.Visibility = Visibility.Collapsed;
        Content = Ui.Page(new StackPanel { Children = { form, save, busy, cards } });
        form.Chosen += (field, value) =>
        {
            // Difference-in-differences is a model, so its choices are on the Model screen.
            if (field.StartsWith("differences.", StringComparison.Ordinal))
            {
                Engine.Ask<ModelState>(new { action = "modelSet", field = "differences", value = field["differences.".Length..] });
                ((MainWindow)Window.GetWindow(this)).Show("model");
            }
            else if (field == "series")
            {
                Engine.Ask<ModelState>(new { action = "modelSet", field = "interrupted", value = "" });
                ((MainWindow)Window.GetWindow(this)).Show("model");
            }
            else Set(field, value);
        };
        cards.Chosen += Set;
    }

    public void Refresh(bool isExample)
    {
        cards.IsExample = isExample;
        Show(Engine.Ask<StudyState>(new { action = "study" }));
    }

    public void Set(string field, string value) => Show(Engine.Ask<StudyState>(new { action = "studySet", field, value }));

    private async void Show(StudyState? state)
    {
        if (state is null) return;
        form.Show(state.Form);
        waiting++;
        if (cards.Children.Count == 0) busy.Visibility = Visibility.Visible;
        await turn.WaitAsync();
        try
        {
            // Only the last of several quick choices is calculated.
            if (waiting > 1) return;
            var new_ = await Engine.AskAsync<StudyResult>(new { action = "studyRun" });
            if (waiting > 1 || new_ is null) return;
            Result = new_;
            cards.Show(new_.Cards, "");
            save.Visibility = new_.CanSave ? Visibility.Visible : Visibility.Collapsed;
            busy.Visibility = Visibility.Collapsed;
        }
        finally { turn.Release(); waiting--; }
    }
}
