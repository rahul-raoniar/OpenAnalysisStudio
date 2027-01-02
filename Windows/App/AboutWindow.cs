using System.Diagnostics;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;

namespace OpenAnalysisStudio;

/// <summary>What the app is for, who made it and under which license.</summary>
public sealed class AboutWindow : Window
{
    public AboutWindow()
    {
        var about = Engine.Ask<About>(new { action = "about", version = Ui.Version })!;
        (Title, Width, SizeToContent, ResizeMode, ShowInTaskbar) = ("About Open Analysis Studio", 520, SizeToContent.Height, ResizeMode.NoResize, false);
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        static TextBlock Middle(TextBlock text) { text.TextAlignment = TextAlignment.Center; return text; }
        var rows = new Grid { ColumnDefinitions = { new ColumnDefinition { Width = new GridLength(90) }, new ColumnDefinition() } };
        void Row(string title, UIElement content)
        {
            var i = rows.RowDefinitions.Count;
            rows.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var name = Ui.Text(title, isQuiet: true);
            Grid.SetRow(name, i);
            Grid.SetRow(content, i);
            Grid.SetColumn(content, 1);
            rows.Children.Add(name);
            rows.Children.Add(content);
        }
        static TextBlock Link(string title, string address) => Ui.Link(title, () => Process.Start(new ProcessStartInfo(address) { UseShellExecute = true }));
        Row("Developer", Ui.Selectable(about.Developer));
        Row("License", Ui.Selectable(about.License));
        Row("Citation", new TextBlock(HelpWindow.Rich(about.Citation)) { TextWrapping = TextWrapping.Wrap, FontSize = 14, Margin = new Thickness(0, 0, 0, 6) });
        var source = Link("Source code", about.SourceCode);
        source.Margin = new Thickness(16, 0, 0, 0);
        Row("Links", new StackPanel { Orientation = Orientation.Horizontal, Children = { Link("Website", about.Website), source } });
        var card = new Border { Child = rows, Margin = new Thickness(0, 12, 0, 14) };
        card.SetResourceReference(StyleProperty, "Card");
        Content = new StackPanel
        {
            Margin = new Thickness(28, 24, 28, 24),
            Children = { new Image { Source = new System.Windows.Media.Imaging.BitmapImage(new Uri("pack://application:,,,/icon.png")), Width = 88, Height = 88, Margin = new Thickness(0, 0, 0, 10) }, Middle(Ui.Text("Open Analysis Studio", 22, true)), Middle(Ui.Text("Version " + Ui.Version, isQuiet: true)), Ui.Text(about.Purpose), Ui.Text(about.Story), card, Middle(Ui.Note(about.Copyright)) },
        };
        PreviewKeyDown += (_, e) => { if (e.Key == System.Windows.Input.Key.Escape) Close(); };
    }
}
