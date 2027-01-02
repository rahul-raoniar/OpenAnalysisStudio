using System.Windows;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>A question with buttons that say what they do. The last one is the usual answer, and Cancel is always there.</summary>
public sealed class QuestionWindow : Window
{
    public string? Answer { get; private set; }

    public QuestionWindow(string question, string text, string[] answers)
    {
        (Title, Width, SizeToContent, ResizeMode, ShowInTaskbar) = ("Open Analysis Studio", 480, SizeToContent.Height, ResizeMode.NoResize, false);
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        var buttons = new WrapPanel { HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 14, 0, 0) };
        foreach (var answer in answers)
        {
            var button = new Button { Content = answer, Margin = new Thickness(8, 0, 0, 0), IsDefault = answer == answers[^1] };
            if (button.IsDefault) button.SetResourceReference(StyleProperty, "AccentButtonStyle");
            button.Click += (_, _) => { Answer = answer; Close(); };
            buttons.Children.Add(button);
        }
        buttons.Children.Add(new Button { Content = "Cancel", Margin = new Thickness(8, 0, 0, 0), IsCancel = true });
        Content = new StackPanel { Margin = new Thickness(24, 20, 24, 20), Children = { Ui.Text(question, 17, true), Ui.Text(text), buttons } };
    }
}
