unit DRagLint.Query.Regions;

{ drag-lint 1.56 -- lane IDX-U: the $REGION / $ENDREGION directive pairs of a unit, each with an id and a line span, for `outline`.
  Called from the routine DoOutline of DRagLint.CLI (lane IDX-U).
  Reads the SOURCE TEXT (the index does not store directives), so it needs no schema or extractor change. }

interface

uses
  DRagLint.Core.Model;

type
  /// <summary>One {$REGION 'id'} ... {$ENDREGION} pair.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Query.Regions.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoOutline (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.Query.Regions.EnclosingRoutine (DRagLint.Query.Regions.pas), [drag-lint]DRagLint.Query.Regions.FindRegions (DRagLint.Query.Regions.pas), [drag-lint]DRagLint.Query.Regions.FindRegionsInFile (DRagLint.Query.Regions.pas), [drag-lint]DRagLint.Query.Regions.SymbolsInRegion (DRagLint.Query.Regions.pas), [drag-lint]DRagLint.Site.GuideLinks.RegionText (DRagLint.Site.GuideLinks.pas) ?, [drag-lint]DRagLint.Site.GuideLinks.TGuideNames.TryRegion (DRagLint.Site.GuideLinks.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.FieldRepo.OrmAdopt, [drag-lint]DRagLint.Query.Regions, [drag-lint]DRagLint.Site.GuideLinks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRegionSpan = record
    /// <summary>The text of the quoted region id ('' for a bare {$REGION}).</summary>
    Id       : string ;
    /// <summary>1-based line of the {$REGION directive.</summary>
    StartLine: Integer;
    /// <summary>1-based line of the matching {$ENDREGION; 0 when it is missing.</summary>
    EndLine  : Integer;
    /// <summary>Nesting depth, 0 = outermost.</summary>
    Depth    : Integer;
  end;

/// <summary>Pairs the {$REGION} / {$ENDREGION} directives of a unit file on disk.</summary>
/// <param name="AFileName">Path of the unit; an unreadable or missing file gives no rows.</param>
/// <returns>One row per {$REGION} in the order the regions OPEN; a region never closed has EndLine 0; a stray
/// {$ENDREGION} is ignored. A directive on a // comment line is ignored.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoOutline (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas), DRagLint.Site.GuideLinks.TGuideNames.TryRegion (DRagLint.Site.GuideLinks.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, DRagLint.Query.Regions.FindRegions, System.SysUtils.Format/2, System.SysUtils.TEncoding.GetDefault, Writeln</para>
/// <para>Returns: nil; FindRegions(TSourceFile.ReadAllText(AFileName, TEncoding.Default))</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="DRagLint.Query.Regions.FindRegions"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TEncoding.GetDefault"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindRegionsInFile(const AFileName: string): TArray<TRegionSpan>;

type
  /// <summary>1.65 ORMQ165 (T13): one indexed symbol that lies inside a region.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Regions.pas), DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.Regions.SymbolsInRegion (DRagLint.Query.Regions.pas)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.Query.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRegionSymbol = record
    /// <summary>symbols.kind as text ('method', 'field', 'property', ...).</summary>
    Kind         : string ;
    /// <summary>symbols.qualified_name.</summary>
    QualifiedName: string ;
    /// <summary>The 1-based line that put the symbol in the region: its declaration line, or its
    /// implementation line when only the body lies inside.</summary>
    Line         : Integer;
    /// <summary>'decl' when the declaration line is inside the region, 'impl' when only the
    /// implementation (body) line is.</summary>
    Where        : string ;
  end;

/// <summary>The region KEY of a region id: the id without its `hash=...` words, so every
/// `DB-RAD 4 hash=...` marker of a unit family groups under `DB-RAD 4`.</summary>
/// <param name="AId">The quoted id of a {$REGION} directive (TRegionSpan.Id).</param>
/// <returns>The id with every space-separated word that starts with `hash=` (any case) removed and
/// the rest joined by single spaces; '' for ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.Regions.RegionIdMatches (DRagLint.Query.Regions.pas), DRagLint.Site.GuideLinks.TGuideNames.TryRegion (DRagLint.Site.GuideLinks.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Split/2, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.ToLower/0</para>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RegionKey(const AId: string): string;

/// <summary>Whether a region id passes a `--region` filter.</summary>
/// <param name="AId">The quoted id of the region.</param>
/// <param name="APattern">'' (every region passes); a mask with `*` / `?` matched against the whole
/// id, case-insensitive; or a plain text that passes when it equals the id or its RegionKey
/// (case-insensitive), so `DB-RAD 2` selects `DB-RAD 2 hash=bb22` but not `DB-RAD 21`.</param>
/// <returns>True when the region is selected.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.Query.Regions.RegionKey, MatchesMask, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: SameText(AId, APattern) or SameText(RegionKey(AId), RegionKey(APattern))</para>
/// <seealso cref="DRagLint.Query.Regions.RegionKey"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RegionIdMatches(const AId, APattern: string): Boolean;

/// <summary>Whether an indexed file passes the `query regions --file` filter.</summary>
/// <param name="APath">The stored (full) path of the file.</param>
/// <param name="AFilter">'' (every Pascal source passes: .pas / .dpr / .dpk / .inc); a mask with `*` / `?`
/// matched against the full path; or a path, which passes when it equals APath (after expansion) or is
/// its trailing part (`uFoo.pas`, `OBJECTS\uFoo.pas`); all case-insensitive.</param>
/// <returns>True when the file is selected.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.ScmFind.FilesOf (DRagLint.CLI.ScmFind.pas), DRagLint.CLI.ScmFind.FilesOfIndexes (DRagLint.CLI.ScmFind.pas)</para>
/// <para>Calls: MatchesMask, System.StrUtils.MatchText, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: SameText(P, ExpandFileName(F)) or SameText(P, F) or P.ToLower.EndsWith('\' + F.ToLower)</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RegionFileMatches(const APath, AFilter: string): Boolean;

/// <summary>The indexed symbols of one unit that lie inside one region.</summary>
/// <param name="ARegion">The region; EndLine 0 (never closed) runs to the end of the file.</param>
/// <param name="ASymbols">Every symbol the index holds for the unit (ISymbolStore.FindSymbolsByFile).</param>
/// <returns>One row per symbol whose declaration line, or failing that its implementation line, lies
/// in [StartLine, EndLine], ordered by that line. Locals, parameters and the unit /
/// program / package / initialization / finalization markers are left out: they are
/// not what a region generates.</returns>
/// <remarks>
/// Pure function. A symbol in a NESTED region is reported by every region that encloses it.
/// Region spans come from the file on disk and symbol lines from the index, so a file edited since
/// its last index can misplace symbols; callers warn on a newer file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.Core.Model.TSymbolKindHelper.ToText, System.Generics.Collections.TArray.Sort/2, System.Math.InRange/3, System.SysUtils.CompareText/2</para>
/// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.ToText"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.Math.InRange"/>
/// <seealso cref="System.SysUtils.CompareText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SymbolsInRegion(const ARegion: TRegionSpan; const ASymbols: TArray<TSymbol>): TArray<TRegionSymbol>;

/// <summary>The innermost routine whose BODY holds the whole region -- a DB-RAD region generated inside a
/// method (an Assign / Load body fragment) declares no symbol of its own, so this names its owner.</summary>
/// <param name="ARegion">The region; one never closed (EndLine 0) has no enclosing routine.</param>
/// <param name="ASymbols">Every symbol the index holds for the unit.</param>
/// <returns>The qualified name of the routine (procedure / function / method / constructor / destructor)
/// with ImplStartLine &lt; StartLine and ImplEndLine &gt; EndLine and the latest ImplStartLine; '' when none.</returns>
/// <remarks>
/// Pure function.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Returns: ''; S.QualifiedName</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnclosingRoutine(const ARegion: TRegionSpan; const ASymbols: TArray<TSymbol>): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
    System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Masks
  , System.Math
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  ;

function DirectiveArg(const ALine: string; const ATag: string; out AArg: string): Boolean;
begin
  AArg:= '';
  var At: Integer:= Pos('{$' + ATag, UpperCase(ALine));
  Result:= At > 0;
  if not Result then Exit;
  var After: Integer:= At + 2 + Length(ATag);
  { {$REGIONX is some other directive; the tag must end at a space or the closing brace }
  if (After <= Length(ALine)) and not CharInSet(ALine[After], [' ', '}', #9]) then Exit(False);
  var Close: Integer:= Pos('}', ALine, After);
  if Close = 0 then Close:= Length(ALine) + 1;
  AArg:= Trim(Copy(ALine, After, Close - After));
  if (Length(AArg) >= 2) and (AArg[1] = '''') and (AArg[Length(AArg)] = '''') then AArg:= Copy(AArg, 2, Length(AArg) - 2);
end;

/// <summary>Pairs the {$REGION} / {$ENDREGION} directives of one unit's source.</summary>
/// <param name="ASource">The unit text; any line-ending style.</param>
/// <returns>One row per {$REGION} in the order the regions OPEN; a region never closed has EndLine 0;
///  a stray {$ENDREGION} is ignored.</returns>
/// <remarks>Pure function. A directive on a // comment line is ignored. Not thread-shared state.</remarks>
function FindRegions(const ASource: string): TArray<TRegionSpan>;
begin
  Result:= nil;
  var Lines: TArray<string>:= ASource.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  var Open : TArray<Integer>:= nil; { indexes into Result of the regions still open }
  for var I: Integer:= 0 to High(Lines) do
  begin
    if TrimLeft(Lines[I]).StartsWith('//') then Continue;
    var Arg: string;
    if DirectiveArg(Lines[I], 'REGION', Arg) then
    begin
      var R: TRegionSpan;
      R.Id       := Arg;
      R.StartLine:= I + 1;
      R.EndLine  := 0;
      R.Depth    := Length(Open);
      Result:= Result + [R];
      Open  := Open + [High(Result)];
    end
    else if DirectiveArg(Lines[I], 'ENDREGION', Arg) and (Length(Open) > 0) then
    begin
      Result[Open[High(Open)]].EndLine:= I + 1;
      SetLength(Open, Length(Open) - 1);
    end;
  end;
end;

function FindRegionsInFile(const AFileName: string): TArray<TRegionSpan>;
begin
  Result:= nil;
  if not TFile.Exists(AFileName) then Exit;
  try
    Result:= FindRegions(TSourceFile.ReadAllText(AFileName, TSourcePage.Machine));
  except
    on E: Exception do
    begin
      { TAILS166-F N13: a locked / unreadable file (EFOpenError ...) is skipped with a warning; it must not end `query regions` }
      Writeln(ErrOutput, Format('WARNING: %s skipped (%s: %s)', [AFileName, E.ClassName, E.Message]));
      Result:= nil;
    end;
  end;
end;

function RegionKey(const AId: string): string;
begin
  Result:= '';
  for var W: string in AId.Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    if W.ToLower.StartsWith('hash=') then Continue;
    Result:= if Result = '' then W else Result + ' ' + W;
  end;
end;

function RegionIdMatches(const AId, APattern: string): Boolean;
begin
  if APattern = '' then Exit(True);
  if APattern.Contains('*') or APattern.Contains('?') then Exit(MatchesMask(AId, APattern));
  Result:= SameText(AId, APattern) or SameText(RegionKey(AId), RegionKey(APattern));
end;

function RegionFileMatches(const APath, AFilter: string): Boolean;
begin
  var P: string:= APath.Replace('/', '\');
  if AFilter = '' then Exit(MatchText(ExtractFileExt(P), ['.pas', '.dpr', '.dpk', '.inc']));
  var F: string:= AFilter.Replace('/', '\');
  if F.Contains('*') or F.Contains('?') then Exit(MatchesMask(P, F));
  Result:= SameText(P, ExpandFileName(F)) or SameText(P, F) or P.ToLower.EndsWith('\' + F.ToLower);
end;

function SymbolsInRegion(const ARegion: TRegionSpan; const ASymbols: TArray<TSymbol>): TArray<TRegionSymbol>;
begin
  Result:= nil;
  var Last: Integer:= if ARegion.EndLine > 0 then ARegion.EndLine else MaxInt;
  for var S: TSymbol in ASymbols do
  begin
    if S.Kind in [skLocalVar, skParam, skUnit, skProgram, skPackage, skInitialization, skFinalization] then Continue;
    var R: TRegionSymbol;
    R.Kind         := S.Kind.ToText;
    R.QualifiedName:= S.QualifiedName;
    if InRange(S.StartLine, ARegion.StartLine, Last) then
    begin
      R.Line := S.StartLine;
      R.Where:= 'decl';
    end
    else if InRange(S.ImplStartLine, ARegion.StartLine, Last) then
    begin
      R.Line := S.ImplStartLine;
      R.Where:= 'impl';
    end
    else Continue;
    Result:= Result + [R];
  end;
  TArray.Sort<TRegionSymbol>(Result, TComparer<TRegionSymbol>.Construct(
    function(const L, R: TRegionSymbol): Integer
    begin
      Result:= L.Line - R.Line;
      if Result = 0 then Result:= CompareText(L.QualifiedName, R.QualifiedName);
    end));
end;

function EnclosingRoutine(const ARegion: TRegionSpan; const ASymbols: TArray<TSymbol>): string;
begin
  Result:= '';
  if ARegion.EndLine <= 0 then Exit;
  var Best: Integer:= 0;
  for var S: TSymbol in ASymbols do
    if (S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor])
      and (S.ImplStartLine > 0) and (S.ImplStartLine < ARegion.StartLine) and (S.ImplEndLine > ARegion.EndLine)
      and (S.ImplStartLine > Best) then
    begin
      Best  := S.ImplStartLine;
      Result:= S.QualifiedName;
    end;
end;

end.
