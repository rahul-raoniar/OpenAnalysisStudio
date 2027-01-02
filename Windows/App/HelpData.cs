namespace OpenAnalysisStudio;

// What Help shows; see HelpBridge.swift.

public sealed record HelpLink(string Id, string Title);
public sealed record HelpGroup(string Title, HelpLink[] Pages);
public sealed record HelpPart(string Title, HelpGroup[] Groups);
public sealed record HelpList(HelpPart[] Sections, HelpLink[] Topics);
public sealed record HelpBlock(string Kind, string Text, string Color, string[] Headers, string[][] Rows);
public sealed record HelpPage(string Id, string Title, string Subtitle, string? Badge, bool IsParametric, string ExampleName, string? ExampleKind, HelpBlock[] Blocks);
public sealed record HelpSheet(string Story, string Warning, string[] Headers, bool[] IsNumber, string[][] Rows, string FileName, bool HasDates);
public sealed record HelpMatch(string Title, string Text, string Page, string PageTitle);
public sealed record About(string Purpose, string Story, string Developer, string License, string Copyright, string Website, string SourceCode, string Citation);
