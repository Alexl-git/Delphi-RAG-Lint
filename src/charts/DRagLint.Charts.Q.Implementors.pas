unit DRagLint.Charts.Q.Implementors;

(* The `implementors` question (1.40, spec docs\superpowers\specs\2026-11-01-interface-report-design.md):
  the interface report as a chart. Delphi-only -- there is no Emit-*.ps1 for it; the engine is
  DRagLint.Query.Implementors, the same one the `implementors` verb, the LSP and the MCP tool use,
  so the chart and `drag-lint implementors --format dot` draw the same picture. *)

interface

const
  /// <summary>The registered question id.</summary>
  IMPLEMENTORS_ID = 'implementors';

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions,
  DRagLint.Core.Interfaces, DRagLint.Storage.SQLite,
  DRagLint.Charts.Question, DRagLint.Charts.Dot, DRagLint.Charts.Text,
  DRagLint.Query.Implementors;

{ The use sites of the first pCap routines, all sites of each: an arrow has a true count or is not drawn. }
function SitesOfFirst(const pSites: TArray<TImplSite>; pCap: Integer): TArray<TImplSite>;
begin
  Result:= nil;
  var Routines: TArray<string>:= nil;
  for var Site in pSites do
  begin
    if not MatchStr(Site.Enclosing, Routines) then
    begin
      if Length(Routines) >= pCap then Continue;
      Routines:= Routines + [Site.Enclosing];
    end;
    Result:= Result + [Site];
  end;
end;

/// <summary>Answers `implementors` for pArgs.Target: interface, interface member, class or class method.</summary>
/// <param name="pArgs">The question arguments; Target is the symbol, Cap bounds the routines drawn that use it.</param>
/// <param name="pOutDir">Where the layout files are written.</param>
/// <returns>The chart result: LeftCount = implementors, RightCount = sites.</returns>
/// <exception cref="EChartsQuestion">The target matches no reportable symbol, or several.</exception>
/// <remarks>Opens a read-only TSQLiteSymbolStore on the guarded DB.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  Result:= Default(TChartResult);
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pArgs.GuardedDb, True);
  var Opts:= TImplementorsOptions.Defaults;
  Opts.WithUses:= True;
  Opts.MaxSites:= 0; { all: the cap counts routines }
  var Report: TImplementorsReport;
  try
    Report:= BuildImplementorsReport(Store, pArgs.Target, Opts);
  except
    on E: EImplementorsTarget do
      Exception.RaiseOuterException(EChartsQuestion.Create(E.Message));
  end;
  if pArgs.Cap > 0 then Report.Sites:= SitesOfFirst(Report.Sites, pArgs.Cap);
  var Msgs: TArray<string>;
  var Base:= TRegEx.Replace(Report.TargetQName, '[^A-Za-z0-9]', '_') + '_implementors';
  { RowHref is already XML-escaped, as the HTML-like label's TD HREF needs. }
  Result.Layout:= DotLayout(pArgs.Dot, ImplementorsReportToChart(Report, False,
    function(pFile: string; pLine: Integer): string
    begin
      Result:= RowHref(pFile, pLine);
    end), pOutDir, Base, Msgs);
  Result.LeftCount:= Length(Report.Implementors);
  Result.RightCount:= Report.SitesTotal;
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors > 0;
  Result.Fields:= [TMetaField.Str('Resolved', Report.TargetQName), TMetaField.Str('Kind', Report.TargetKind),
    TMetaField.Int('Implementors', Length(Report.Implementors)), TMetaField.Int('Unanswered', Length(Report.Unanswered)),
    TMetaField.Int('Sites', Report.SitesTotal), TMetaField.Int('ShownSites', Length(Report.Sites)),
    TMetaField.Int('LibraryImplementors', Report.LibraryImplementors)];
end;

initialization
  RegisterChartQuestion(IMPLEMENTORS_ID, Emit);

end.
