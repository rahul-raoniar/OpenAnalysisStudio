using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Shapes;

namespace OpenAnalysisStudio;

/// <summary>How far a fit has come. How long a model takes is not known in advance, so this counts models and promises no time.</summary>
public sealed class FitPanel : UserControl
{
    public event Action? Stopped;

    private readonly TextBlock model = Ui.Note(""), activity = Ui.Text("", 15, true), steps = Ui.Text(""), details = Ui.Note("");
    private readonly UniformGrid stages = new() { Rows = 1 };
    private readonly Polyline climb = new() { Width = 120, Height = 26, StrokeThickness = 2, StrokeLineJoin = PenLineJoin.Round, Stroke = Ui.Tint("blue"), Margin = new Thickness(0, 0, 12, 0) };

    public FitPanel()
    {
        foreach (var t in new[] { model, activity, steps, details }) t.Margin = new Thickness(0);
        AutomationProperties.SetLiveSetting(activity, AutomationLiveSetting.Polite);
        var stop = new Button { Content = "Stop", IsCancel = true, Margin = new Thickness(16, 0, 0, 0), ToolTip = "Ends the calculation. Everything else stays as it was." };
        AutomationProperties.SetAutomationId(stop, "stop");
        stop.Click += (_, _) => Stopped?.Invoke();
        var side = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Children = { steps, stop } };
        steps.VerticalAlignment = details.VerticalAlignment = VerticalAlignment.Center;
        DockPanel.SetDock(side, Dock.Right);
        var search = new StackPanel { Orientation = Orientation.Horizontal, Height = 26, Background = Brushes.Transparent, Children = { climb, details },
            ToolTip = "The search climbs to the highest log-likelihood. It starts from several places, so the line begins again now and then." };
        var card = new Border { MaxWidth = 1000, Margin = new Thickness(24, 6, 24, 12), Child = new StackPanel { Children = { new DockPanel { Margin = new Thickness(0, 0, 0, 8), Children = { side, new StackPanel { Children = { model, activity } } } }, stages, search } } };
        card.SetResourceReference(StyleProperty, "Card");
        Content = card;
    }

    public void Show(FitStatus s)
    {
        // Most fits are over before anyone could read this.
        Visibility = s.IsFitting && s.Elapsed > 0.6 ? Visibility.Visible : Visibility.Collapsed;
        if (Visibility != Visibility.Visible) return;
        model.Text = s.Model ?? "";
        model.Visibility = s.Model is null ? Visibility.Collapsed : Visibility.Visible;
        activity.Text = s.Activity;
        var time = TimeSpan.FromSeconds(Math.Floor(s.Elapsed));
        steps.Text = (s.Steps is { } x ? x + "   " : "") + $"{(int)time.TotalMinutes}:{time.Seconds:00}";
        details.Text = string.Join("    ", new[] { s.Likelihood, s.Iteration }.Where(t => t is not null));
        stages.Children.Clear();
        foreach (var stage in s.Stages)
        {
            var blocks = new UniformGrid { Rows = 1, Height = 12, Margin = new Thickness(0, 0, 0, 5) };
            for (var k = 0; k < stage.Count; k++)
                blocks.Children.Add(new Border { CornerRadius = new CornerRadius(3), Margin = new Thickness(0, 0, stage.Count > 40 ? 1 : 3, 0), Background = Ui.Tint(stage.Color, k < stage.Finished ? 1 : k == stage.Finished && stage.IsCurrent ? 0.45 : 0.15) });
            var name = Ui.Note($"{(stage.Finished == stage.Count ? "\u2713 " : "")}{stage.Title}  {stage.Finished}/{stage.Count}");
            name.TextTrimming = TextTrimming.CharacterEllipsis;
            name.TextWrapping = TextWrapping.NoWrap;
            stages.Children.Add(new StackPanel { Margin = new Thickness(0, 0, 14, 0), Children = { blocks, name } });
        }
        climb.Visibility = s.Climb.Length > 1 ? Visibility.Visible : Visibility.Collapsed;
        if (s.Climb.Length < 2) return;
        double low = s.Climb.Min(), range = Math.Max(s.Climb.Max() - low, 1e-9);
        climb.Points = [.. s.Climb.Select((v, k) => new Point(120.0 * k / (s.Climb.Length - 1), 25 - 24 * (v - low) / range))];
    }
}
