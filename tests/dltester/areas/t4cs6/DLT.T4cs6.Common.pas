unit DLT.T4cs6.Common;

/// <summary>Shared helpers of the t4cs6 twins (DTEST4C slice 6, 1.69): the v1511 / v152 / v166 lint, index and ORM-repo runners all write or copy a small fixture, spawn the lane engine and read its text or JSON; this unit holds the case-insensitive match the runners get from -match, the line finder, the rule-catalog row lookup and the rule-FIRE-marker comparison.</summary>
/// <remarks>Scratch folders come from TC4Fx (run root, hygiene rule); nothing here runs dcc or msbuild and no call touches a real or library database.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One rule of an RCE-style runner: its catalog row and whether it is ON by default.</summary>
  TRceRule = record
    /// <summary>Rule id.</summary>
    Id: string;
    /// <summary>Catalog category.</summary>
    Cat: string;
    /// <summary>Default severity.</summary>
    Sev: string;
    /// <summary>True when the rule is ON by default.</summary>
    On_: Boolean;
    /// <summary>Builds a rule description.</summary>
    /// <param name="pId">Rule id.</param>
    /// <param name="pCat">Catalog category.</param>
    /// <param name="pSev">Default severity.</param>
    /// <param name="pOn">True when ON by default.</param>
    /// <returns>The record.</returns>
    class function Make(const pId, pCat, pSev: string; pOn: Boolean): TRceRule; static;
  end;

  /// <summary>Static helpers shared by the t4cs6 twins.</summary>
  TT4cs6 = class  // dl:ok high-response@bb96 -- REVIEWED 2026-12-06 DTEST4C: static helper class shared by the 18 t4cs6 twins (one copy, like TTwinKit)
  public
    /// <summary>PowerShell -match: a case-insensitive regex search.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern (inline (?m) / (?s) allowed).</param>
    /// <returns>True when the pattern is found.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns the lane engine exactly as the runners get it with -Exe (the lane copy has no drag-lint.json) with the scratch folder as cwd.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and captured output.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>1-based number of the first line of a file that matches a regex.</summary>
    /// <param name="pFile">Full path of the file.</param>
    /// <param name="pPattern">Regex (case-insensitive).</param>
    /// <returns>The line number; -1 when none matches.</returns>
    class function LineOf(const pFile, pPattern: string): Integer;
    /// <summary>1-based numbers of every line of a file that matches a regex.</summary>
    /// <param name="pFile">Full path of the file.</param>
    /// <param name="pPattern">Regex (case-insensitive).</param>
    /// <returns>The line numbers in file order.</returns>
    class function LinesMatching(const pFile, pPattern: string): TArray<Integer>;
    /// <summary>Joins source lines into one text, each line ended by CRLF (the runners' `$lines -join "`r`n"` plus the final CRLF).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Src(const pLines: array of string): string;
    /// <summary>1-based lines of a fixture that end in the marker "{ (+) }" (must report) or "{ (-) }" (must stay silent).</summary>
    /// <param name="pFile">Full path of the fixture file.</param>
    /// <param name="pPlus">True for the (+) lines, false for the (-) lines.</param>
    /// <returns>The line numbers in file order.</returns>
    class function MarkerLines(const pFile: string; pPlus: Boolean): TArray<Integer>;
    /// <summary>Start lines of the findings of one rule, optionally only those of one file name.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFileName">File name without folder; empty for any file.</param>
    /// <returns>The lines in finding order.</returns>
    class function Lines(const pAll: TArray<TTwinFind>; const pRule, pFileName: string): TArray<Integer>; overload;
    /// <summary>Start lines of the findings of one rule in any file.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The lines in finding order.</returns>
    class function Lines(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>; overload;
    /// <summary>Whether a line number is in a list.</summary>
    /// <param name="pList">Line numbers.</param>
    /// <param name="pLine">Wanted line.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>Joins line numbers with commas.</summary>
    /// <param name="pList">Line numbers.</param>
    /// <returns>The joined text; empty when none.</returns>
    class function Show(const pList: TArray<Integer>): string;
    /// <summary>Joins line numbers with commas after sorting them ascending (the runners' `Sort-Object` + `-join`).</summary>
    /// <param name="pList">Line numbers.</param>
    /// <returns>The sorted, joined text; empty when none.</returns>
    class function SortedShow(const pList: TArray<Integer>): string;
    /// <summary>Parses the first JSON value of an engine output (from its first brace or bracket).</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>The value (caller frees); nil when none parses.</returns>
    class function Json(const pText: string): TJSONValue;
    /// <summary>String field of an object ('' when absent).</summary>
    /// <param name="pO">The object.</param>
    /// <param name="pKey">The key.</param>
    /// <returns>The field text.</returns>
    class function Str(pO: TJSONObject; const pKey: string): string;
    /// <summary>Integer field of an object.</summary>
    /// <param name="pO">The value (an object; anything else gives -1).</param>
    /// <param name="pKey">The key.</param>
    /// <returns>The field as an integer; -1 when absent or not a number.</returns>
    class function Int(pO: TJSONValue; const pKey: string): Integer;
    /// <summary>Array field of an object.</summary>
    /// <param name="pO">The value (an object; anything else gives nil).</param>
    /// <param name="pKey">The key.</param>
    /// <returns>The array (owned by pO); nil when absent.</returns>
    class function Arr(pO: TJSONValue; const pKey: string): TJSONArray;
    /// <summary>The rule row of `rules --json` with one id.</summary>
    /// <param name="pRules">The parsed answer (an object with rules[] or an array).</param>
    /// <param name="pId">Rule id.</param>
    /// <returns>The row (owned by the answer); nil when absent.</returns>
    class function RuleRow(pRules: TJSONValue; const pId: string): TJSONObject;
    /// <summary>Number of rows of `rules --json` with one id.</summary>
    /// <param name="pRules">The parsed answer.</param>
    /// <param name="pId">Rule id.</param>
    /// <returns>The count.</returns>
    class function RuleCount(pRules: TJSONValue; const pId: string): Integer;
    /// <summary>"file:line rule" keys of the findings of a lint-all --json run over a fixture folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">lint-all arguments without --json.</param>
    /// <returns>The keys in finding order.</returns>
    class function LintKeys(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
    /// <summary>The check ids of an RCE-style runner (run_v166_RCE1 / RCE2), in runner order: per rule the firing-controls check, one fire check per FIRE line of the fixture and the silent-elsewhere check; then the default-run check per rule; then the catalog check per rule; then, when asked, the check of the rule 1.66 dropped and 2.6 brought back.</summary>
    /// <param name="pFixRel">Repo-relative fixture folder.</param>
    /// <param name="pRules">The rules the runner checks.</param>
    /// <param name="pGone">True to check createprocess-unquoted-path too: 1.66 dropped it, 2.6 brought it back as a coded rule, OFF by default.</param>
    /// <returns>The ids.</returns>
    class function RceIds(const pFixRel: string; const pRules: array of TRceRule; pGone: Boolean): TArray<string>;
    /// <summary>Runs an RCE-style runner: copies the fixture, indexes it, and records every check of RceIds.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pFixRel">Repo-relative fixture folder.</param>
    /// <param name="pRules">The rules the runner checks.</param>
    /// <param name="pGone">True to check createprocess-unquoted-path too: 1.66 dropped it, 2.6 brought it back as a coded rule, OFF by default.</param>
    class procedure RceRun(pRec: TC4Rec; const pTag, pFixRel: string; const pRules: array of TRceRule; pGone: Boolean);
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT4cs6.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4cs6.Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs, False);
end;

class function TT4cs6.LineOf(const pFile, pPattern: string): Integer;
begin
  Result:= -1;
  var L: TArray<string>:= TFile.ReadAllLines(pFile);
  for var N: Integer:= 0 to High(L) do
    if Rx(L[N], pPattern) then
      Exit(N + 1);
end;

class function TT4cs6.LinesMatching(const pFile, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var L: TArray<string>:= TFile.ReadAllLines(pFile);
  for var N: Integer:= 0 to High(L) do
    if Rx(L[N], pPattern) then
      Result:= Result + [N + 1];
end;

class function TT4cs6.Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

class function TT4cs6.MarkerLines(const pFile: string; pPlus: Boolean): TArray<Integer>;
begin
  Result:= LinesMatching(pFile, (if pPlus then '\{ \(\+\) \}\s*$' else '\{ \(-\) \}\s*$'));
end;

class function TT4cs6.Lines(const pAll: TArray<TTwinFind>; const pRule, pFileName: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if SameText(F.Rule, pRule) and ((pFileName = '') or SameText(F.FileName, pFileName)) then
      Result:= Result + [F.Line];
end;

class function TT4cs6.Lines(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
begin
  Result:= Lines(pAll, pRule, '');
end;

class function TT4cs6.Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var N: Integer in pList do
    if N = pLine then
      Exit(True);
end;

class function TT4cs6.Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

class function TT4cs6.SortedShow(const pList: TArray<Integer>): string;
begin
  var Sorted: TArray<Integer>:= Copy(pList);
  TArray.Sort<Integer>(Sorted);
  Result:= Show(Sorted);
end;

class function TT4cs6.Json(const pText: string): TJSONValue;
begin
  Result:= nil;
  var I: Integer:= 0;
  for var N: Integer:= 1 to Length(pText) do
    if (pText[N] = '{') or (pText[N] = '[') then
    begin
      I:= N;
      Break;
    end;
  if I = 0 then
    Exit;
  Result:= TJSONObject.ParseJSONValue(Copy(pText, I, MaxInt));
end;

class function TT4cs6.Str(pO: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.GetValue(pKey);
  if V is TJSONString then
    Result:= TJSONString(V).Value
  else if V <> nil then
    Result:= V.ToString;
end;

class function TT4cs6.Int(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= -1;
  if pO is TJSONObject then
    Result:= StrToIntDef(Str(TJSONObject(pO), pKey), -1);
end;

class function TT4cs6.Arr(pO: TJSONValue; const pKey: string): TJSONArray;
begin
  Result:= nil;
  if pO is TJSONObject then
    Result:= TJSONObject(pO).GetValue(pKey) as TJSONArray;
end;

class function TT4cs6.RuleRow(pRules: TJSONValue; const pId: string): TJSONObject;
begin
  Result:= nil;
  var Arr: TJSONArray:= nil;
  if pRules is TJSONArray then
    Arr:= TJSONArray(pRules)
  else if pRules is TJSONObject then
    Arr:= TJSONObject(pRules).GetValue('rules') as TJSONArray;
  if Arr = nil then
    Exit;
  for var V: TJSONValue in Arr do
    if (V is TJSONObject) and SameText(Str(TJSONObject(V), 'id'), pId) then
      Exit(TJSONObject(V));
end;

class function TT4cs6.RuleCount(pRules: TJSONValue; const pId: string): Integer;
begin
  Result:= 0;
  var Arr: TJSONArray:= nil;
  if pRules is TJSONArray then
    Arr:= TJSONArray(pRules)
  else if pRules is TJSONObject then
    Arr:= TJSONObject(pRules).GetValue('rules') as TJSONArray;
  if Arr = nil then
    Exit;
  for var V: TJSONValue in Arr do
    if (V is TJSONObject) and SameText(Str(TJSONObject(V), 'id'), pId) then
      Inc(Result);
end;

class function TT4cs6.LintKeys(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
begin
  Result:= TTwinKit.Keys(TT3.Finds(pFx, pArgs, False));
end;

class function TRceRule.Make(const pId, pCat, pSev: string; pOn: Boolean): TRceRule;
begin
  Result.Id:= pId;
  Result.Cat:= pCat;
  Result.Sev:= pSev;
  Result.On_:= pOn;
end;

const
  ID_GONE = 'createprocess-unquoted-path (#19), dropped in 1.66, is a coded rule since 2.6 and OFF by default: rce1 draws none in a plain lint-all';

function IdHas(const pRule: string): string;
begin
  Result:= pRule + ' has firing controls';
end;

function IdQuiet(const pRule: string): string;
begin
  Result:= pRule + ' is silent elsewhere (the near-miss and good control cases included)';
end;

function IdDefault(const pRule: TRceRule): string;
begin
  Result:= (if pRule.On_ then pRule.Id + ' fires in a plain lint-all on exactly its FIRE lines (ON by default since 1.67)'
    else pRule.Id + ' is silent in a plain lint-all (OFF by default)');
end;

function IdCatalog(const pRule: TRceRule): string;
begin
  Result:= 'rules lists ' + pRule.Id + ' as ' + pRule.Cat + ' ' + pRule.Sev + ', default_enabled=' + (if pRule.On_ then 'true' else 'false');
end;

class function TT4cs6.RceIds(const pFixRel: string; const pRules: array of TRceRule; pGone: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@d897 -- REVIEWED 2026-12-06 DTEST4C: mirrors the one extra check of run_v166_RCE1 (createprocess-unquoted-path); a second routine would copy the whole RCE run
begin
  Result:= nil;
  for var R: TRceRule in pRules do
  begin
    Result:= Result + [IdHas(R.Id)];
    for var W: string in TTwinKit.Wanted(TDLPaths.Repo(pFixRel), R.Id) do
      Result:= Result + ['fires ' + W];
    Result:= Result + [IdQuiet(R.Id)];
  end;
  for var R: TRceRule in pRules do
    Result:= Result + [IdDefault(R)];
  for var R: TRceRule in pRules do
    Result:= Result + [IdCatalog(R)];
  if pGone then
    Result:= Result + [ID_GONE];
end;

class procedure TT4cs6.RceRun(pRec: TC4Rec; const pTag, pFixRel: string; const pRules: array of TRceRule; pGone: Boolean);  // dl:ok boolean-flag-parameter@a812 -- REVIEWED 2026-12-06 DTEST4C: same flag as RceIds, the id list and the run must agree on the extra check
begin
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    Fx.CopyFixture(pFixRel, 'src');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('p.sqlite');
    var Cfg: string:= Fx.P('cfg.json');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    for var R: TRceRule in pRules do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), R.Id);
      var Got: TArray<string>:= LintKeys(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', R.Id, '--enable', R.Id]);
      pRec.Add(IdHas(R.Id), Length(Want) > 0, R.Id);
      for var W: string in Want do
        pRec.Add('fires ' + W, TTwinKit.Has(Got, W), 'got: ' + TTwinKit.Join(Got));
      var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
      pRec.Add(IdQuiet(R.Id), Length(Extra) = 0, TTwinKit.Join(Extra));
    end;
    var All: TArray<string>:= LintKeys(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
    for var R: TRceRule in pRules do
    begin
      var Mine: TArray<string>:= nil;
      for var K: string in All do
        if K.EndsWith(' ' + R.Id, True) then
          Mine:= Mine + [K];
      if R.On_ then
      begin
        var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), R.Id);
        var Miss: TArray<string>:= TTwinKit.Minus(Want, Mine);
        var More: TArray<string>:= TTwinKit.Minus(Mine, Want);
        pRec.Add(IdDefault(R), (Length(Want) > 0) and (Length(Miss) = 0) and (Length(More) = 0),
          'missing: ' + TTwinKit.Join(Miss) + '; extra: ' + TTwinKit.Join(More));
      end
      else
        pRec.Add(IdDefault(R), Length(Mine) = 0, IntToStr(Length(Mine)) + ' findings');
    end;
    var Cat: TJSONValue:= Json(TT3.Go(Fx, ['rules', '--json']).StdOut);
    try
      for var R: TRceRule in pRules do
      begin
        var Row: TJSONObject:= RuleRow(Cat, R.Id);
        pRec.Add(IdCatalog(R), (RuleCount(Cat, R.Id) = 1) and (Str(Row, 'category') = R.Cat) and (Str(Row, 'default_severity') = R.Sev)
          and (SameText(Str(Row, 'default_enabled'), (if R.On_ then 'true' else 'false'))), R.Id);
      end;
      if pGone then
      begin
        const CREATE_PROCESS_RULE: string = 'createprocess-unquoted-path';
        var Row: TJSONObject:= RuleRow(Cat, CREATE_PROCESS_RULE);
        var Mine: Integer:= 0;
        for var K: string in All do
          if K.EndsWith(' ' + CREATE_PROCESS_RULE, True) then
            Inc(Mine);
        pRec.Add(ID_GONE, (RuleCount(Cat, CREATE_PROCESS_RULE) = 1) and (Str(Row, 'category') = 'bug-patterns')
          and SameText(Str(Row, 'default_enabled'), 'false') and (Mine = 0),
          Format('rows %d, category %s, default_enabled %s, findings %d', [RuleCount(Cat, CREATE_PROCESS_RULE), Str(Row, 'category'), Str(Row, 'default_enabled'), Mine]));
      end;
    finally
      Cat.Free;
    end;
  finally
    Fx.Free;
  end;
end;

end.
