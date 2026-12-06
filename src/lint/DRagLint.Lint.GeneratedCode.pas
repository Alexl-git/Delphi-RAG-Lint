unit DRagLint.Lint.GeneratedCode;

// v162 ORMGEN5.2 D4 (owner ruling 2026-12-01): code the ORM generator writes (gen-orm / gen-dataservice /
// update-orm) is long and branchy by construction -- the size and complexity rules measured 141 findings on 592
// generated units that nobody can act on. ONE helper, used at the one place the findings are filtered
// (FinalizeAndOutput).
// REVFIX-162A S4: update-orm keeps its DB-RAD regions INSIDE hand-extended units, so a unit-wide exemption silenced
// every hand method of such a unit. The METHOD-level rules are now dropped only on a line inside a DB-RAD region;
// the UNIT-level rules (god-class, unit-too-large) stay per unit. The per-file cache is keyed on the file age and
// guarded by a lock (serve / LSP lint many runs in one process).
interface


/// <summary>True when the text holds the generator header marker: a DB-RAD region start line
/// (REGION 'DB-RAD &lt;id&gt; hash=&lt;16 hex&gt;' in a compiler-directive brace), which gen-orm / gen-dataservice / update-orm write and keep.</summary>
/// <param name="pText">Source text.</param>
/// <returns>True when the marker is present.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.GeneratedCode.EntryOf (DRagLint.Lint.GeneratedCode.pas)</para>
/// <para>Calls: Copy, Pos, PosEx</para>
/// <para>Returns: True; False</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasGeneratorMarker(const pText: string): Boolean; // dl:ok unused-public-symbol@52d7 -- public for tests\fieldrepo\OrmGenTests.dpr GC1/GC2



/// <summary>True when a finding must be dropped as generated code.</summary>
/// <param name="pRuleId">Rule id of the finding.</param>
/// <param name="pFileName">File the finding is reported in.</param>
/// <param name="pLine">1-based line of the finding.</param>
/// <returns>True = drop. god-class / unit-too-large: the file is marked. cyclomatic-complexity,
/// cognitive-complexity, method-too-long, duplicate-code: pLine lies inside a DB-RAD region. Any other rule: False.</returns>
/// <remarks>
/// Thread-safe: the per-file cache (marker + region lines) is locked and keyed on the file age, so an edited file is re-read.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Lint.GeneratedCode.EntryOf, DRagLint.Lint.GeneratedCode.IsGeneratedSizeRule, InRange, MatchText</para>
/// <para>Returns: False; True; InRange(pLine, 1, High(E.Rows)) and E.Rows[pLine]</para>
/// <seealso cref="DRagLint.Lint.GeneratedCode.EntryOf"/>
/// <seealso cref="DRagLint.Lint.GeneratedCode.IsGeneratedSizeRule"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DropForGeneratedCode(const pRuleId, pFileName: string; pLine: Integer): Boolean;

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.Math, System.SyncObjs, System.Generics.Collections;

const
  SIZE_RULES: array[0..6] of string = ('cyclomatic-complexity', 'cognitive-complexity', 'god-class', 'duplicate-code',
    'unit-too-large', 'method-too-long', 'class-too-large');
  UNIT_RULES: array[0..1] of string = ('god-class', 'unit-too-large');
  REGION_MARK = '{$REGION ''DB-RAD ';
  HASH_MARK = ' hash=';
  HASH_WINDOW = 40;

type
  TGenEntry = record
    Age: TDateTime;
    Exists: Boolean;
    Marked: Boolean;
    Rows: TArray<Boolean>;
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

{ The cache entry for pFileName, read again when the file age moved. Caller holds GLock. }
function EntryOf(const pFileName: string): TGenEntry;
begin
  var Age: TDateTime:= 0;
  var Exists: Boolean:= FileAge(pFileName, Age);
  if GCache.TryGetValue(pFileName, Result) and (Result.Exists = Exists) and (Result.Age = Age) then  // dl:ok float-equality-comparison@124f -- the SAME file stamp is the cache key: any change, however small, must re-read
    Exit;
  Result:= Default(TGenEntry);
  Result.Age:= Age;
  Result.Exists:= Exists;
  if Exists then
  try
    var Text: string:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pFileName));
    Result.Marked:= HasGeneratorMarker(Text);
    if Result.Marked then
      Result.Rows:= GeneratedRegionLines(Text);
  except  // dl:ok try-except-swallowed@6e1e -- FAIL OPEN: an unreadable file is not generated, so its findings are kept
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
    if not E.Marked then
      Exit(False);
    if MatchText(pRuleId, UNIT_RULES) then
      Exit(True);
    Result:= InRange(pLine, 1, High(E.Rows)) and E.Rows[pLine];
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
