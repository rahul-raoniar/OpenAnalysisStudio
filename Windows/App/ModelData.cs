namespace OpenAnalysisStudio;

// What the engine sends for the Model and Results screens; see ModelBridge.swift, ModelDesk.swift and CardBridge.swift.
public sealed record ModelInfo(string Id, string Title, string Text, string Note, bool IsStrong, bool IsSelected);
public sealed record ModelGroup(string Id, string Title, string Color, string Names, bool IsLocked, ModelInfo[] Models, bool TakesSeveral);
public sealed record ModelState(ModelGroup[] Groups, string Hint, string? Type, bool HasOutcome, string Chosen, FormSection[] Form, string Button, bool IsReady, string? Summary, string Advice, string? Error);

public sealed record FitStage(string Title, string Color, int Finished, int Count, bool IsCurrent);
public sealed record FitStatus(bool IsFitting, bool IsChecking, string? Error, int Presented, int Kept, double Elapsed, string? Model, string Activity, string? Steps, FitStage[] Stages, double[] Climb, string? Likelihood, string? Iteration);

public sealed record PartItem(string Name, string Value, string Help);
public sealed record Part(string Kind, string Text, string Id, TableData? Table, bool[] Strong, string[] Opens, PartItem[] Items, Field[] Fields, Part[] Parts, double Share, int[][] Cells, int? LineAbove);
public sealed record CardData(string Title, Part[] Parts, PlotContent? Plot, string FileName, Part[] Below, string? Tint);
public sealed record ResultsState(string Key, string Title, string Name, bool IsComparison, bool CanGoBack, FieldOption[] Sections, string Section, Part[] Top, CardData[] Notes, CardData[] Cards);

// See FittedBridge.swift and StudyBridge.swift.
public sealed record FittedEntry(int Id, string Name, string Description, string? Measure, bool IsTicked, bool CanTick);
public sealed record FittedState(string Intro, FittedEntry[] Entries, string SaveTitle, string SaveNote, CardData[] Cards);
public sealed record StudyState(FormSection[] Form);
public sealed record StudyResult(bool CanSave, CardData[] Cards);
