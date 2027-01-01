unit DRagLint.V151.DS;

{ Wave v151 lane DS -- dataset rules (edit without post, select star, loop without next, transaction without rollback).
  Scaffold created EMPTY by lane FRAME; lane DS owns this unit, its
  DRagLint.V151.DS.Support helpers and DRagLint.Fix.V151.DS. Called only by
  DRagLint.V151.Dispatch. How-to: C:\TEMP\claude\lanes\v151\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v151 lane DS; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151DSRules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Host, DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Host"/>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V151.DS.Support.DsCheckFile</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V151.DS.Support.DsCheckFile"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the .pas unit's sibling form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings (FilePath may be the .dfm); nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckProject"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the raw bytes of the .pas and of its sibling .dfm, before any decoding.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check, lint-all only, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.DS.TV151DSRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.V151.DS.Support;

const
  { a caller of a caller ... of the routine that starts the transaction }
  MAX_CALLERS_UP = 4;
  ROLLS_BACK = '\b(?:except|finally)\b.*?\brollback\w*\s*[;(]';

{ True when the routine is called and every way up to MAX_CALLERS_UP callers meets one that rolls back in an except or finally part. }
function RolledBackAbove(const AStore: ISymbolStore; ARoutine: Int64; ALevel: Integer): Boolean;
begin
  Result:= False;
  if (ALevel > MAX_CALLERS_UP) or (ARoutine <= 0) then Exit;
  var LRollsBack: TRegEx:= TRegEx.Create(ROLLS_BACK, [roIgnoreCase, roSingleLine]);
  for var LId: Int64 in AStore.CallerRoutinesOf(ARoutine) do
  begin
    if LId = ARoutine then Continue;
    var LCaller: TSymbol:= AStore.GetSymbolById(LId);
    if LCaller.ImplStartLine <= 0 then Exit(False);
    var LLines: TArray<string>:= TSourceFile.ReadAllText(AStore.GetFilePath(if LCaller.ImplFileId > 0 then LCaller.ImplFileId else LCaller.FileId)).Split([#10]);
    var LBody: string:= string.Join(#10, Copy(LLines, LCaller.ImplStartLine - 1, LCaller.ImplEndLine - LCaller.ImplStartLine + 1));
    Result:= LRollsBack.IsMatch(LBody) or RolledBackAbove(AStore, LId, ALevel + 1);
    if not Result then Exit;
  end;
end;

class procedure TV151DSRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule('dataset-edit-without-post', 'bug-patterns', 'warning', 'Dataset Edit/Append/Insert whose record is changed but never posted or cancelled',
    True));  // ON (v152 DEFAULTS C5: re-measure clean after the v1511 T04 cross-routine Post fix, 0 hits on CLIENT / SERVER / YADF / Loader)
  ADecls.Add(V151Host('loop-condition-invariant'));
  ADecls.Add(V151Rule('transaction-without-rollback', 'bug-patterns', 'warning', 'Transaction is started and committed but never rolled back'));
end;

class function TV151DSRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= DsCheckFile(ACtx.Path,
    function(AId: string): Boolean
    begin
      Result:= ACtx.Wants(AId);
    end,
    function(ALine: Integer): Boolean
    begin
      Result:= (ACtx.Store <> nil) and (ACtx.FileId > 0)
        and RolledBackAbove(ACtx.Store, ACtx.Store.FindEnclosingRoutineByImpl(ACtx.FileId, ALine).Id, 1);
    end);
end;

class function TV151DSRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@f4f7 -- REVIEWED 2026-11-13 v151 DS: signature fixed by the dispatcher; this entry point has nothing to check in this lane
begin
  Result:= nil;
end;

class function TV151DSRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@f450 -- REVIEWED 2026-11-13 v151 DS: signature fixed by the dispatcher; this entry point has nothing to check in this lane
begin
  Result:= nil;
end;

class function TV151DSRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@da23 -- REVIEWED 2026-11-13 v151 DS: signature fixed by the dispatcher; this entry point has nothing to check in this lane
begin
  Result:= nil;
end;

end.
