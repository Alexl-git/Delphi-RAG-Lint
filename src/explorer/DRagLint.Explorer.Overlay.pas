unit DRagLint.Explorer.Overlay;

{ drag-lint 2.1 -- Project Explorer: the measures that are not in the index. Coverage comes from the file that `import-coverage`
  keeps beside the index, findings from a document that `lint-all --json` wrote, changes from the commit log. Each part fills one
  field of TExplorerUnit.Measures and needs the full paths, so it runs before DRagLint.Explorer.Share. }

interface

uses
  DRagLint.Explorer.Types; // dl:unit DRagLint.Explorer.Types accepted -- the model records of every explorer part, EXPLORER_NONE among them

type
  /// <summary>A measure was asked for and cannot be read; the message says why.</summary>
  EExplorerOverlay = class(EExplorer);

/// <summary>Adds the test coverage that was imported for the index.</summary>
/// <param name="pModel">The loaded model; HasCoverage, CoverLines and CoveredLines are filled.</param>
/// <param name="pDbPath">The index; its coverage file is the one `import-coverage` writes.</param>
/// <remarks>
/// Without an import nothing changes. Records are matched to routines as `import-coverage` matches them.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.Coverage.LoadCoverageSidecar, DRagLint.CLI.Coverage.MatchCoverage</para>
/// <seealso cref="DRagLint.CLI.Coverage.LoadCoverageSidecar"/>
/// <seealso cref="DRagLint.CLI.Coverage.MatchCoverage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddCoverage(var pModel: TExplorerModel; const pDbPath: string);

/// <summary>Counts the lint findings of each unit.</summary>
/// <param name="pModel">The loaded model; HasFindings and Findings are filled.</param>
/// <param name="pFile">A document of `lint-all --json`.</param>
/// <returns>How many findings belong to no unit of the model.</returns>
/// <exception cref="EExplorerOverlay">The file is missing or is no such document.</exception>
/// <remarks>
/// A finding belongs to the unit with the same path, else to the only unit with the same file name. The rows in which lint-all
/// reports on its own run are no findings.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Overlay.PathKey, DRagLint.Explorer.Overlay.ReadFindings, DRagLint.Explorer.Overlay.UnitsBy, System.Generics.Collections.TArray.Contains/2, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONArray.GetEnumerator, System.SysUtils.Exception.Create/1, System.SysUtils.ExtractFileName</para>
/// <seealso cref="DRagLint.Explorer.Overlay.PathKey"/>
/// <seealso cref="DRagLint.Explorer.Overlay.ReadFindings"/>
/// <seealso cref="DRagLint.Explorer.Overlay.UnitsBy"/>
/// <seealso cref="System.Generics.Collections.TArray.Contains"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AddFindings(var pModel: TExplorerModel; const pFile: string): Integer;

/// <summary>Counts the commits that added or changed each unit.</summary>
/// <param name="pModel">The loaded model; ChangesSince and Changes are filled.</param>
/// <param name="pSince">A day YYYY-MM-DD, or a revision that is itself not counted.</param>
/// <exception cref="EExplorerOverlay">The units are in no git or hg working copy, or the revision is unknown.</exception>
/// <remarks>
/// Merges are not read, and a commit with more than MECHANICAL_FILES files counts for no unit.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Overlay.PathKey, DRagLint.Explorer.Overlay.UnitsBy, DRagLint.Query.Vcs.FindWorkingCopy, DRagLint.Query.Vcs.ReadCommitLog, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Exception.Create/1, System.SysUtils.ExtractFileDir</para>
/// <seealso cref="DRagLint.Explorer.Overlay.PathKey"/>
/// <seealso cref="DRagLint.Explorer.Overlay.UnitsBy"/>
/// <seealso cref="DRagLint.Query.Vcs.FindWorkingCopy"/>
/// <seealso cref="DRagLint.Query.Vcs.ReadCommitLog"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddChanges(var pModel: TExplorerModel; const pSince: string);

/// <summary>Counts how many people changed each unit, over the whole history.</summary>
/// <param name="pModel">The loaded model; HasOwners and Authors are filled.</param>
/// <exception cref="EExplorerOverlay">The history cannot be read.</exception>
/// <remarks>Counts only: no name gets into the model. Commits, renames and the .mailmap are read as `ask knowledge-map` reads them.</remarks>
procedure AddOwners(var pModel: TExplorerModel);

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, DRagLint.Query.Metrics, DRagLint.Query.Vcs, DRagLint.CLI.Coverage, DRagLint.Core.Notices, DRagLint.Report.KnowledgeHistory,
  DRagLint.Charts.Q.ChangeCoupling; // dl:unit DRagLint.Charts.Q.ChangeCoupling accepted -- the same limit for a mechanical commit as the chart

type
  TNames = TDictionary<string, Integer>;

function PathKey(const pPath: string): string;
begin
  Result:= LowerCase(pPath.Replace('/', '\'));
end;

{ path -> unit; with pByName the file name -> unit, EXPLORER_NONE for a name that two units share }
function UnitsBy(const pModel: TExplorerModel; pByName: Boolean): TNames;
begin
  Result:= TNames.Create;
  for var U:= 0 to High(pModel.Units) do
  begin
    var Key:= PathKey(pModel.Units[U].Path);
    if pByName then
      Key:= ExtractFileName(Key);
    if not Result.TryAdd(Key, U) then
      Result[Key]:= EXPLORER_NONE;
  end;
end;

procedure AddCoverage(var pModel: TExplorerModel; const pDbPath: string);
begin
  var Data: TCoverageData;
  if not LoadCoverageSidecar(pDbPath, Data) then
    Exit;
  var Rows: TArray<TMetricRow>;
  SetLength(Rows, Length(pModel.Code));
  for var I:= 0 to High(Rows) do
  begin
    var Owner:= pModel.Units[pModel.Code[I].UnitIndex];
    Rows[I]:= Default(TMetricRow);
    Rows[I].FilePath:= Owner.Path;
    Rows[I].Name:= Owner.Name + '.' + (if pModel.Code[I].ClassIndex = EXPLORER_NONE then ''
      else Owner.Classes[pModel.Code[I].ClassIndex].Name + '.') + pModel.Code[I].Name;
  end;
  var Match:= MatchCoverage(Rows, [], Data);
  for var I:= 0 to High(Match.Routines) do
    if Match.Routines[I].HasData then
    begin
      var U:= pModel.Code[I].UnitIndex;
      Inc(pModel.Units[U].Measures.CoverLines, Match.Routines[I].Total);
      Inc(pModel.Units[U].Measures.CoveredLines, Match.Routines[I].Covered);
    end;
  pModel.HasCoverage:= True;
end;

{ the document as an array; the caller frees it }
function ReadFindings(const pFile: string): TJSONArray;
begin
  if not FileExists(pFile) then
    raise EExplorerOverlay.Create('no findings file at ' + pFile);
  var Doc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile, TEncoding.UTF8));
  if Doc is TJSONArray then
    Exit(TJSONArray(Doc));
  Doc.Free;
  raise EExplorerOverlay.Create(pFile + ' holds no findings; write it with: drag-lint lint-all --db <project.sqlite> --json --output <file.json>');
end;

function AddFindings(var pModel: TExplorerModel; const pFile: string): Integer;
begin
  Result:= 0;
  var ByPath: TNames:= nil;
  var ByName: TNames:= nil;
  var Doc:= ReadFindings(pFile);
  try
    ByPath:= UnitsBy(pModel, False);
    ByName:= UnitsBy(pModel, True);
    for var Item in Doc do
    begin
      var Rule, Path: string;
      if not Item.TryGetValue<string>('rule', Rule) or not Item.TryGetValue<string>('file_path', Path) then
        raise EExplorerOverlay.Create(pFile + ' holds an entry without rule and file_path');
      if IsNoticeRule(Rule) then { 2.4 META24: the one registry; a run notice is no finding of the unit }
        Continue;
      var U: Integer;
      if not ByPath.TryGetValue(PathKey(Path), U) and not ByName.TryGetValue(ExtractFileName(PathKey(Path)), U) then
        U:= EXPLORER_NONE;
      if U = EXPLORER_NONE then
        Inc(Result)
      else
        Inc(pModel.Units[U].Measures.Findings);
    end;
  finally
    ByName.Free;
    ByPath.Free;
    Doc.Free;
  end;
  pModel.HasFindings:= True;
end;

procedure AddChanges(var pModel: TExplorerModel; const pSince: string);
begin
  var Copy: TVcsWorkingCopy;
  var Refusal: string;
  var Commits: TArray<TVcsCommit>;
  if not FindWorkingCopy(ExtractFileDir(pModel.Units[0].Path), Copy, Refusal) or not ReadCommitLog(Copy, pSince, Commits, Refusal) then
    raise EExplorerOverlay.Create('cannot count changes: ' + Refusal);
  var ByPath:= UnitsBy(pModel, False);
  try
    for var Commit in Commits do
      if Length(Commit.Files) <= MECHANICAL_FILES then
        for var Touched in Commit.Files do
        begin
          var U: Integer;
          if (Touched.Status <> 'D') and ByPath.TryGetValue(PathKey(Touched.Path), U) then
            Inc(pModel.Units[U].Measures.Changes);
        end;
  finally
    ByPath.Free;
  end;
  pModel.ChangesSince:= pSince;
end;

procedure AddOwners(var pModel: TExplorerModel);
begin
  var Files: TArray<string>:= nil;
  for var U in pModel.Units do
    Files:= Files + [U.Path];
  var People: TDictionary<Integer, Boolean>:= nil;
  var History:= TKnowledgeHistory.Create(Files);
  try
    People:= TDictionary<Integer, Boolean>.Create;
    History.Load('');
    if History.Tools = '' then
      raise EExplorerOverlay.Create('cannot count authors: ' + string.Join('; ', History.Problems));
    for var U:= 0 to High(pModel.Units) do
    begin
      People.Clear;
      for var C in History.CommitsOf(U) do
        People.AddOrSetValue(C.Author, True);
      pModel.Units[U].Measures.Authors:= People.Count;
    end;
  finally
    People.Free;
    History.Free;
  end;
  pModel.HasOwners:= True;
end;

end.