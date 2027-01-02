unit DRagLint.Lint.GeneratedCode;

// v162 ORMGEN5.2 D4 (owner ruling 2026-12-01): code the ORM generator writes (gen-orm / gen-dataservice /
// update-orm) is long and branchy by construction -- the size and complexity rules measured 141 findings on 592
// generated units that nobody can act on. ONE helper, used at the one place the findings are filtered
// (FinalizeAndOutput).
// REVFIX-162A S4: update-orm keeps its DB-RAD regions INSIDE hand-extended units, so a unit-wide exemption silenced
// every hand method of such a unit. The METHOD-level rules are now dropped only on a line inside a DB-RAD region;
// the UNIT-level rules (god-class, unit-too-large) stay per unit. The per-file cache is keyed on the file age and
// guarded by a lock (serve / LSP lint many runs in one process).
// 2.20 FALSE320: a copy inside a unit whose heading names a generator and forbids editing is the generator's (736 of 1455
// duplicate-code findings over 22 code bases, nearly all in the containers of JCL and the JvEx units); only duplicate-code asks for it.
interface


/// <summary>True when the text holds the generator header marker: a DB-RAD region start line
/// (REGION 'DB-RAD &lt;id&gt; hash=&lt;16 hex&gt;' in a compiler-directive brace), which gen-orm / gen-dataservice / update-orm write and keep.</summary>
/// <param name="pText">Source text.</param>
/// <returns>True when the marker is present.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.GeneratedCode.EntryOf (DRagLint.Lint.GeneratedCode.pas)</para>
/// <para>Calls: Copy, Pos, System.StrUtils.PosEx, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: True; False</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasGeneratorMarker(const pText: string): Boolean;



/// <summary>True when a finding must be dropped as generated code.</summary>
/// <param name="pRuleId">Rule id of the finding.</param>
/// <param name="pFileName">File the finding is reported in.</param>
/// <param name="pLine">1-based line of the finding.</param>
/// <returns>True = drop. god-class / unit-too-large / high-response: the file is marked. cyclomatic-complexity,
/// cognitive-complexity, method-too-long, duplicate-code: pLine lies inside a DB-RAD region. A file of the older
/// generator (a DB-RAD region start with no hash): god-class, unit-too-large, high-response and duplicate-code drop
/// unit-wide, every other rule is kept. duplicate-code also drops on the header line of a routine that encloses a DB-RAD
/// region: the generator writes that routine around the region, so every unit has it. Any other rule: False.</returns>
/// <remarks>
/// Thread-safe: the per-file cache (marker + region lines) is locked and keyed on the file age, so an edited file is re-read.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.GeneratedCode.EntryOf, DRagLint.Lint.GeneratedCode.IsGeneratedSizeRule, System.Math.InRange/3, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
/// <para>Returns: False; MatchText(pRuleId, LEGACY_UNIT_RULES); True; InRange(pLine, 1, High(E.Rows)) and (E.Rows[pLine] or (SameText(pRuleId, 'duplicate-code') and E.Shells[pLine]))</para>
/// <seealso cref="DRagLint.Lint.GeneratedCode.EntryOf"/>
/// <seealso cref="DRagLint.Lint.GeneratedCode.IsGeneratedSizeRule"/>
/// <seealso cref="System.Math.InRange"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DropForGeneratedCode(const pRuleId, pFileName: string; pLine: Integer): Boolean;

/// <summary>Whether the heading of a unit says that a tool wrote it and forbids editing.</summary>
/// <param name="ALines">The source, by line.</param>
/// <returns>True when a comment before the first section names a generator and says do not edit / do not modify.</returns>
function IsGeneratedUnitHeader(const ALines: TArray<string>): Boolean;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.StrUtils, System.Math, System.SyncObjs, System.RegularExpressions, DRagLint.Core.NameRegEx, System.Generics.Collections;

const
  DUPLICATE_RULE = 'duplicate-code';
  SIZE_RULES: array[0..8] of string = ('too-many-bool-fields', 'cyclomatic-complexity', 'cognitive-complexity', 'god-class', DUPLICATE_RULE,
    'unit-too-large', 'method-too-long', 'class-too-large', 'high-response');
  UNIT_RULES: array[0..3] of string = ('too-many-bool-fields', 'god-class', 'unit-too-large', 'high-response');
  { NOISEFIX-167: a unit of the OLDER DB-RAD generator carries REGION 'DB-RAD <id>' start lines with no
    hash (object, client and server units of a generated ORM); their regions are mostly empty
    placeholders, so the region-line test cannot see the template code. In such a unit these rules drop unit-wide
    (noise audit of such units: god-class 4/9, high-response 5/6, duplicate-code 7/8 of the FPs). }
  LEGACY_UNIT_RULES: array[0..4] of string = ('too-many-bool-fields', 'god-class', 'unit-too-large', 'high-response', DUPLICATE_RULE);
  REGION_MARK = '{$REGION ''DB-RAD ';
  HASH_MARK = ' hash=';
  HASH_WINDOW = 40;

type
  TGenEntry = record
    Age: TDateTime;
    Exists: Boolean;
    Marked: Boolean;
    HandsOff: Boolean; // 2.20 FALSE320: see IsGeneratedUnitHeader
    Legacy: Boolean; // NOISEFIX-167: a hash-less DB-RAD region start (older generator), only when not Marked
    Rows: TArray<Boolean>;
    Shells: TArray<Boolean>; // FPHARV27-A: per line, a routine header whose routine encloses a DB-RAD region
  end;

var
  GCache: TDictionary<string, TGenEntry>;
  GLock: TCriticalSection;

{ True for the size / complexity rules that skip generated code (SIZE_RULES). }
function IsGeneratedSizeRule(const pRuleId: string): Boolean;
begin
  Result:= MatchText(pRuleId, SIZE_RULES);
end;

function HasGeneratorMarker(const pText: string): Boolean;
var
  P: Integer;
begin
  P:= Pos(REGION_MARK, pText);
  while P > 0 do
  begin
    // the start line also names a hash; the end-region line has none
    if Copy(pText, P, HASH_WINDOW).Contains(HASH_MARK) then
      Exit(True);
    P:= PosEx(REGION_MARK, pText, P + 1);
  end;
  Result:= False;
end;

{ FPFIX25-10B: a unit its header declares GENERATED (featuregen's verb table, a generated registry): its literals are
  the generator's output table, maintained by regenerating, never by hand. The header is every line before the first
  `interface` / `implementation` / `uses` / `program` / `library` line (at most HEADER_MAX_LINES); it must name the
  generator ("generat...") AND forbid editing ("do not edit" / "do not modify"). Both, or the unit is hand-written. }
function IsGeneratedUnitHeader(const ALines: TArray<string>): Boolean;
const
  HEADER_MAX_LINES = 60; { 2.20 FALSE320: 30 before; a licence of 30 lines stands above the remark in the JvEx units }
  SECTION_WORDS: array[0..4] of string = ('interface', 'implementation', 'uses', 'program', 'library');
begin
  var NamesGenerator: Boolean:= False;
  var ForbidsEdit: Boolean:= False;
  for var I: Integer:= 0 to High(ALines) do
  begin
    if I >= HEADER_MAX_LINES then Break;
    var Ln: string:= ALines[I].Trim.ToLower;
    var Stop: Boolean:= False;
    for var W: string in SECTION_WORDS do
      if SameText(Ln, W) or Ln.StartsWith(W + ' ') then Stop:= True;
    if Stop then Break;
    NamesGenerator:= NamesGenerator or Ln.Contains('generat');
    ForbidsEdit:= ForbidsEdit or Ln.Contains('do not edit') or Ln.Contains('do not modify');
  end;
  Result:= NamesGenerator and ForbidsEdit;
end;

{ Per 1-based line of pText, True when the line lies inside a DB-RAD region (the region's own REGION / ENDREGION
  lines included). Index 0 is unused. Any other REGION nests; an ENDREGION closes the innermost open region --
  the same reading as Refactor.Unwith's GeneratedRegionRows for DB-RAD. }
function GeneratedRegionLines(const pText: string): TArray<Boolean>;
var
  Lines: TArray<string>;
  Stack: TList<Boolean>;
begin
  Lines:= pText.Split([#10]);
  SetLength(Result, Length(Lines) + 1);
  Stack:= TList<Boolean>.Create;
  try
    for var I:= 0 to High(Lines) do
    begin
      var S: string:= UpperCase(Trim(Lines[I])).Replace(' ', '');
      var Opens: Boolean:= S.StartsWith('{$REGION');
      if Opens then
        Stack.Add(S.StartsWith('{$REGION''DB-RAD'));
      Result[I + 1]:= Stack.Contains(True);
      if (not Opens) and S.StartsWith('{$ENDREGION') and (Stack.Count > 0) then
        Stack.Delete(Stack.Count - 1);
    end;
  finally
    Stack.Free;
  end;
end;

{ FPHARV27-A (2.7): per 1-based line of pText, True on the header of a routine whose lines, up to its `end;` at
  the left margin, touch a row of pRows. A clone that starts there is the generator's method, not the reader's: in one
  application all 785 duplicate-code findings after update-orm started at such a header. A routine without a region stays reported. }
function RoutineShells(const pText: string; const pRows: TArray<Boolean>): TArray<Boolean>;
const
  HEADER_PATTERN = '^(class\s+)?(function|procedure|constructor|destructor|operator)\s';
begin
  var Lines: TArray<string>:= pText.Split([#10]);
  SetLength(Result, Length(Lines) + 1);
  var Opens: TRegEx:= TRegEx.Create(HEADER_PATTERN, [roIgnoreCase]);
  var Closes: TRegEx:= TRegEx.Create('^(implementation|initialization|finalization|type|end[;.])', [roIgnoreCase]);
  var Header: Integer:= 0;
  for var I: Integer:= 1 to Min(Length(Lines), High(pRows)) do
  begin
    if Opens.IsMatch(Lines[I - 1]) then Header:= I
    else if Closes.IsMatch(Lines[I - 1]) then Header:= 0;
    if pRows[I] and (Header > 0) and (Header < I) then Result[Header]:= True;
  end;
end;

{ The cache entry for pFileName, read again when the file age moved. Caller holds GLock. }
function EntryOf(const pFileName: string): TGenEntry;
begin
  var Age: TDateTime:= 0;
  var Exists: Boolean:= FileAge(pFileName, Age);
  if GCache.TryGetValue(pFileName, Result) and (Result.Exists = Exists) and (Result.Age = Age) then
    Exit;
  Result:= Default(TGenEntry);
  Result.Age:= Age;
  Result.Exists:= Exists;
  if Exists then
  try
    var Text: string:= TSourcePage.ByteText(TSourceFile.ReadAllBytes(pFileName));
    Result.Marked:= HasGeneratorMarker(Text);
    Result.HandsOff:= IsGeneratedUnitHeader(Text.Split([#10]));
    if Result.Marked then
    begin
      Result.Rows:= GeneratedRegionLines(Text);
      Result.Shells:= RoutineShells(Text, Result.Rows);
    end
    else
      Result.Legacy:= ContainsText(Text, REGION_MARK);
  except
    on Exception do
      Result.Marked:= False;
  end;
  GCache.AddOrSetValue(pFileName, Result);
end;


function DropForGeneratedCode(const pRuleId, pFileName: string; pLine: Integer): Boolean;
begin
  if (pFileName = '') or not IsGeneratedSizeRule(pRuleId) then
    Exit(False);
  GLock.Enter;
  try
    var E: TGenEntry:= EntryOf(pFileName);
    if E.HandsOff and SameText(pRuleId, DUPLICATE_RULE) then
      Exit(True);
    if E.Legacy then
      Exit(MatchText(pRuleId, LEGACY_UNIT_RULES));
    if not E.Marked then
      Exit(False);
    if MatchText(pRuleId, UNIT_RULES) then
      Exit(True);
    Result:= InRange(pLine, 1, High(E.Rows)) and (E.Rows[pLine] or (SameText(pRuleId, DUPLICATE_RULE) and E.Shells[pLine]));
  finally
    GLock.Leave;
  end;
end;

initialization
  GCache:= TDictionary<string, TGenEntry>.Create;
  GLock:= TCriticalSection.Create;

finalization
  GCache.Free;
  GLock.Free;

end.
