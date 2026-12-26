unit DLT.T4bs5.Ch2bFindingsMap;

/// <summary>Twin of run_v166_CH2b_findings_map.ps1 (v166 CH2b findings-map chart: `ask findings-map` density / severity / delta / project modes, the dot output, the meta, and the positive controls PC-1..PC-6).</summary>
/// <remarks>Native twin (1.70 TESTCONVCE; before, a pwsh-child wrapper of the runner): the fixture tests\fixtures\v166\CH2b\findings is indexed by the SPAWNED engine into a scratch DB and every `ask` is a spawned engine call with DRAGLINT_DOT set to the GraphWiz dot.exe (set in this process for the fixture, restored at the end); the unit table is read from the newest findings_map.csv, the meta from the newest meta.json (`emitter`), the tiles from the newest .dot. One test per Check of the runner (17), ids = the runner's check names. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_CH2b_findings_map.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Ch2bFindingsMapTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Ch2bFindingsMapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  ASK_TIMEOUT_MS = 180000;
  UNITS_IN_FIXTURE = 3;

type
  /// <summary>unit name -> the joined values of the asked csv columns (the runner's Table).</summary>
  TTable = TDictionary<string, string>;

var
  GWork: string;
  GDb: string;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, GWork, ASK_TIMEOUT_MS);
end;

function Ask(const pOut, pTarget: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['ask', 'findings-map', '--target', pTarget, '--db', GDb, '--plain', '--out-root', pOut];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= Eng(A);
end;

function Newest(const pOut, pFilter: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pOut, pFilter, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
    begin
      Result:= F;
      Best:= TFile.GetLastWriteTime(F);
    end;
end;

function TextOf(const pFile: string): string;
begin
  Result:= if pFile = '' then '' else TFile.ReadAllText(pFile);
end;

/// <summary>The `emitter` object of the newest meta.json (nil when missing); the caller frees it.</summary>
function MetaOf(const pOut: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TextOf(Newest(pOut, 'meta.json')));
  if V = nil then
    Exit;
  try
    var E: TJSONValue:= nil;
    if V is TJSONObject then
      for var P: TJSONPair in TJSONObject(V) do
        if SameText(P.JsonString.Value, 'emitter') then
          E:= P.JsonValue;
    if E is TJSONObject then
      Result:= TJSONObject(E.Clone);
  finally
    V.Free;
  end;
end;

function MetaVal(pMeta: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pMeta = nil then
    Exit;
  for var P: TJSONPair in pMeta do
    if SameText(P.JsonString.Value, pKey) then
      Result:= P.JsonValue.Value;
end;

/// <summary>True when every key/value pair of pPairs (key, value, key, value ...) is in the meta object.</summary>
function MetaIs(pMeta: TJSONObject; const pPairs: array of string): Boolean;
begin
  Result:= pMeta <> nil;
  var I: Integer:= 0;
  while Result and (I < Length(pPairs)) do
  begin
    Result:= MetaVal(pMeta, pPairs[I]) = pPairs[I + 1];
    Inc(I, 2);
  end;
end;

function Csv(const pOut: string; const pCols: array of string): TTable;
begin
  Result:= TTable.Create;
  var Lines: TArray<string>:= TextOf(Newest(pOut, 'findings_map.csv')).Replace(#13, '').Split([#10]);
  if Length(Lines) < 2 then
    Exit;
  var Head: TArray<string>:= Lines[0].Split([',']);
  for var I: Integer:= 0 to High(Head) do
    Head[I]:= Head[I].Trim(['"']).Trim;
  for var L: Integer:= 1 to High(Lines) do
  begin
    if Lines[L].Trim = '' then
      Continue;
    var F: TArray<string>:= Lines[L].Split([',']);
    var Row: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var I: Integer:= 0 to High(Head) do
        if I <= High(F) then
          Row.AddOrSetValue(Head[I], F[I].Trim(['"']));
      var Vals: string:= '';
      for var C: string in pCols do
      begin
        var V: string:= '';
        if not Row.TryGetValue(C, V) then
          V:= '';
        Vals:= Vals + (if C = pCols[0] then '' else '/') + V;
      end;
      var U: string:= '';
      if not Row.TryGetValue('unit', U) then
        U:= '';
      Result.AddOrSetValue(U, Vals);
    finally
      Row.Free;
    end;
  end;
end;

function RowCount(const pOut: string): Integer;
begin
  var T: TTable:= Csv(pOut, ['unit']);
  try
    Result:= T.Count;
  finally
    T.Free;
  end;
end;

/// <summary>The runner's Same: equal key sets and values.</summary>
function Same(pGot, pExp: TTable): Boolean;
begin
  Result:= pGot.Count = pExp.Count;
  if Result then
    for var K: string in pExp.Keys do
    begin
      var V: string:= '';
      if not (pGot.TryGetValue(K, V) and (V = pExp[K])) then
        Exit(False);
    end;
end;

function Show(pT: TTable): string;
begin
  var Keys: TArray<string>:= pT.Keys.ToArray;
  TArray.Sort<string>(Keys);
  Result:= '';
  for var K: string in Keys do
    Result:= Result + K + '=' + pT[K] + ' ';
end;

function Want(const pPairs: array of string): TTable;
begin
  Result:= TTable.Create;
  var I: Integer:= 0;
  while I < Length(pPairs) do
  begin
    Result.AddOrSetValue(pPairs[I], pPairs[I + 1]);
    Inc(I, 2);
  end;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

procedure Scenario(pRec: TC4Rec);
begin
  var Fx: string:= TDLPaths.Repo('tests\fixtures\v166\CH2b\findings');
  var Js: string:= TDLPaths.Repo('tests\fixtures\v166\CH2b\findings-json');
  var NowJs: string:= TPath.Combine(Js, 'now.json');
  var OldJs: string:= TPath.Combine(Js, 'old.json');
  GDb:= TPath.Combine(GWork, 'fm.sqlite');
  Eng(['index', Fx, '--db', GDb]);
  // density
  var O1: string:= TPath.Combine(GWork, 'd1');
  var R: TDLProcResult:= Ask(O1, NowJs, []);
  pRec.Add('findings-map (density) exits 0', R.ExitCode = 0, R.Both);
  var WantD: TTable:= Want(['FMBusy', '6/1/3/0/2/red', 'FMBig', '1/0/0/1/0/orange', 'FMClean', '0/0/0/0/0/green']);
  var GotD: TTable:= Csv(O1, ['findings', 'errors', 'warnings', 'infos', 'hints', 'band']);
  var Bad: TTable:= Want(['FMBusy', '6/1/3/0/2/red', 'FMBig', '2/0/0/2/0/orange', 'FMClean', '0/0/0/0/0/green']);
  var E: TJSONObject:= MetaOf(O1);
  var Dot: string:= TextOf(Newest(O1, '*.dot'));
  try
    pRec.Add('density table pinned (count/errors/warnings/infos/hints/band)', Same(GotD, WantD), Show(GotD));
    pRec.Add('density meta: Units=3 WithFindings=2 Findings=7 OutsideIndex=1 Mode=density Hidden=0',
      MetaIs(E, ['Units', '3', 'WithFindings', '2', 'Findings', '7', 'OutsideIndex', '1', 'Mode', 'density', 'Hidden', '0']), '');
    pRec.Add('dot: FMBusy tile red (#F4B6BC), FMBig orange (#FBD9B5), FMClean green (#E2F1EF)',
      Rx(Dot, 'label="FMBusy\\n[^"]*", fillcolor="#F4B6BC"') and Rx(Dot, 'label="FMBig\\n[^"]*", fillcolor="#FBD9B5"')
      and Rx(Dot, 'label="FMClean\\n[^"]*", fillcolor="#E2F1EF"'), '');
    pRec.Add('dot: tooltip names the top rule of FMBusy (empty-except x2)', Dot.Contains('empty-except x2'), '');
    pRec.Add('dot: the note names the finding outside the index', Rx(Dot, '1 finding\(s\) in files this index does not hold'), '');
    pRec.Add('every tile is clickable', (E <> nil) and SameText(MetaVal(E, 'AllClickable'), 'true'), '');
    pRec.Add('PC-1 the table comparer rejects FMBig changed', not Same(GotD, Bad), '');
  finally
    E.Free;
    GotD.Free;
    WantD.Free;
    Bad.Free;
  end;
  // severity
  var O2: string:= TPath.Combine(GWork, 'd2');
  R:= Ask(O2, NowJs, ['--mode', 'severity']);
  var Got2: TTable:= Csv(O2, ['worst', 'band']);
  var Want2: TTable:= Want(['FMBusy', 'error/red', 'FMBig', 'info/yellow', 'FMClean', '/green']);
  try
    pRec.Add('severity mode: FMBusy error red, FMBig info yellow, FMClean green', (R.ExitCode = 0) and Same(Got2, Want2), Show(Got2));
  finally
    Got2.Free;
    Want2.Free;
  end;
  // delta
  var O3: string:= TPath.Combine(GWork, 'd3');
  R:= Ask(O3, NowJs, ['--to', OldJs]);
  var Got3: TTable:= Csv(O3, ['new', 'fixed', 'band']);
  var Want3: TTable:= Want(['FMBusy', '2/0/red', 'FMBig', '0/0/grey', 'FMClean', '0/1/green']);
  var Bad3: TTable:= Want(['FMBusy', '2/0/red', 'FMBig', '0/0/grey', 'FMClean', '0/0/grey']);
  var E3: TJSONObject:= MetaOf(O3);
  try
    pRec.Add('delta mode: FMBusy +2 red, FMClean fixed 1 green, FMBig unchanged grey', (R.ExitCode = 0) and Same(Got3, Want3), Show(Got3));
    pRec.Add('delta meta: Mode=delta NewFindings=2 FixedFindings=1 UnitsWithNew=1',
      MetaIs(E3, ['Mode', 'delta', 'NewFindings', '2', 'FixedFindings', '1', 'UnitsWithNew', '1']), '');
    pRec.Add('PC-6 the delta comparer rejects FMClean fixed=0', not Same(Got3, Bad3), '');
  finally
    E3.Free;
    Got3.Free;
    Want3.Free;
    Bad3.Free;
  end;
  // PC-2 cap
  var O4: string:= TPath.Combine(GWork, 'd4');
  R:= Ask(O4, NowJs, ['--cap', '1']);
  var E4: TJSONObject:= MetaOf(O4);
  var Dot4: string:= TextOf(Newest(O4, '*.dot'));
  try
    pRec.Add('PC-2 --cap 1 draws FMBusy only, Hidden=2, csv keeps 3',
      (R.ExitCode = 0) and (MetaVal(E4, 'Hidden') = '2') and Rx(Dot4, 'label="FMBusy\\n') and not Rx(Dot4, 'label="FMBig\\n') and (RowCount(O4) = UNITS_IN_FIXTURE), '');
  finally
    E4.Free;
  end;
  // PC-3 / PC-4 / PC-5 refusals
  R:= Ask(TPath.Combine(GWork, 'd5'), TPath.Combine(GWork, 'missing.json'), []);
  pRec.Add('PC-3 a missing findings file is refused (cannot read)', (R.ExitCode <> 0) and Rx(R.Both, 'cannot read'), R.Both);
  R:= Ask(TPath.Combine(GWork, 'd6'), NowJs, ['--mode', 'bogus']);
  pRec.Add('PC-4 --mode bogus is refused', (R.ExitCode <> 0) and Rx(R.Both, '--mode'), R.Both);
  var NotArr: string:= TPath.Combine(GWork, 'obj.json');
  TFile.WriteAllText(NotArr, '{"version":1,"fingerprints":[]}', TEncoding.ASCII);
  R:= Ask(TPath.Combine(GWork, 'd7'), NotArr, []);
  pRec.Add('PC-5 a document that is not a findings array is refused', (R.ExitCode <> 0) and Rx(R.Both, 'not a lint-all --json'), R.Both);
  // project mode: the engine runs lint-all itself; compare with a direct lint-all run
  var Own: TDLProcResult;
  TDLProcess.PlainDefaults:= True;  { the map runs the default rules too }
  try
    Own:= Eng(['lint-all', '--db', GDb, '--json']);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
  var OwnCount: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Own.StdOut);
  try
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
      begin
        var RowRule: string:= V.GetValue<string>('rule', '');
        if (RowRule = 'library-rules-not-run') or (RowRule = 'shared-unit-checks-withheld') then
          Continue;  // run-level note rows, not findings
        var U: string:= TPath.GetFileNameWithoutExtension(V.GetValue<string>('file_path', ''));
        var N: Integer:= 0;
        if not OwnCount.TryGetValue(U, N) then
          N:= 0;
        OwnCount.AddOrSetValue(U, N + 1);
      end;
    var O8: string:= TPath.Combine(GWork, 'd8');
    R:= Ask(O8, 'project', []);
    var Got8: TTable:= Csv(O8, ['findings']);
    var Exp8: TTable:= TTable.Create;
    try
      for var P: TPair<string, Integer> in OwnCount do
        Exp8.AddOrSetValue(P.Key, IntToStr(P.Value));
      // only the units with findings are compared (the runner keeps findings > 0)
      var Pos8: TTable:= TTable.Create;
      try
        for var P: TPair<string, string> in Got8 do
          if StrToIntDef(P.Value, 0) > 0 then
            Pos8.AddOrSetValue(P.Key, P.Value);
        var HasBusy: Boolean:= Pos8.ContainsKey('FMBusy');
        pRec.Add('project mode: per-unit counts equal a direct lint-all --json run (and FMBusy has findings)',
          (R.ExitCode = 0) and (OwnCount.Count > 0) and HasBusy and Same(Pos8, Exp8), 'ask: ' + Show(Pos8) + ' | lint-all: ' + Show(Exp8));
      finally
        Pos8.Free;
      end;
    finally
      Exp8.Free;
      Got8.Free;
    end;
  finally
    Arr.Free;
    OwnCount.Free;
  end;
end;

procedure TDLT4bs5Ch2bFindingsMapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GWork:= TDLWorkDir.New('t4bs5ch2bfind');
  var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
  var Dot: string:= DotExe;
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  try
    Scenario(FRec);
  finally
    SetEnvironmentVariable('DRAGLINT_DOT', (if OldDot = '' then nil else PChar(OldDot)));
    TDLWorkDir.Drop(GWork);
  end;
end;

procedure TDLT4bs5Ch2bFindingsMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Ch2bFindingsMapTest.T1Ch2bFindingsMapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Ch2bFindingsMapCheck', [
    'findings-map (density) exits 0', 'density table pinned (count/errors/warnings/infos/hints/band)',
    'density meta: Units=3 WithFindings=2 Findings=7 OutsideIndex=1 Mode=density Hidden=0',
    'dot: FMBusy tile red (#F4B6BC), FMBig orange (#FBD9B5), FMClean green (#E2F1EF)', 'dot: tooltip names the top rule of FMBusy (empty-except x2)',
    'dot: the note names the finding outside the index', 'every tile is clickable', 'PC-1 the table comparer rejects FMBig changed',
    'severity mode: FMBusy error red, FMBig info yellow, FMClean green', 'delta mode: FMBusy +2 red, FMClean fixed 1 green, FMBig unchanged grey',
    'delta meta: Mode=delta NewFindings=2 FixedFindings=1 UnitsWithNew=1', 'PC-6 the delta comparer rejects FMClean fixed=0',
    'PC-2 --cap 1 draws FMBusy only, Hidden=2, csv keeps 3', 'PC-3 a missing findings file is refused (cannot read)', 'PC-4 --mode bogus is refused',
    'PC-5 a document that is not a findings array is refused',
    'project mode: per-unit counts equal a direct lint-all --json run (and FMBusy has findings)']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Ch2bFindingsMapTest);

end.
