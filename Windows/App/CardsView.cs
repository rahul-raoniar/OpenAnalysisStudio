using System.Text.Json;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>Draws cards that the engine describes. A card stays as it is while its content does, so that typing and the place on the page are kept.</summary>
public sealed class CardsView : StackPanel
{
    public event Action<string, string>? Chosen;
    public bool IsExample { get; set; }

    private sealed class Shown(StackPanel panel, FormView? form, string content) { public StackPanel Panel = panel; public FormView? Form = form; public string Content = content; }
    private readonly List<Shown> cards = [];
    private string key = "";

    public void Show(CardData[] new_, string newKey)
    {
        if (newKey != key || new_.Length != cards.Count) { Children.Clear(); cards.Clear(); key = newKey; }
        for (var i = 0; i < new_.Length; i++)
        {
            var c = new_[i];
            var content = JsonSerializer.Serialize(c);
            if (i < cards.Count && cards[i].Content == content) continue;
            var hasForm = c.Parts.FirstOrDefault()?.Kind == "form";
            if (i < cards.Count && hasForm && cards[i].Form is { } form)
            {
                // The header and the form stay, and everything below them is new.
                cards[i].Content = content;
                cards[i].Panel.Children.RemoveRange(2, cards[i].Panel.Children.Count - 2);
                form.Show([new("", c.Parts[0].Fields)]);
                Fill(cards[i].Panel, c, 1);
                if (Side(c) is { } side && cards[i].Panel.Children[0] is DockPanel header && header.Children.Count > 1) { header.Children.RemoveAt(0); DockPanel.SetDock(side, Dock.Right); header.Children.Insert(0, side); }
                continue;
            }
            var card = Ui.Card(c.Title, Side(c));
            if (c.Tint is { } tint) card.BorderBrush = Ui.Tint(tint, 0.7);
            var shown = new Shown((StackPanel)card.Child, null, content);
            if (hasForm)
            {
                shown.Form = new FormView { IsWide = true, Margin = new Thickness(0, 0, 0, 8) };
                shown.Form.Chosen += (id, value) => Chosen?.Invoke(id, value);
                shown.Form.Show([new("", c.Parts[0].Fields)]);
                shown.Panel.Children.Add(shown.Form);
            }
            Fill(shown.Panel, c, hasForm ? 1 : 0);
            if (i < cards.Count) { cards[i] = shown; Children.RemoveAt(i); Children.Insert(i, card); } else { cards.Add(shown); Children.Add(card); }
        }
    }

    private FrameworkElement? Side(CardData c)
    {
        if (c.Plot is { } plot) return Ui.SavePlot(plot, c.Title, c.FileName, IsExample);
        var tables = c.Parts.Where(p => p.Table is not null).Select(p => p.Table!).ToArray();
        return tables.Length == 0 ? null : Ui.CopyTable(tables);
    }

    private void Fill(StackPanel panel, CardData c, int start)
    {
        foreach (var p in c.Parts.Skip(start)) panel.Children.Add(Make(p));
        if (c.Plot is { } plot)
        {
            var view = new PlotView();
            view.Show(plot);
            AutomationProperties.SetName(view, c.Title);
            panel.Children.Add(view);
        }
        foreach (var p in c.Below) panel.Children.Add(Make(p));
    }

    public FrameworkElement Make(Part p)
    {
        switch (p.Kind)
        {
            case "text": return Ui.Selectable(p.Text);
            case "large": return Ui.Text(p.Text, 16);
            case "huge": return Ui.Text(p.Text, 32, true);
            case "note": var note = Ui.Note(p.Text); note.Margin = new Thickness(0, 6, 0, 0); return note;
            case "info": return Ui.Sign("\uE946", Ui.Text(p.Text, 13, isQuiet: true));
            case "warning": return Ui.Sign("\uE7BA", Ui.Text(p.Text, 13.5), "orange");
            case "good": return Ui.Sign("\uE73E", Ui.Text(p.Text), "green");
            case "up": return Ui.Sign("\uE74A", Ui.Selectable(p.Text), "blue");
            case "down": return Ui.Sign("\uE74B", Ui.Selectable(p.Text), "orange");
            case "heading": var heading = Ui.Text(p.Text, 14, true); heading.Margin = new Thickness(0, 14, 0, 6); return heading;
            case "table": return Table(p);
            case "statistics":
                var line = new WrapPanel { Margin = new Thickness(0, 10, 0, 0) };
                foreach (var i in p.Items)
                {
                    var name = Ui.Note(i.Name);
                    name.Margin = new Thickness(0);
                    line.Children.Add(new StackPanel { Margin = new Thickness(0, 0, 28, 8), Background = System.Windows.Media.Brushes.Transparent, ToolTip = i.Help.Length > 0 ? i.Help : null, Children = { new TextBlock { Text = i.Value, FontSize = 18, FontWeight = FontWeights.SemiBold }, name } });
                }
                return line;
            case "button":
                var button = new Button { Content = p.Text, Margin = new Thickness(0, 4, 0, 6), ToolTip = p.Items.FirstOrDefault() is { Help.Length: > 0 } help ? help.Help : null };
                AutomationProperties.SetAutomationId(button, p.Id);
                button.Click += (_, _) => Chosen?.Invoke(p.Id, "");
                return button;
            case "share":
                var share = new DockPanel { Margin = new Thickness(0, 0, 0, 2) };
                var percent = Ui.Text(p.Items[0].Name, 14, true);
                DockPanel.SetDock(percent, Dock.Right);
                share.Children.Add(percent);
                share.Children.Add(Ui.Text(p.Text));
                var bar = new ProgressBar { Maximum = 1, Value = p.Share, Height = 8 };
                AutomationProperties.SetName(bar, p.Text);
                var range = Ui.Note(p.Items[0].Value);
                range.Margin = new Thickness(0, 4, 0, 10);
                return new StackPanel { Children = { share, bar, range } };
            case "more":
                var more = new StackPanel { Margin = new Thickness(0, 4, 0, 0) };
                foreach (var q in p.Parts) more.Children.Add(Make(q));
                return new Expander { Header = p.Text, Content = more, Margin = new Thickness(0, 10, 0, 0) };
            default: throw new NotSupportedException(p.Kind);
        }
    }

    private FrameworkElement Table(Part p)
    {
        var table = p.Table!;
        UIElement Cell(string text, int row, int column) => new TextBlock { Text = text, FontSize = 14, MaxWidth = 420, TextWrapping = TextWrapping.Wrap, FontWeight = row < p.Strong.Length && p.Strong[row] || p.Cells.Any(c => c[0] == row && c[1] == column) ? FontWeights.SemiBold : FontWeights.Normal };
        var rows = table.Rows.Select((r, i) =>
        {
            var cells = r.Select((c, j) => Cell(c, i, j)).ToList();
            if (i < p.Opens.Length) { var open = Ui.Link("Open", () => Chosen?.Invoke("open", p.Opens[i])); AutomationProperties.SetName(open, "Open " + (r.Length > 1 ? r[1] : r[0])); cells.Add(open); }
            return cells.ToArray();
        }).ToList();
        return Ui.Table(p.Opens.Length > 0 ? [.. table.Headers, ""] : table.Headers, rows, lineAbove: p.LineAbove);
    }
}
