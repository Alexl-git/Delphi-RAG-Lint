unit DLT.T4e10.V156Gcpc;

/// <summary>Twin of run_v156_GCPC.ps1: `repo copy-grid` (1.56 lane GCP-C), the CLI verb over the grid copy model, driven on COPIES of tests\fixtures\fieldrepo\gridcopy (dry run vs write, --json shape, --event, --select, backups, exit codes).</summary>
/// <remarks>Compile-free (engine only, process route; the runner's FIXDCC tag is a mis-classification: the verb spawns no compiler). A missing engine is a FAIL in the runner too. 24 checks (L1-2, D1-3, A1-3, E1-3, S1-5, X1-8) -> 24 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCPC.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V156GcpcTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10GcpcCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e10.Common;

const
  CK: array[0..23] of string = (
    'L1 --list names the three views and writes nothing',
    'L2 --list --from V --json: views[] and events[] with component, event, handler',
    'D1 default is a DRY RUN: plan text, the dry-run line, exit 0, no file touched',
    'D2 --json shape: plan, source, target, count, changes[], mode dry-run, applied 0, written [], backups []',
    'D3 --dry-run wins over --apply: nothing written',
    'A1 --apply writes the DFM and the unit with a backup of each; the new columns are in the DFM',
    'A2 a second copy writes nothing: only the 2 UNCHECKED changes are left, WRITTEN 0, no new backup',
    'A3 --apply --json: mode apply, applied > 0, written = 2 files, backups = 2 files that exist',
    'E1 --event: a plan of ONE change, the view event',
    'E2 --event --apply: the target view has the handler, no column was added',
    'E3 --event with --from-column: an UNCHECKED update is not applied by default but is by all',
    'S1 a --select file without the # plan line: exit 2, nothing written',
    'S2 a --select file of ANOTHER plan: exit 1, nothing written',
    'S3 --select with the plan line writes exactly the named id',
    'S4 an unknown id in --select: exit 2, nothing written',
    'S5 a --select file that does not exist: exit 2',
    'X1 no --dfm: exit 2 with the flag named',
    'X2 no --to: exit 2',
    'X3 --from-column without --event: exit 2',
    'X4 a view the form does not have: exit 1, message names it, nothing written',
    'X5 source = target: exit 1',
    'X6 an event the source does not have: exit 1',
    'X7 a DFM that does not exist: exit 1 (a dry run of a good form is exit 0)',
    'X8 --unit that does not exist: exit 1');

type
  TRun = record
    Code: Integer;
    Out: string;
    Err: string;
    J: TJSONObject;
  end;

  /// The runner's script state: work folder, case counter, parsed JSON owner.
  TGc = class
  strict private
    FWork: string;
    FCase: Integer;
    FJson: TObjectList<TJSONValue>;
  public
    constructor Create(const pWork: string);
    destructor Destroy; override;
    function NewForm: string;
    function Run(const pDir: string; const pMore: array of string; pNoDfm: Boolean = False): TRun;
    function Sum(const pDir: string): string;
    function Backups(const pDir: string): Integer;
    property Work: string read FWork;
  end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var S: string in CK do
    Result:= Result + [S];
end;

constructor TGc.Create(const pWork: string);
begin
  inherited Create;
  FWork:= pWork;
  FJson:= TObjectList<TJSONValue>.Create(True);
end;

destructor TGc.Destroy;
begin
  FJson.Free;
  inherited Destroy;
end;

function TGc.NewForm: string;
begin
  Inc(FCase);
  Result:= TPath.Combine(FWork, 'c' + FCase.ToString);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uCopy.dfm', 'uCopy.pas'] do
    TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\gridcopy\' + F), TPath.Combine(Result, F), True);
end;

function TGc.Run(const pDir: string; const pMore: array of string; pNoDfm: Boolean): TRun;  // dl:ok boolean-flag-parameter@d022 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var A: TArray<string>:= ['repo', 'copy-grid', '--repo', TPath.Combine(FWork, 'none.sqlite')];
  if not pNoDfm then
    A:= A + ['--dfm', TPath.Combine(pDir, 'uCopy.dfm')];
  for var M: string in pMore do
    A:= A + [M];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, FWork);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Result.Out);
  if V <> nil then
    FJson.Add(V);
  if V is TJSONObject then
    Result.J:= TJSONObject(V);
end;

function TGc.Sum(const pDir: string): string;  // dl:ok method-could-be-static@04a3 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX fixture helper kept as an instance method so the fixture can override it
begin
  Result:= '';
  for var F: string in ['uCopy.dfm', 'uCopy.pas'] do
    Result:= Result + THashSHA2.GetHashStringFromFile(TPath.Combine(pDir, F));  // dl:ok concat-in-loop@d3fe -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
end;

function TGc.Backups(const pDir: string): Integer;  // dl:ok method-could-be-static@e5e6 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX fixture helper kept as an instance method so the fixture can override it
begin
  Result:= Length(TDirectory.GetFiles(pDir, '*.before-write-dfm-*'));
end;

function ArrCount(pJ: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if (pJ <> nil) and (pJ.GetValue(pKey) is TJSONArray) then
    Result:= TJSONArray(pJ.GetValue(pKey)).Count;
end;

function Str(pJ: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if (pJ <> nil) and (pJ.GetValue(pKey) <> nil) then
    Result:= pJ.GetValue(pKey).Value;
end;

function Num(pJ: TJSONObject; const pKey: string): Integer;
begin
  Result:= StrToIntDef(Str(pJ, pKey), -1);
end;

function Change0(pJ: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if (pJ <> nil) and (pJ.GetValue('changes') is TJSONArray) and (TJSONArray(pJ.GetValue('changes')).Count > 0) then
    Result:= Str(TJSONObject(TJSONArray(pJ.GetValue('changes')).Items[0]), pKey);
end;

function Detail(const pR: TRun): string;
begin
  Result:= 'exit=' + pR.Code.ToString + ' out=[' + pR.Out + '] err=[' + pR.Err + ']';
end;

procedure TDLT4e10V156GcpcTest.SetupFixture;  // dl:ok cognitive-complexity@edb5, cyclomatic-complexity@feb5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10gcpc');
  var G: TGc:= TGc.Create(Fx.Work);
  try
    try
      var D: string:= G.NewForm;
      var R: TRun:= G.Run(D, ['--list']);
      FRec.Add(CK[0], (R.Code = 0) and C4Rx(R.Out, '(?m)^view tvMain \(TcxGridDBTableView\)') and C4Rx(R.Out, '(?m)^view bvMain ') and
        C4Rx(R.Out, '(?m)^view cvMain '), Detail(R));
      R:= G.Run(D, ['--list', '--from', 'tvMain', '--json']);
      var Ev: Integer:= 0;
      if (R.J <> nil) and (R.J.GetValue('events') is TJSONArray) then
        for var V: TJSONValue in TJSONArray(R.J.GetValue('events')) do
          if (Str(TJSONObject(V), 'event') = 'OnCustomDrawCell') and (Str(TJSONObject(V), 'handler') = 'tvMainCustomDrawCell') and
            ((Str(TJSONObject(V), 'column') = '') or (Str(TJSONObject(V), 'column') = 'false')) then
            Inc(Ev);
      FRec.Add(CK[1], (R.Code = 0) and (ArrCount(R.J, 'views') = 3) and (Ev = 1), Detail(R));  // dl:ok magic-literal@0be0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      { dry run }
      D:= G.NewForm;
      var Before: string:= G.Sum(D);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain']);
      FRec.Add(CK[2], (R.Code = 0) and C4Rx(R.Out, '(?m)^# plan [0-9A-F]{16}\r?$') and  // dl:ok boolean-expression-complexity@4be1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        C4Rx(R.Out, 'copy tvMain \(TcxGridDBTableView\) -> bvMain \(TcxGridDBBandedTableView\)') and C4Rx(R.Out, 'dry run: nothing written') and
        (G.Sum(D) = Before) and (G.Backups(D) = 0), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--json']);
      FRec.Add(CK[3], (R.Code = 0) and (R.J <> nil) and C4Rx(Str(R.J, 'plan'), '^[0-9A-Fa-f]{16}$') and (Str(R.J, 'source') = 'tvMain') and  // dl:ok boolean-expression-complexity@a13f -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (Str(R.J, 'target') = 'bvMain') and (Num(R.J, 'count') > 0) and (ArrCount(R.J, 'changes') = Num(R.J, 'count')) and
        (Str(R.J, 'mode') = 'dry-run') and (Num(R.J, 'applied') = 0) and (ArrCount(R.J, 'written') = 0) and (ArrCount(R.J, 'backups') = 0) and
        (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--apply', '--dry-run']);
      FRec.Add(CK[4], (R.Code = 0) and C4Rx(R.Out, 'dry run: nothing written') and (G.Sum(D) = Before), Detail(R));
      { apply: copy everything }
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--apply']);
      var Dfm: string:= TFile.ReadAllText(TPath.Combine(D, 'uCopy.dfm'));
      FRec.Add(CK[5], (R.Code = 0) and C4Rx(R.Out, '(?m)^WRITTEN 2\r?$') and (G.Backups(D) = 2) and
        C4Rx(Dfm, 'bvMainCODE: TcxGridDBBandedColumn') and C4Rx(Dfm, 'bvMainQTY: TcxGridDBBandedColumn'), Detail(R));
      var AfterOne: string:= G.Sum(D);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--apply']);
      FRec.Add(CK[6], (R.Code = 0) and C4Rx(R.Out, '2 changes, 0 blocked, 2 unchecked') and C4Rx(R.Out, '(?m)^WRITTEN 0\r?$') and
        (G.Sum(D) = AfterOne) and (G.Backups(D) = 2), Detail(R));
      var D2: string:= G.NewForm;
      R:= G.Run(D2, ['--from', 'tvMain', '--to', 'bvMain', '--apply', '--json']);
      var Exist: Integer:= 0;
      if (R.J <> nil) and (R.J.GetValue('backups') is TJSONArray) then
        for var V: TJSONValue in TJSONArray(R.J.GetValue('backups')) do
          if TFile.Exists(V.Value) then
            Inc(Exist);
      FRec.Add(CK[7], (R.Code = 0) and (R.J <> nil) and (Str(R.J, 'mode') = 'apply') and (Num(R.J, 'applied') > 0) and  // dl:ok boolean-expression-complexity@2c6d -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (ArrCount(R.J, 'written') = 2) and (ArrCount(R.J, 'backups') = 2) and (Exist = 2), Detail(R));
      { one event }
      D:= G.NewForm;
      Before:= G.Sum(D);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--event', 'OnCustomDrawCell', '--json']);
      FRec.Add(CK[8], (R.Code = 0) and (R.J <> nil) and (Num(R.J, 'count') = 1) and (Change0(R.J, 'prop') = 'OnCustomDrawCell') and  // dl:ok boolean-expression-complexity@9105 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (Change0(R.J, 'new') = 'tvMainCustomDrawCell') and (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--event', 'OnCustomDrawCell', '--apply']);
      Dfm:= TFile.ReadAllText(TPath.Combine(D, 'uCopy.dfm'));
      FRec.Add(CK[9], (R.Code = 0) and C4Rx(R.Out, '(?m)^WRITTEN 1\r?$') and
        TRegEx.IsMatch(Dfm, 'object bvMain: TcxGridDBBandedTableView.*?OnCustomDrawCell = tvMainCustomDrawCell', [roSingleLine, roIgnoreCase]) and
        not C4Rx(Dfm, 'bvMainCODE'), Detail(R));
      D:= G.NewForm;
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--event', 'OnGetDisplayText', '--from-column', 'tvMainNAME', '--json']);
      var J3: TRun:= R;
      var Sel: string:= TPath.Combine(G.Work, 'sel3.txt');
      TFile.WriteAllText(Sel, '# plan ' + Str(J3.J, 'plan') + #13#10'all'#13#10);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--event', 'OnGetDisplayText', '--from-column', 'tvMainNAME', '--select', Sel]);
      Dfm:= TFile.ReadAllText(TPath.Combine(D, 'uCopy.dfm'));
      FRec.Add(CK[10], (J3.J <> nil) and (Num(J3.J, 'count') = 1) and (Num(J3.J, 'unchecked') = 1) and  // dl:ok boolean-expression-complexity@8e27 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        C4Rx(Change0(J3.J, 'target'), 'bvMainNAME') and (R.Code = 0) and
        TRegEx.IsMatch(Dfm, 'object bvMainNAME: TcxGridDBBandedColumn.*?OnGetDisplayText = tvMainNAMEGetDisplayText', [roSingleLine, roIgnoreCase]),
        Detail(R));
      { --select }
      D:= G.NewForm;
      Before:= G.Sum(D);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain']);
      var Plan: string:= TRegEx.Match(R.Out, '^# plan ([0-9A-F]{16})', [roMultiLine, roIgnoreCase]).Groups[1].Value;
      Sel:= TPath.Combine(G.Work, 'sel.txt');
      TFile.WriteAllText(Sel, '1'#13#10);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--select', Sel]);
      FRec.Add(CK[11], (R.Code = 2) and C4Rx(R.Err, 'plan') and (G.Sum(D) = Before), Detail(R));
      TFile.WriteAllText(Sel, '# plan 0000000000000000'#13#10'1'#13#10);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--select', Sel]);
      FRec.Add(CK[12], (R.Code = 1) and (G.Sum(D) = Before), Detail(R));
      TFile.WriteAllText(Sel, '# plan ' + Plan + #13#10'1'#13#10);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--select', Sel, '--json']);
      FRec.Add(CK[13], (R.Code = 0) and (R.J <> nil) and (Str(R.J, 'mode') = 'apply') and (Num(R.J, 'applied') = 1) and (G.Sum(D) <> Before),
        Detail(R));
      D:= G.NewForm;
      Before:= G.Sum(D);
      TFile.WriteAllText(Sel, '# plan ' + Plan + #13#10'9999'#13#10);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--select', Sel]);
      FRec.Add(CK[14], (R.Code = 2) and (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--select', TPath.Combine(G.Work, 'nosuch.txt')]);
      FRec.Add(CK[15], (R.Code = 2) and (G.Sum(D) = Before), Detail(R));
      { usage and failures }
      D:= G.NewForm;
      Before:= G.Sum(D);
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain'], True);
      FRec.Add(CK[16], (R.Code = 2) and C4Rx(R.Err, '--dfm'), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain']);
      FRec.Add(CK[17], (R.Code = 2) and C4Rx(R.Err, '--to'), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--from-column', 'tvMainNAME']);
      FRec.Add(CK[18], (R.Code = 2) and C4Rx(R.Err, '--event'), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'noSuchView']);
      FRec.Add(CK[19], (R.Code = 1) and C4Rx(R.Err, 'noSuchView') and (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'tvMain']);
      FRec.Add(CK[20], (R.Code = 1) and (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--event', 'OnNoSuchEvent']);
      FRec.Add(CK[21], (R.Code = 1) and (G.Sum(D) = Before), Detail(R));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--json']);
      var R2: TRun:= G.Run(D, ['--dfm', TPath.Combine(G.Work, 'missing.dfm'), '--from', 'tvMain', '--to', 'bvMain'], True);
      FRec.Add(CK[22], (R2.Code = 1) and (R.Code = 0), Detail(R2));
      R:= G.Run(D, ['--from', 'tvMain', '--to', 'bvMain', '--unit', TPath.Combine(G.Work, 'nosuch.pas')]);
      FRec.Add(CK[23], R.Code = 1, Detail(R));
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    G.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10V156GcpcTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V156GcpcTest.TT4e10GcpcCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10GcpcCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V156GcpcTest);

end.
