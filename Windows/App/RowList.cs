using System.Collections;

namespace OpenAnalysisStudio;

public sealed class Row(int index, Cell[] cells)
{
    public int Index { get; } = index;
    public int Number => Index + 1;
    public Cell[] Cells { get; } = cells;
}

/// <summary>The rows of the open data, fetched in blocks as the table scrolls to them.</summary>
public sealed class RowList(int count) : IList
{
    private const int Block = 200, Kept = 40;
    private readonly Dictionary<int, Row[]> blocks = [];
    private readonly Queue<int> order = new();

    public int Count => count;

    public object? this[int index]
    {
        get
        {
            var b = index / Block;
            if (!blocks.TryGetValue(b, out var rows))
            {
                var cells = Engine.Ask<Cell[][]>(new { action = "rows", start = b * Block, count = Block })!;
                rows = [.. cells.Select((c, i) => new Row(b * Block + i, c))];
                blocks[b] = rows;
                order.Enqueue(b);
                if (order.Count > Kept) blocks.Remove(order.Dequeue());
            }
            return rows[index % Block];
        }
        set => throw new NotSupportedException();
    }

    public int IndexOf(object? value) => value is Row row ? row.Index : -1;
    public bool Contains(object? value) => value is Row;
    public IEnumerator GetEnumerator() { for (var i = 0; i < count; i++) yield return this[i]; }
    public bool IsFixedSize => true;
    public bool IsReadOnly => true;
    public bool IsSynchronized => false;
    public object SyncRoot => this;
    public void CopyTo(Array array, int index) { for (var i = 0; i < count; i++) array.SetValue(this[i], index + i); }
    public int Add(object? value) => throw new NotSupportedException();
    public void Clear() => throw new NotSupportedException();
    public void Insert(int index, object? value) => throw new NotSupportedException();
    public void Remove(object? value) => throw new NotSupportedException();
    public void RemoveAt(int index) => throw new NotSupportedException();
}
