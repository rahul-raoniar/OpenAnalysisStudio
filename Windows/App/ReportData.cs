namespace OpenAnalysisStudio;

// What TestBridge.swift, FitterBridge.swift and ReportBridge.swift send.
public sealed record TableData(string Title, string[] Headers, string[][] Rows, string Html, string Tabbed);

public sealed record TestInfo(string Id, string Title, string Use, string? Badge, bool IsParametric);
public sealed record TestTopic(string Title, TestInfo[] Tests);
public sealed record TestFamily(string Id, string Title, string Color, TestTopic[] Topics);
public sealed record TestList(TestFamily[] Families);
public sealed record TestState(string Test, string Family, string Title, string FamilyTitle, string Color, string Use, string Null, string Assumes, string? Badge, bool IsParametric, bool IsChoosing, string OthersTitle, FieldOption[] Others, FormSection[] Form);
public sealed record TestResult(string Title, string Conclusion, string Citation, bool IsClear, string[] Notes, TableData[] Tables);

public sealed record FitRow(string Id, string Title, bool IsTop, bool IsShown, string[] Values, string? P, string State);
public sealed record FitDetails(string Title, string Use, TableData Parameters, string? ParameterNote, TableData Tests, string TestNote);
public sealed record SkippedFit(string Name, string Reason);
public sealed record FitResult(string Key, string Name, string[] Sentences, string Note, string Criterion, FieldOption[] Criteria, string[] Headers, FitRow[] Rows, TableData Copy, FitDetails? Details, SkippedFit[] Skipped);
public sealed record FitterState(FormSection[] Form, bool CanFit, bool IsFitting, bool IsBusy, string? Problem, FitResult? Result);
public sealed record FitPlot(string Title, string FileName, string[] Notes, PlotContent Plot);

public sealed record ReportPart(string Kind, string Text, string[] Headers, string[][] Rows, double[] Widths, bool[] IsNumber, PlotContent? Plot);
public sealed record Report(string Title, string FileName, double Width, double Height, double PlotWidth, double PlotHeight, ReportPart[] Parts);
