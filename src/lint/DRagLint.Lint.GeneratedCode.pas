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

/// <summary>True for the size / complexity rules that skip generated code: cyclomatic-complexity,
/// cognitive-complexity, god-class, duplicate-code, unit-too-large, method-too-long.</summary>
/// <param name="pRuleId">Rule id of a finding.</param>
/// <returns>True when a finding of the rule can be dropped for generated code.</returns>
function IsGeneratedSizeRule(const pRuleId: string): Boolean;

/// <summary>True when the text holds the generator header marker: a DB-RAD region start line
/// (REGION 'DB-RAD &lt;id&gt; hash=&lt;16 hex&gt;' in a compiler-directive brace), which gen-orm / gen-dataservice / update-orm write and keep.</summary>
/// <param name="pText">Source text.</param>
/// <returns>True when the marker is present.</returns>
function HasGeneratorMarker(const pText: string): Boolean;

/// <summary>Per 1-based line of pText, True when the line lies inside a DB-RAD region (the region's own
/// REGION / ENDREGION lines included).</summary>
/// <param name="pText">Source text; lines split at LF.</param>
/// <returns>Index 0 is unused; Length = line count + 1.</returns>
/// <remarks>Any other REGION nests (its ENDREGION closes it, not the DB-RAD one); an ENDREGION closes the
/// innermost open region. Same reading as Refactor.Unwith's GeneratedRegionRows for DB-RAD.</remarks>
function GeneratedRegionLines(const pText: string): TArray<Boolean>;

/// <summary>True when the file carries the generator marker anywhere.</summary>
/// <param name="pFileName">Unit path; a missing or unreadable file is not marked.</param>
/// <returns>True when HasGeneratorMarker holds for the file.</returns>
/// <remarks>Thread-safe. Cached per path, re-read when the file age changes.</remarks>
function IsGeneratorMarkedFile(const pFileName: string): Boolean;

/// <summary>True when a finding must be dropped as generated code.</summary>
/// <param name="pRuleId">Rule id of the finding.</param>
/// <param name="pFileName">File the finding is reported in.</param>
/// <param name="pLine">1-based line of the finding.</param>
/// <returns>True = drop. god-class / unit-too-large: the file is marked. cyclomatic-complexity,
/// cognitive-complexity, method-too-long, duplicate-code: pLine lies inside a DB-RAD region. Any other rule: False.</returns>
/// <remarks>Thread-safe (see IsGeneratorMarkedFile).</remarks>
function DropForGeneratedCode(const pRuleId, pFileName: string; pLine: Integer): Boolean;

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.SyncObjs, System.Generics.Collections;

const
  SIZE_RULES: array[0..5] of string = ('cyclomatic-complexity', 'cognitive-complexity', 'god-class', 'duplicate-code',
    'unit-too-large', 'method-too-long');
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
  if GCache.TryGetValue(pFileName, Result) and (Result.Exists = Exists) and (Result.Age = Age) then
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
  except
    on Exception do  // dl:ok try-except-swallowed -- FAIL OPEN: an unreadable file is not generated, so its findings are kept
      Result.Marked:= False;
  end;
  GCache.AddOrSetValue(pFileName, Result);
end;

function IsGeneratorMarkedFile(const pFileName: string): Boolean;
begin
  GLock.Enter;
  try
    Result:= EntryOf(pFileName).Marked;
  finally
    GLock.Leave;
  end;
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
    Result:= (pLine >= 1) and (pLine <= High(E.Rows)) and E.Rows[pLine];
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
