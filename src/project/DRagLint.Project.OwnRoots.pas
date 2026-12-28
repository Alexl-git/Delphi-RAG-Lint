unit DRagLint.Project.OwnRoots;

/// <summary>One question, asked of a project rather than of an index: is this
/// source file part of the code this project OWNS?</summary>
/// <remarks>Exists because INDEXING scope and LINTING scope are different
/// questions. A project index is the compile closure, which correctly contains
/// vendored third-party source -- 768 of YADF's 1,072 findings were in
/// C:\Projects\DelphiAST, a parser YADF neither owns nor can fix. Lint was
/// inheriting the indexer's answer.
///
/// Ownership CANNOT be inferred here and must be declared. Measured against
/// every configured index: "under the project folder" and "under the VCS root"
/// both drop 295 of ORM3-Micronite2027's own business objects, because
/// Mercurial repositories on this machine are per-folder (CLIENT, SERVER,
/// COMMON and OBJECTS are four repositories of one codebase); and "a different
/// repository means third-party" additionally counts PDFlibPas, which has no
/// repository at all, as ours.
///
/// Deliberately standalone, for the reason DRagLint.Storage.FileMembership
/// gives: the LSP and the IDE plugin need this one answer and must not drag in
/// the lint configuration machinery to get it.
///
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

type
  /// <summary>The directory roots whose files a lint run treats as the project's
  /// own code, plus the answer to "is this file one of them?".</summary>
  /// <remarks>
  /// Value type; copy freely. Immutable after Load. Thread-safe to
  /// share for reading.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Lint.OwnFilter.pas) ?, [drag-lint]declaration (DRagLint.Project.OwnRoots.pas) ?, [drag-lint]declaration (DRagLint.Query.DocCoverage.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ExtractInterface.pas) ?, [drag-lint]declaration (DRagLint.Refactor.NarrowParam.pas) ?, [drag-lint]declaration (DRagLint.Refactor.RedundantCast.pas) ?, [drag-lint]declaration (DRagLint.Report.CodeLists.pas) ?, [drag-lint]DRagLint.CLI.CodeList.ReadAnswer (DRagLint.CLI.CodeList.pas), [drag-lint]DRagLint.CLI.CycleFix.MechanisabilityGate (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ResolveSelection (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunAllSelected (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.RunCycleFixGroups (DRagLint.CLI.CycleFix.pas) ?,
  /// [drag-lint]DRagLint.CLI.CycleFix.RunHubSurfaceFix (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.DocCoverage.Measure (DRagLint.CLI.DocCoverage.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.ExtractSuperclass.Judge (DRagLint.CLI.ExtractSuperclass.pas), [drag-lint]DRagLint.CLI.FormCheck.OptionsOf (DRagLint.CLI.FormCheck.pas), [drag-lint]DRagLint.CLI.FormProject.TFormProject.OwnFiles (DRagLint.CLI.FormProject.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.WriteReconcileSuggestedFixes (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildSkippedThirdPartyLines (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.GroupKeyFor (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.OwnRootsDefaultNote (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.UnitNotInLibraryFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OldPrograms.LoneProgramNote (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.ScopeOldProgram (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ChangeSignatureRequestOf (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestOwnRoots (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.SelfTestOwnRootsExclude (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.Support.ReconcileSuggestedFix (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.Doc.Batch.FilterToOwnRoots (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentUnit (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Project.OwnRoots.TOwnRoots.Load (DRagLint.Project.OwnRoots.pas), [drag-lint]DRagLint.Query.DocCoverage.DocSurface (DRagLint.Query.DocCoverage.pas) ?,
  /// [drag-lint]DRagLint.Query.DocCoverage.TOwnFiles.Create (DRagLint.Query.DocCoverage.pas) ?, [drag-lint]DRagLint.Refactor.ExtractInterface.TIfacePlanner.Create (DRagLint.Refactor.ExtractInterface.pas), [drag-lint]DRagLint.Refactor.LazyInit.PlanSection (DRagLint.Refactor.LazyInit.pas) ?, [drag-lint]DRagLint.Refactor.LazyInit.RunLazyInit (DRagLint.Refactor.LazyInit.pas), [drag-lint]DRagLint.Refactor.NarrowParam.TNarrowPlanner.Create (DRagLint.Refactor.NarrowParam.pas), [drag-lint]DRagLint.Refactor.RedundantCast.TCastPlanner.Create (DRagLint.Refactor.RedundantCast.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CodeList, [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.DocCoverage, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.ExtractSuperclass, [drag-lint]DRagLint.CLI.FormCheck, [drag-lint]DRagLint.CLI.FormProject, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OldPrograms, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Lint.OwnFilter, [drag-lint]DRagLint.Project.OwnRoots, [drag-lint]DRagLint.Query.DocCoverage, [drag-lint]DRagLint.Refactor.ExtractInterface, [drag-lint]DRagLint.Refactor.LazyInit, [drag-lint]DRagLint.Refactor.NarrowParam, [drag-lint]DRagLint.Refactor.RedundantCast, [drag-lint]DRagLint.Report.CodeLists</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOwnRoots = record
  strict private
    FRoots   : TArray<string>;
    FExcludes: TArray<string>;
    FAnchor  : string        ;
    FDeclared: Boolean       ;
    FError   : string        ;
    FActive  : Boolean       ;
  public
    /// <summary>Reads &lt;AAnchorDir&gt;\_D-RAG\drag-lint-project.json and resolves
    /// its "ownRoots", or falls back to the anchor directory itself.</summary>
    /// <param name="AAnchorDir">The project file's folder. Pass '' when no anchor
    /// could be determined; the result then treats EVERY file as ours, so an
    /// unanchored run behaves exactly as it did before this unit existed.</param>
    /// <returns>A populated record. Check Error before use: a non-empty Error
    /// means the declaration was present but unusable and the caller must refuse
    /// to lint rather than silently scope to something unintended.</returns>
    /// <remarks>
    /// An entry may be absolute or relative to AAnchorDir; a relative
    /// entry keeps a declaration portable ("[..]" from ORM3\CLIENT). A missing,
    /// unreadable or malformed file is NOT an error -- it defaults. An explicit
    /// empty "ownRoots": [] IS an error, because scoping to nothing would report
    /// a clean project, the same reasoning as the empty --project refusal.
    /// An optional "excludeRoots" array (same path rules) carves folders out
    /// of the own roots, declared or defaulted; IsOurs answers False under one
    /// however an own root nests. A non-array "excludeRoots", or one covering
    /// every own root, is an Error for the same reason.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CodeList.ReadAnswer (DRagLint.CLI.CodeList.pas), DRagLint.CLI.CycleFix.ResolveSelection (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.DocCoverage.Measure (DRagLint.CLI.DocCoverage.pas), DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.ExtractSuperclass.Judge (DRagLint.CLI.ExtractSuperclass.pas) (+14 more)</para>
    /// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadSettings, DRagLint.Core.JsonFile.SettledFileExists, DRagLint.Project.OwnRoots.AllUnder, DRagLint.Project.OwnRoots.NormalizeDir, DRagLint.Project.OwnRoots.ResolveEntries, System.JSON.TJSONArray.GetCount, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, TJSONArray, TJSONObject</para>
    /// <para>Returns: Default(TOwnRoots)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 76 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadSettings"/>
    /// <seealso cref="DRagLint.Core.JsonFile.SettledFileExists"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.AllUnder"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.NormalizeDir"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.ResolveEntries"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Load(const AAnchorDir: string): TOwnRoots; static;
    /// <summary>True when AFilePath sits under one of the roots and under none
    /// of the ExcludeRoots.</summary>
    /// <param name="AFilePath">Absolute or relative source path.</param>
    /// <returns>True for our code; always True when the record is inactive
    /// (no anchor).</returns>
    /// <remarks>
    /// Path comparison mirrors
    /// DRagLint.Storage.FileMembership.NormalizeForLookup: forward slashes
    /// folded to backslashes, compared case-insensitively.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CycleFix.MechanisabilityGate (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.ExtractSuperclass.Judge (DRagLint.CLI.ExtractSuperclass.pas), DRagLint.CLI.FormCheck.OptionsOf (DRagLint.CLI.FormCheck.pas), DRagLint.CLI.FormProject.TFormProject.OwnFiles (DRagLint.CLI.FormProject.pas) (+15 more)</para>
    /// <para>Calls: DRagLint.Project.OwnRoots.UnderAny, System.StrUtils.StartsText, System.SysUtils.ExpandFileName, System.SysUtils.StringReplace</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: FActive, FExcludes, FRoots</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Project.OwnRoots.UnderAny"/>
    /// <seealso cref="System.StrUtils.StartsText"/>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.TOwnRoots.AddRoots"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsOurs(const AFilePath: string): Boolean;
    /// <summary>Makes more folders the project's own for this run (lint-all --own-root).</summary>
    /// <param name="ADirs">Folders, absolute or relative to the current directory; an empty name is skipped.</param>
    /// <remarks>Added beside the declared or defaulted roots; an excludeRoots entry still wins. Does nothing
    /// without an anchor, where every file is ours anyway.</remarks>
    procedure AddRoots(const ADirs: TArray<string>);
    /// <summary>Resolved roots, each with a trailing path delimiter.</summary>
    property Roots: TArray<string> read FRoots;
    /// <summary>The project folder this was loaded for.</summary>
    property Anchor: string read FAnchor;
    /// <summary>True when a drag-lint-project.json supplied the roots; False
    /// when they were defaulted to the anchor.</summary>
    property Declared: Boolean read FDeclared;
    /// <summary>Resolved "excludeRoots", each with a trailing path delimiter;
    /// empty when none were declared.</summary>
    property ExcludeRoots: TArray<string> read FExcludes;
    /// <summary>Non-empty when the declaration was present but unusable.</summary>
    property Error: string read FError;
    /// <summary>False when there is no anchor and IsOurs always answers True.</summary>
    property Active: Boolean read FActive;
  end;

/// <summary>The project folder for an index that lives in a _D-RAG home.</summary>
/// <param name="ADbPath">Path to a .sqlite index.</param>
/// <returns>The parent of the _D-RAG folder, without a trailing delimiter, or
/// '' when the DB is not inside one.</returns>
/// <remarks>
/// This is why the index moved next to its project: the anchor is a
/// property of the path, so no manifest lookup and no CWD-sensitive config
/// discovery is needed to find a project's declaration.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CodeList.ReadAnswer (DRagLint.CLI.CodeList.pas), DRagLint.CLI.DocCoverage.Measure (DRagLint.CLI.DocCoverage.pas), DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.FormCheck.OptionsOf (DRagLint.CLI.FormCheck.pas) (+13 more)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2, System.SysUtils.StringReplace</para>
/// <para>Returns: ''; ExtractFileDir(Dir)</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileDir"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AnchorDirForDb(const ADbPath: string): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { SettledFileExists }
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.Model
  ;

function NormalizeDir(const APath: string): string;
begin
  Result:= '';
  if APath = '' then Exit;
  Result:= IncludeTrailingPathDelimiter(
             ExpandFileName(StringReplace(APath, '/', '\', [rfReplaceAll])));
end;

{ True when APath (a dir with trailing delimiter, or a file) lies under one of
  ADirs. Each entry of ADirs ends in a delimiter, so "vendor\" never matches
  "vendorX\". }
function UnderAny(const APath: string; const ADirs: TArray<string>): Boolean;
begin
  Result:= False;
  for var D: string in ADirs do
    if (D <> '') and StartsText(D, APath) then Exit(True);
end;

{ True when every one of APaths lies under one of ADirs. }
function AllUnder(const APaths, ADirs: TArray<string>): Boolean;
begin
  Result:= True;
  for var P: string in APaths do
    if not UnderAny(P, ADirs) then Exit(False);
end;

{ The non-blank entries of AArr, each made absolute against AAnchor when
  relative and normalised to a directory with a trailing delimiter. }
function ResolveEntries(const AArr: TJSONArray; const AAnchor: string): TArray<string>;
begin
  Result:= nil;
  for var V: TJSONValue in AArr do
  begin
    var Entry: string:= Trim(V.Value);
    if Entry = '' then Continue;
    if TPath.IsRelativePath(Entry) then Entry:= TPath.Combine(AAnchor, Entry);
    Result:= Result + [NormalizeDir(Entry)];
  end;
end;

function AnchorDirForDb(const ADbPath: string): string;
var
  Dir: string;
begin
  Result:= '';
  if ADbPath = '' then Exit;
  Dir:= ExtractFileDir(ExpandFileName(StringReplace(ADbPath, '/', '\', [rfReplaceAll])));
  if not SameText(ExtractFileName(Dir), DRAG_HOME_DIR) then Exit;
  Result:= ExtractFileDir(Dir);
end;

class function TOwnRoots.Load(const AAnchorDir: string): TOwnRoots;
var
  CfgPath: string     ;
  JVal   : TJSONValue ;
  Root   : TJSONObject;
  Arr    : TJSONArray ;
  V      : TJSONValue ;
begin
  Result         := Default(TOwnRoots);
  Result.FActive := AAnchorDir <> '';
  if not Result.FActive then Exit;

  Result.FAnchor:= ExcludeTrailingPathDelimiter(ExpandFileName(AAnchorDir));
  CfgPath       := TPath.Combine(TPath.Combine(Result.FAnchor, DRAG_HOME_DIR), 'drag-lint-project.json');

  if SettledFileExists(CfgPath) then
  try
    { Parse into the base TJSONValue FIRST and free it in a finally that covers
      every exit from this block. The earlier `... as TJSONObject` cast raised
      EInvalidCast (on a root that parses but is not an object, e.g. `["a"]`)
      BEFORE the assignment to Root completed -- the parsed value was still
      live but never reachable to free, so it leaked on every malformed file.
      This unit serves the LSP, a long-running process that reloads this file
      repeatedly, so that leak was not academic. }
    JVal:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(CfgPath));
    try
      if JVal is TJSONObject then
      begin
        Root:= TJSONObject(JVal);
        if Root.GetValue('ownRoots') is TJSONArray then
        begin
          Arr:= Root.GetValue('ownRoots') as TJSONArray;
          if Arr.Count = 0 then
          begin
            Result.FError:= Format('%s declares an empty "ownRoots". Remove the key to ' +
              'default to the project folder, or list the roots -- scoping to nothing ' +
              'would report a clean project.', [CfgPath]);
            Exit;
          end;
          Result.FRoots   := ResolveEntries(Arr, Result.FAnchor);
          Result.FDeclared:= Length(Result.FRoots) > 0;
        end;
        { T-01: "excludeRoots" carves a vendored subfolder out of an owned
          root. Present-but-not-an-array is an Error, not a default: ignoring
          it would silently lint the code the author asked to skip. }
        V:= Root.GetValue('excludeRoots');
        if (V <> nil) and (V is not TJSONArray) then
        begin
          Result.FError:= Format('%s: "excludeRoots" must be an array of folders, ' +
            'e.g. ["vendor"].', [CfgPath]);
          Exit;
        end;
        if V is TJSONArray then Result.FExcludes:= ResolveEntries(TJSONArray(V), Result.FAnchor);
      end;
    finally
      JVal.Free;
    end;
  except
    { A malformed declaration defaults rather than throws: the fallback is the
      project's own folder, which is never WRONG, only narrow. The parse
      failure itself is swallowed HERE -- E.Message is not captured onto this
      record anywhere, so from TOwnRoots' properties alone a malformed
      drag-lint-project.json is indistinguishable from no declaration at all;
      Declared = False is the only signal this record gives. A caller that
      needs to report WHY defaulting happened must re-read/re-parse the file
      itself. }
    on E: Exception do Result.FDeclared:= False;
  end;

  if not Result.FDeclared then Result.FRoots:= [NormalizeDir(Result.FAnchor)];

  { Excluding every own root would scope to nothing -- the same "clean
    project" lie the empty-ownRoots Error refuses. }
  if (Length(Result.FExcludes) > 0) and AllUnder(Result.FRoots, Result.FExcludes) then
    Result.FError:= Format('%s: "excludeRoots" covers every own root, so nothing ' +
      'would be linted. Narrow "excludeRoots" or widen "ownRoots".', [CfgPath]);
end;

function TOwnRoots.IsOurs(const AFilePath: string): Boolean;
var
  P: string;
  R: string;
begin
  Result:= True;
  if not FActive then Exit;
  if AFilePath = '' then Exit;
  P:= ExpandFileName(StringReplace(AFilePath, '/', '\', [rfReplaceAll]));
  { An exclusion wins over every own root, however nested. }
  if UnderAny(P, FExcludes) then Exit(False);
  for R in FRoots do
    if (R <> '') and StartsText(R, P) then Exit(True);
  Result:= False;
end;

procedure TOwnRoots.AddRoots(const ADirs: TArray<string>);
begin
  if not FActive then Exit;
  for var D: string in ADirs do
    if Trim(D) <> '' then FRoots:= FRoots + [NormalizeDir(Trim(D))];
end;

end.
