unit DLT.T4e3.FieldrepoParamarrayGolden;

/// <summary>Twin of run_fieldrepo_paramarray_golden.ps1 : `repo gen-param-array --all --plan --json` on a COPY of the Loader2019 sources, each unit's generated assignment triples compared with its live loop (same / hand-edited / diverged / not-generated), the drift gate against tests\fieldrepo\paramarray-golden-known-drift.txt; 7 checks -> 7 tests.</summary>
/// <remarks>Port of the runner (PS24-04): no compiler (--plan). The corpus (C:\Projects\Loader2019) is only copied; a missing corpus or engine is a red check, never a skip (as in the runner). The known-drift positive control runs lib\GoldenDrift.ps1 in a child pwsh, as the ormgen golden twin does. The report file and -ReportOnly are not twinned (the battery runs the runner with neither). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_paramarray_golden.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoParamarrayGoldenTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3FieldrepoParamarrayGoldenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common;

const
  CHECKS: array[0..6] of string = (
    'the engine exe exists',
    'the Loader2019 corpus exists',
    'gen-param-array --plan --json prints a JSON object',
    'the known-drift file exists',
    'PARAMARRAY DRIFT CONTROL: unlisted and stale drift both fail',
    'the known-drift file is well formed',
    'PARAMARRAY GOLDEN: no unlisted drift and no stale known-drift entry');

  CORPUS = 'C:\Projects\Loader2019';  // dl:ok hardcoded-absolute-path@921f -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-04: the runner's own default -Corpus (read-only source copy)
  PROGRESS_FORM = 'frmLoader2019_Main';
  ENGINE_TIMEOUT_MS = 900000;

function TripleSet(const pLines: TArray<string>): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var L: string in pLines do
  begin
    var T: string:= L.Trim;
    if T.StartsWith('//') or T.StartsWith('{') then
      Continue;
    var M: TMatch:= TRegEx.Match(T, '\.Params\[\s*(par\w+)\s*\]\.(As\w+)\[I\]\s*:=\s*(.*)$');  // dl:ok regex-created-in-loop@d51e -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
    if not M.Success then
      Continue;
    var F: TMatch:= TRegEx.Match(M.Groups[3].Value, '\b(tbl\w+)\s*\.\s*As\w+');  // dl:ok regex-created-in-loop@ae62 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
    var Fld: string:= '';
    if F.Success then
      Fld:= F.Groups[1].Value.ToLower;
    Result.AddOrSetValue(M.Groups[1].Value.ToLower + '|' + M.Groups[2].Value + '|' + Fld, True);
  end;
end;

function ParamsOf(pSet: TDictionary<string, Boolean>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var K: string in pSet.Keys do
    begin
      var P: string:= K.Split(['|'])[0];
      if not L.Contains(P) then
        L.Add(P);
    end;
    L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

function SetsEqual(pA, pB: TDictionary<string, Boolean>): Boolean;
begin
  Result:= pA.Count = pB.Count;
  if Result then
    for var K: string in pA.Keys do
      if not pB.ContainsKey(K) then
        Exit(False);
end;

function SplitLines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>Reads the known-drift keys (kind '') upper-cased; pErrors counts malformed lines (no reason, unreadable, duplicate).</summary>
function ReadDriftKeys(const pFile: string; out pErrors: Integer): TArray<string>;
begin
  pErrors:= 0;
  Result:= [];
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Line: string in TFile.ReadAllLines(pFile) do
    begin
      if TRegEx.IsMatch(Line, '^\s*(#|$)') then  // dl:ok regex-created-in-loop@f6f9 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
        Continue;
      var M: TMatch:= TRegEx.Match(Line, '^(?:@(?<kind>\w+)\s+)?(?<key>\S+)(?:\s+(?<reason>\S.*?))?\s*$');  // dl:ok regex-created-in-loop@a7a3 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      if not M.Success then
      begin
        Inc(pErrors);
        Continue;
      end;
      var Kind: string:= M.Groups['kind'].Value.ToLower;
      var Key: string:= M.Groups['key'].Value.ToUpper;
      if M.Groups['reason'].Value = '' then
      begin
        Inc(pErrors);
        Continue;
      end;
      if Seen.ContainsKey(Kind + '|' + Key) then
      begin
        Inc(pErrors);
        Continue;
      end;
      Seen.Add(Kind + '|' + Key, True);
      if Kind = '' then
        Result:= Result + [Key];
    end;
  finally
    Seen.Free;
  end;
end;

/// <summary>Classifies every unit of the verb's JSON; returns the "unit:class" keys of hand-edited and diverged ones.</summary>
function DriftKeys(pUnits: TJSONArray; const pCopy: string; out pSame, pNotGen: Integer): TArray<string>;
begin
  Result:= [];
  pSame:= 0;
  pNotGen:= 0;
  for var I: Integer:= 0 to pUnits.Count - 1 do
  begin
    var U: TJSONObject:= pUnits.Items[I] as TJSONObject;
    var Name: string:= U.GetValue<string>('unit');
    if U.GetValue<string>('status') <> 'planned' then
    begin
      Inc(pNotGen);
      Continue;
    end;
    var Gen: TDictionary<string, Boolean>:= TripleSet(SplitLines(U.GetValue<string>('block')));
    var Ex: TDictionary<string, Boolean>:= TripleSet(TFile.ReadAllLines(TPath.Combine(pCopy, Name + '.pas')));
    try
      if SetsEqual(Gen, Ex) then
        Inc(pSame)
      else if ParamsOf(Gen) = ParamsOf(Ex) then
        Result:= Result + [Name + ':hand-edited']
      else
        Result:= Result + [Name + ':diverged'];
    finally
      Ex.Free;
      Gen.Free;
    end;
  end;
end;

function Gate(const pListed, pActual: TArray<string>; out pNew, pStale: string): Boolean;
begin
  pNew:= '';
  pStale:= '';
  var L: TList<string>:= TList<string>.Create;
  var A: TList<string>:= TList<string>.Create;
  try
    for var S: string in pListed do
      L.Add(S.ToUpper);
    for var S: string in pActual do
      A.Add(S.ToUpper);
    for var S: string in A do
      if not L.Contains(S) then
        pNew:= pNew + ' ' + S;  // dl:ok concat-in-loop@c98b -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
    for var S: string in L do
      if not A.Contains(S) then
        pStale:= pStale + ' ' + S;  // dl:ok concat-in-loop@3d38 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
  finally
    A.Free;
    L.Free;
  end;
  Result:= (pNew = '') and (pStale = '');
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);  // dl:ok too-many-exit-points@9270 -- REVIEWED 2026-12-23 LINTSWEEP24: test runner routine: each Exit is a fatal prerequisite bail-out, as the runner returned after a failed check
begin
  var Exe: string:= TDLPaths.EngineExe;
  if not pSeq.Add((Exe <> '') and TFile.Exists(Exe), 'exe not found: ' + Exe, True) then
    Exit;
  if not pSeq.Add(TFile.Exists(TPath.Combine(CORPUS, 'Loader2019.dproj')), 'corpus not found: ' + CORPUS, True) then
    Exit;
  var CorpusCopy: string:= TPath.Combine(pWork, 'corpus');
  TDirectory.CreateDirectory(CorpusCopy);
  for var Pat: string in ['*.pas', '*.dfm', '*.dproj', '*.dpr'] do
    for var F: string in TDirectory.GetFiles(CORPUS, Pat) do
      TFile.Copy(F, TPath.Combine(CorpusCopy, TPath.GetFileName(F)), True);
  var R: TDLProcResult:= TDLProcess.Run(Exe, ['repo', 'gen-param-array', '--project', TPath.Combine(CorpusCopy, 'Loader2019.dproj'), '--all', '--plan',
    '--json', '--progress-form', PROGRESS_FORM], pWork, ENGINE_TIMEOUT_MS);
  var JsonLine: string:= '';
  for var L: string in SplitLines(R.StdOut) do
    if L.StartsWith('{') then
      JsonLine:= L;
  var J: TJSONValue:= nil;
  if JsonLine <> '' then
    J:= TJSONObject.ParseJSONValue(JsonLine);
  try
    var Units: TJSONArray:= nil;
    if J is TJSONObject then
      Units:= TJSONObject(J).GetValue('units') as TJSONArray;
    if not pSeq.Add(Assigned(Units), 'no JSON from the verb (exit ' + IntToStr(R.ExitCode) + '): ' + R.StdErr, True) then
      Exit;
    var DriftFile: string:= TDLPaths.Repo('tests\fieldrepo\paramarray-golden-known-drift.txt');
    if not pSeq.Add(TFile.Exists(DriftFile), 'known-drift file missing: ' + DriftFile, True) then
      Exit;
    var Lib: string:= TDLPaths.Repo('tests\autotest\lib\GoldenDrift.ps1');
    var Ctl: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command', '. ''' + Lib + '''; exit ([int](-not (Test-GoldenDriftControl)))'], pWork);
    if not pSeq.Add(Ctl.ExitCode = 0, 'the known-drift comparison cannot fail: ' + Ctl.Both, True) then
      Exit;
    var Errs: Integer;
    var Listed: TArray<string>:= ReadDriftKeys(DriftFile, Errs);
    if not pSeq.Add(Errs = 0, 'the known-drift file is malformed (' + IntToStr(Errs) + ' bad lines)', True) then
      Exit;
    var Same, NotGen: Integer;
    var Actual: TArray<string>:= DriftKeys(Units, CorpusCopy, Same, NotGen);
    var NewD, Stale: string;
    var Ok: Boolean:= Gate(Listed, Actual, NewD, Stale);
    pSeq.Add(Ok, Format('unlisted drift:%s; stale known-drift entries:%s (%d same, %d known drift, %d not generated)', [NewD, Stale, Same, Length(Actual), NotGen]));
  finally
    J.Free;
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3paramarraygolden');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoParamarrayGoldenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoParamarrayGoldenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoParamarrayGoldenTest.T4e3FieldrepoParamarrayGoldenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoParamarrayGoldenCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoParamarrayGoldenTest);

end.
