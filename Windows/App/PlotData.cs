namespace OpenAnalysisStudio;

// What PlotBridge.swift sends.
public sealed record PlotKindInfo(string Id, string Title, string Use);
public sealed record PlotPurpose(string Title, string Color, PlotKindInfo[] Kinds);
public sealed record FieldOption(string Id, string Title, string Help = "", bool IsOff = false);
public sealed record Field(string Id, string Kind, string Title, string Value, FieldOption[] Options, double Low, double High, string Prompt, string Help, string Note = "", string Detail = "", string Alert = "", bool IsOff = false);
public sealed record FormSection(string Title, Field[] Fields, PlotContent[]? Plots = null, string MoreTitle = "", PlotContent[]? More = null);
public sealed record PlotState(string Kind, string Use, string? Problem, string FileName, double Height, PlotPurpose[] Purposes, FormSection[] Form);

public sealed record PlotRect(double[] X, double[] Y, int Series, double? Level, string Text);
public sealed record PlotPath(double[] X, double[] Y, int Series, bool IsDashed, bool IsThin, bool IsInk, bool IsFaint);
public sealed record PlotBand(double[] At, double[] Low, double[] High, int Series, bool IsUpright, bool IsFaint);
public sealed record PlotSector(string Name, double Share);
public sealed record PlotTick(double Value, string Name);
public sealed record PlotPanel(int Id, string Title, PlotRect[] Rects, PlotBand[] Bands, PlotPath[] Paths, PlotSector[] Sectors, double[] X, double[] Y, int[] Series, double[] Sizes, double[]? Range = null);
public sealed record PlotContent(string Kind, string Title, string XLabel, string YLabel, string[] Series, string[] Notes, PlotPanel[] Panels, double[] X, double[] Y, PlotTick[]? XTicks, PlotTick[]? YTicks,
    bool XIsLog, bool YIsLog, bool IsFlipped, bool ShowsGrid, bool ShowsLegend, bool ShowsValues, bool ShowsHover, bool HasBars, string BarLabelPlace, double Opacity, double PointSize, double LineWidth, double Height,
    string[] Colors, string Color, string? FullAxis, bool CanSelect);

public sealed record Found(string[] Lines, double[]? Mark, double[]? Guide);
