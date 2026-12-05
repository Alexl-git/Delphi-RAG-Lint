unit DLT.T2a3.Hb;

/// <summary>Shared engine of the check-init case-table twins (verdicts, fields, receiver): stages and indexes the
/// happens-before fixtures once, asks `check-init &lt;QName&gt; --db &lt;db&gt; --json` once per case in-process and compares
/// each answer with its case exactly (headline verdict, limits, reasons, summary, budget and every judged use found
/// by its `// USE-...` marker line).</summary>
/// <remarks>The PowerShell runners got their answers from a compiled SolveDriver / RecvDriver (mode `driver`) or from
/// the verb (mode `cli`); the twins use the verb, which prints the same HbAnswerJson. One Run at a time.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>One case of a check-init table.</summary>
  TDLHbCase = record
    /// <summary>Readable case name.</summary>
    Name: string;
    /// <summary>Fixture folder under tests\fixtures\happens-before.</summary>
    Fix: string;
    /// <summary>QName of the target.</summary>
    Target: string;
    /// <summary>Expected headline verdict.</summary>
    Verdict: string;
    /// <summary>Expected exit code.</summary>
    WantExit: Integer;
    /// <summary>--max-routines value, 0 = not passed.</summary>
    Max: Integer;
    /// <summary>The budget must report exhausted.</summary>
    Exhausted: Boolean;
    /// <summary>Wildcard a limit entry must match ('' = not asserted).</summary>
    Limit: string;
    /// <summary>Wildcard no limit entry may match ('' = not asserted).</summary>
    NoLimit: string;
    /// <summary>Top-level reason that must be present ('' = not asserted).</summary>
    Reason: string;
    /// <summary>Top-level reason that must be absent ('' = not asserted).</summary>
    NoReason: string;
    /// <summary>Wildcard the summary must match ('' = not asserted).</summary>
    Summary: string;
    /// <summary>Expected uses, each 'file#marker=VERDICT|reasons|witness-or-why' ('*' = not asserted).</summary>
    UseList: TArray<string>;
  end;

  /// <summary>How a table's answers are compared (the three runners differ in these details).</summary>
  TDLHbOpts = record
    /// <summary>The answer's scope must be 'instance'.</summary>
    Instance: Boolean;
    /// <summary>Reasons are compared as the exact joined string (else as a wildcard).</summary>
    ReasonsExact: Boolean;
    /// <summary>The third use part is a wildcard for the use's `why` text, with {SITE-X} markers (else the witness hops joined by ' &gt; ').</summary>
    ThirdIsWhy: Boolean;
    /// <summary>A marker must be followed by white space or the line end (else any substring occurrence counts).</summary>
    StrictMarker: Boolean;
    /// <summary>Fixture folders are copied with their sub folders (a _D-RAG project-config folder keeps its DB).</summary>
    Recursive: Boolean;
  end;

  /// <summary>Comparison helpers.</summary>
  TDLHb = class
  strict private
    class function CompareUse(const pUse: string; const pUseArr: TJSONArray; const pDir: string;
      const pOpts: TDLHbOpts): TArray<string>;
  public
    /// <summary>Builds a case.</summary>
    /// <param name="pName">Case name.</param>
    /// <param name="pFix">Fixture folder.</param>
    /// <param name="pTarget">Target QName.</param>
    /// <param name="pVerdict">Expected verdict.</param>
    /// <param name="pExit">Expected exit code.</param>
    /// <param name="pUses">Expected uses.</param>
    /// <param name="pOpts">'~'-separated Key=Value options: Max, Exhausted, Limit, NoLimit, Reason, NoReason, Summary.</param>
    /// <returns>The case.</returns>
    class function Mk(const pName, pFix, pTarget, pVerdict: string; pExit: Integer; const pUses: array of string;
      const pOpts: string = ''): TDLHbCase;
    /// <summary>Compares one parsed answer with its case.</summary>
    /// <param name="pCase">The case.</param>
    /// <param name="pJson">The answer (nil = none).</param>
    /// <param name="pDir">The staged fixture folder (markers are looked up in its files).</param>
    /// <param name="pOpts">Comparison options.</param>
    /// <returns>One text per mismatch; empty when equal.</returns>
    class function Compare(const pCase: TDLHbCase; const pJson: TJSONObject; const pDir: string;
      const pOpts: TDLHbOpts): TArray<string>;
    /// <summary>Tells whether a wildcard pattern matches a text (case-insensitive, as PowerShell -like).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern with * and ? wildcards.</param>
    /// <returns>True on a match.</returns>
    class function Like(const pText, pPattern: string): Boolean;
    /// <summary>Texts of a JSON array of strings.</summary>
    /// <param name="pValue">The value (anything but an array gives an empty result).</param>
    /// <returns>The elements as text.</returns>
    class function Strings(const pValue: TJSONValue): TArray<string>;
  end;

  /// <summary>One staged, indexed and answered table.</summary>
  /// <remarks>Owner: the test fixture. Create stages and indexes; Ask runs every case once.</remarks>
  TDLHbSuite = class
  strict private
    FWork: string;
    FCases: TArray<TDLHbCase>;
    FOpts: TDLHbOpts;
    FFixtures: TArray<string>;
    FDbs: TArray<string>;
    FTexts: TArray<string>;
    FCodes: TArray<Integer>;
    FIndexBad: string;
    function FixIndex(const pFix: string): Integer;
  public
    /// <summary>Copies and indexes every fixture of the table, then asks every case once.</summary>
    /// <param name="pWork">Scratch folder (the caller drops it).</param>
    /// <param name="pCases">The table.</param>
    /// <param name="pOpts">Comparison options.</param>
    constructor Create(const pWork: string; const pCases: TArray<TDLHbCase>; const pOpts: TDLHbOpts);
    /// <summary>Folder of a staged fixture.</summary>
    /// <param name="pFix">Fixture name.</param>
    /// <returns>The folder.</returns>
    function FixDir(const pFix: string): string;
    /// <summary>Database of a staged fixture.</summary>
    /// <param name="pFix">Fixture name.</param>
    /// <returns>The database path.</returns>
    function DbOf(const pFix: string): string;
    /// <summary>Mismatches of one case against its answer.</summary>
    /// <param name="pIndex">Case index.</param>
    /// <returns>The mismatch texts joined with ' ;; ' ('' = exact).</returns>
    function Exact(pIndex: Integer): string;
    /// <summary>Compares an arbitrary (possibly edited) case with the answer of case pIndex.</summary>
    /// <param name="pCase">The case to compare.</param>
    /// <param name="pIndex">Index of the case whose answer is used.</param>
    /// <returns>The mismatch texts.</returns>
    function CompareWith(const pCase: TDLHbCase; pIndex: Integer): TArray<string>;
    /// <summary>The table.</summary>
    property Cases: TArray<TDLHbCase> read FCases;
    /// <summary>Exit codes of the answers, per case.</summary>
    property Codes: TArray<Integer> read FCodes;
    /// <summary>Answer texts (stdout), per case.</summary>
    property Texts: TArray<string> read FTexts;
    /// <summary>Distinct fixtures staged.</summary>
    property Fixtures: TArray<string> read FFixtures;
    /// <summary>Fixtures whose index did not exit 0 ('' = all fine).</summary>
    property IndexBad: string read FIndexBad;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Masks,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.T2a3.Util;

const
  USE_PARTS = 3;  // file#marker=VERDICT | reasons | witness-or-why

class function TDLHb.Like(const pText, pPattern: string): Boolean;
begin
  Result:= MatchesMask(pText, pPattern);
end;

class function TDLHb.Strings(const pValue: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pValue is TJSONArray then
    for var E: TJSONValue in (pValue as TJSONArray) do
      Result:= Result + [E.Value];
end;

class function TDLHb.Mk(const pName, pFix, pTarget, pVerdict: string; pExit: Integer; const pUses: array of string;
  const pOpts: string): TDLHbCase;
begin
  Result:= Default(TDLHbCase);
  Result.Name:= pName;
  Result.Fix:= pFix;
  Result.Target:= pTarget;
  Result.Verdict:= pVerdict;
  Result.WantExit:= pExit;
  for var U: string in pUses do
    Result.UseList:= Result.UseList + [U];
  for var O: string in pOpts.Split(['~']) do
  begin
    var P: Integer:= O.IndexOf('=');
    if P < 0 then
      Continue;
    var K: string:= O.Substring(0, P);
    var V: string:= O.Substring(P + 1);
    if K = 'Max' then
      Result.Max:= V.ToInteger
    else if K = 'Exhausted' then
      Result.Exhausted:= True
    else if K = 'Limit' then
      Result.Limit:= V
    else if K = 'NoLimit' then
      Result.NoLimit:= V
    else if K = 'Reason' then
      Result.Reason:= V
    else if K = 'NoReason' then
      Result.NoReason:= V
    else if K = 'Summary' then
      Result.Summary:= V;
  end;
end;

function MarkerLine(const pDir, pFile, pMarker: string; pStrict: Boolean): Integer;
begin
  // The marker must occur on exactly one line of the file.
  Result:= 0;
  var N: Integer:= 0;
  var Lines: TArray<string>:= TFile.ReadAllText(TPath.Combine(pDir, pFile)).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if (if pStrict then TRegEx.IsMatch(Lines[I], '// ' + TRegEx.Escape(pMarker) + '(\s|$)') else Lines[I].Contains('// ' + pMarker)) then
    begin
      Inc(N);
      Result:= I + 1;
    end;
  if N <> 1 then
    raise EInvalidOpException.CreateFmt('marker ''%s'' in %s found %d times', [pMarker, pFile, N]);
end;

class function TDLHb.Compare(const pCase: TDLHbCase; const pJson: TJSONObject; const pDir: string;
  const pOpts: TDLHbOpts): TArray<string>;
begin
  Result:= nil;
  if pJson = nil then
  begin
    Result:= ['no JSON answer'];
    Exit;
  end;
  var Limits: TArray<string>:= Strings(pJson.GetValue('limits'));
  var Reasons: TArray<string>:= Strings(pJson.GetValue('reasons'));
  var Got: string:= pJson.GetValue<string>('verdict', '');
  if Got <> pCase.Verdict then
    Result:= Result + ['verdict expected ' + pCase.Verdict + ' got ' + Got];
  if pOpts.Instance and (pJson.GetValue<string>('scope', '') <> 'instance') then
    Result:= Result + ['scope expected instance got ' + pJson.GetValue<string>('scope', '')];
  var LimitHit: Boolean:= False;
  var NoLimitHit: Boolean:= False;
  for var L: string in Limits do
  begin
    LimitHit:= LimitHit or ((pCase.Limit <> '') and Like(L, pCase.Limit));
    NoLimitHit:= NoLimitHit or ((pCase.NoLimit <> '') and Like(L, pCase.NoLimit));
  end;
  if (pCase.Limit <> '') and not LimitHit then
    Result:= Result + ['limits lack ' + pCase.Limit + ': [' + string.Join(',', Limits) + ']'];
  if NoLimitHit then
    Result:= Result + ['limits hold ' + pCase.NoLimit];
  for var R: string in Reasons do
    if (pCase.NoReason <> '') and (R = pCase.NoReason) then
      Result:= Result + ['reasons hold ' + pCase.NoReason];
  if pCase.Reason <> '' then
  begin
    var Have: Boolean:= False;
    for var R: string in Reasons do
      Have:= Have or (R = pCase.Reason);
    if not Have then
      Result:= Result + ['reasons lack ' + pCase.Reason];
  end;
  if (pCase.Summary <> '') and not Like(pJson.GetValue<string>('summary', ''), pCase.Summary) then
    Result:= Result + ['summary [' + pJson.GetValue<string>('summary', '') + ']'];
  var Budget: TJSONValue:= pJson.GetValue('budget');
  if pCase.Exhausted and not ((Budget is TJSONObject) and (Budget as TJSONObject).GetValue<Boolean>('exhausted', False)) then
    Result:= Result + ['budget.exhausted is false'];
  var UseArr: TJSONArray:= (if pJson.GetValue('uses') is TJSONArray then pJson.GetValue('uses') as TJSONArray else nil);
  var UseCount: Integer:= (if UseArr = nil then 0 else UseArr.Count);
  if UseCount <> Length(pCase.UseList) then
    Result:= Result + [Format('uses expected %d got %d', [Length(pCase.UseList), UseCount])];
  for var U: string in pCase.UseList do
    Result:= Result + CompareUse(U, UseArr, pDir, pOpts);
end;

class function TDLHb.CompareUse(const pUse: string; const pUseArr: TJSONArray; const pDir: string;
  const pOpts: TDLHbOpts): TArray<string>;
begin
  var Bad: TArray<string>:= nil;
  var M: TArray<string>:= pUse.Split(['|'], USE_PARTS);
  var Eq: Integer:= M[0].LastIndexOf('=');
  var FileMarker: string:= M[0].Substring(0, Eq);
  var Verdict: string:= M[0].Substring(Eq + 1);
  var Hash: Integer:= FileMarker.IndexOf('#');
  var FileName: string:= FileMarker.Substring(0, Hash);
  var Marker: string:= FileMarker.Substring(Hash + 1);
  var Line: Integer:= MarkerLine(pDir, FileName, Marker, pOpts.StrictMarker);
  var Third: string:= M[2];
  if pOpts.ThirdIsWhy then
    for var Sm: TMatch in TRegEx.Matches(Third, '\{(SITE-[A-Z0-9]+)\}') do
      Third:= Third.Replace(Sm.Value, FileName + ':' + MarkerLine(pDir, FileName, Sm.Groups[1].Value, True).ToString);
  var Hit: TJSONObject:= nil;
  var Hits: Integer:= 0;
  if pUseArr <> nil then
    for var E: TJSONValue in pUseArr do
      if SameText(TPath.GetFileName((E as TJSONObject).GetValue<string>('file', '')), FileName)
        and ((E as TJSONObject).GetValue<Integer>('line', 0) = Line) then
      begin
        Inc(Hits);
        Hit:= E as TJSONObject;
      end;
  if Hits <> 1 then
  begin
    Result:= [Format('%s#%s (line %d): %d judged uses', [FileName, Marker, Line, Hits])];
    Exit;
  end;
  if Hit.GetValue<string>('verdict', '') <> Verdict then
    Bad:= Bad + [Format('%s#%s verdict expected %s got %s', [FileName, Marker, Verdict, Hit.GetValue<string>('verdict', '')])];
  var GotR: string:= string.Join(',', Strings(Hit.GetValue('reasons')));
  if (pOpts.ReasonsExact and (GotR <> M[1])) or (not pOpts.ReasonsExact and (M[1] <> '*') and not Like(GotR, M[1])) then
    Bad:= Bad + [Format('%s#%s reasons expected [%s] got [%s]', [FileName, Marker, M[1], GotR])];
  if pOpts.ThirdIsWhy then
  begin
    if not Like(Hit.GetValue<string>('why', ''), Third) then
      Bad:= Bad + [Format('%s#%s why expected [%s] got [%s]', [FileName, Marker, Third, Hit.GetValue<string>('why', '')])];
  end
  else
  begin
    var Wit: TArray<string>:= nil;
    if Hit.GetValue('witness') is TJSONArray then
      for var W: TJSONValue in (Hit.GetValue('witness') as TJSONArray) do
        Wit:= Wit + [(W as TJSONObject).GetValue<string>('routine', '')];
    var GotW: string:= string.Join(' > ', Wit);
    if (Third <> '*') and (GotW <> Third) then
      Bad:= Bad + [Format('%s#%s witness expected [%s] got [%s]', [FileName, Marker, Third, GotW])];
  end;
  Result:= Bad;
end;

constructor TDLHbSuite.Create(const pWork: string; const pCases: TArray<TDLHbCase>; const pOpts: TDLHbOpts);
begin
  inherited Create;
  FWork:= pWork;
  FCases:= pCases;
  FOpts:= pOpts;
  for var C: TDLHbCase in FCases do
    if FixIndex(C.Fix) < 0 then
      FFixtures:= FFixtures + [C.Fix];
  var Root: string:= TDLPaths.Repo('tests\fixtures\happens-before');
  for var Fx: string in FFixtures do
  begin
    var D: string:= FixDir(Fx);
    TDirectory.CreateDirectory(D);
    if FOpts.Recursive then
      TDirectory.Copy(TPath.Combine(Root, Fx), D)
    else
      for var F: string in TDirectory.GetFiles(TPath.Combine(Root, Fx)) do
        TFile.Copy(F, TPath.Combine(D, TPath.GetFileName(F)));
    // A fixture with a _D-RAG folder (project config) keeps its DB there: the engine finds the anchor by it.
    var Db: string:= (if TDirectory.Exists(TPath.Combine(D, '_D-RAG')) then TPath.Combine(D, '_D-RAG\' + Fx + '.sqlite')
      else TPath.Combine(FWork, Fx + '.sqlite'));
    FDbs:= FDbs + [Db];
    var Code: Integer;
    TT2a3.Verb(['index', D, '--db', Db], FWork, Code);
    if Code <> 0 then
      FIndexBad:= FIndexBad + Fx + '(exit ' + Code.ToString + ') ';
  end;
  SetLength(FTexts, Length(FCases));
  SetLength(FCodes, Length(FCases));
  for var I: Integer:= 0 to High(FCases) do
  begin
    var Args: TArray<string>:= ['check-init', FCases[I].Target, '--db', DbOf(FCases[I].Fix), '--json'];
    if FCases[I].Max > 0 then
      Args:= Args + ['--max-routines', FCases[I].Max.ToString];
    var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
    FTexts[I]:= R.StdOut.Trim;
    FCodes[I]:= R.ExitCode;
  end;
end;

function TDLHbSuite.FixIndex(const pFix: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FFixtures) do
    if FFixtures[I] = pFix then
      Exit(I);
end;

function TDLHbSuite.FixDir(const pFix: string): string;
begin
  Result:= TPath.Combine(FWork, 'fx\' + pFix);
end;

function TDLHbSuite.DbOf(const pFix: string): string;
begin
  Result:= FDbs[FixIndex(pFix)];
end;

function TDLHbSuite.CompareWith(const pCase: TDLHbCase; pIndex: Integer): TArray<string>;
begin
  if (pIndex < 0) or (pIndex > High(FTexts)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FTexts[pIndex]);
  try
    Result:= TDLHb.Compare(pCase, V as TJSONObject, FixDir(pCase.Fix), FOpts);
  finally
    V.Free;
  end;
end;

function TDLHbSuite.Exact(pIndex: Integer): string;
begin
  if (pIndex < 0) or (pIndex > High(FCases)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  Result:= string.Join(' ;; ', CompareWith(FCases[pIndex], pIndex));
end;

end.
