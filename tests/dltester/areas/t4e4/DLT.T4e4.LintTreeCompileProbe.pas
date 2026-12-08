unit DLT.T4e4.LintTreeCompileProbe;

/// <summary>Twin of run_lint_tree_compile_probe.ps1 (tier 3 of lint-tree): one compile through a generated probe unit, with the re-run after a broken dependent is excluded, each dependent's .dfm staged next to its unit, and findings reported against REAL paths (never the shadow directory).</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1. This runner DOES start a compiler: `lint-tree --compile` makes the engine run dcc64 (the compiler-blocker tag was right for this one, the NOCOMP class was wrong). Both `--compile` calls therefore go through TT4eDcc.GatedRun (DLT.T4e.Dcc: machine-wide semaphore, max 3 dcc, hard timeout), never ungated. The fixture, DB and baseline live in a TDLWorkDir folder; the engine is a spawned engine (TT3.Exe). Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_tree_compile_probe.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4LintTreeCompileProbeTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintTreeCompileProbeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e4.Common;

const
  KEYS: array[0..9] of string = (
  'P1',
  'P2',
  'P3',
  'P4',
  'P5',
  'P6',
  'P7',
  'P8',
  'P9',
  'P10');
  CHECKS: array[0..9] of string = (
  'fixture indexed',
  'baseline captured',
  'lint-tree returned JSON',
  'tier 3 ran',
  'the BROKEN dependent is reported',
  'CONTROL the re-run happened -- ProbeD is reported too',
  'T5: ProbeD fails on its CODE, not on a missing .dfm',
  'no finding points into the shadow directory',
  'the generated probe unit never appears as a finding',
  'NEG unchanged buffer -> tier 3 does not run');

type
  /// <summary>One tier-3 compile finding: file and message.</summary>
  TCompileFind = record
    FileName: string;
    Message: string;
  end;

/// <summary>The findings with ref_kind = compile of a lint-tree JSON document.</summary>
function CompileFinds(pJ: TJSONValue): TArray<TCompileFind>;
begin
  Result:= nil;
  var F: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('findings'));
  if F is TJSONArray then
    for var E: TJSONValue in TJSONArray(F) do
      if SameText(C4Str(E, 'ref_kind'), 'compile') then
      begin
        var Item: TCompileFind;
        Item.FileName:= C4Str(E, 'file');
        Item.Message:= C4Str(E, 'message');
        Result:= Result + [Item];
      end;
end;

function CountFile(const pFinds: TArray<TCompileFind>; const pRx: string): Integer;
begin
  Result:= 0;
  for var F: TCompileFind in pFinds do
    if C4Rx(F.FileName, pRx) then
      Inc(Result);
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4LintTreeCompileProbeTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4LintTreeCompileProbeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4linttreecompileprobe');
  try
    Fx.Put('ProbeB.pas', TT4.L(['unit ProbeB;', 'interface', 'procedure FreeProc;', 'procedure KeepProc;', 'implementation',
      'procedure FreeProc; begin end;', 'procedure KeepProc; begin end;', 'end.']));
    Fx.Put('ProbeA1.pas', TT4.L(['unit ProbeA1;', 'interface', 'implementation', 'uses ProbeB;', 'procedure Go; begin FreeProc; end;', 'end.']));
    Fx.Put('ProbeD.pas', TT4.L(['unit ProbeD;', 'interface', 'implementation', 'uses ProbeB;', '{$R ProbeD.dfm}', 'procedure GoD; begin FreeProc; end;', 'end.']));
    Fx.Put('ProbeD.dfm', TT4.L(['object ProbeDForm: TProbeDForm', 'end']));
    Fx.Put('ProbeProj.dpr', TT4.L(['program ProbeProj;', 'uses', '  ProbeB in ''ProbeB.pas'',', '  ProbeA1 in ''ProbeA1.pas'',', '  ProbeD in ''ProbeD.pas'';', 'begin', 'end.']));
    // buffer: FreeProc removed from BOTH interface and implementation, so ProbeB itself still compiles.
    Fx.Put('buf.pas', TT4.L(['unit ProbeB;', 'interface', 'procedure KeepProc;', 'implementation', 'procedure KeepProc; begin end;', 'end.']));
    var Db: string:= Fx.P('probe.sqlite');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db, '--rebuild']);
    Chk('P1', TFile.Exists(Db), 'no DB');
    var Base: string:= Fx.P('base.json');
    TT3.Go(Fx, ['lint-tree', '--unit', Fx.P('ProbeB.pas'), '--db', Db, '--write-baseline', Base, '--project', Fx.P('ProbeProj.dpr'), '--platform', 'Win64', '--format', 'json']);
    Chk('P2', TFile.Exists(Base), 'no baseline');
    var Raw: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, ['lint-tree', '--unit', Fx.P('ProbeB.pas'), '--db', Db, '--buffer', Fx.P('buf.pas'), '--baseline', Base,
      '--project', Fx.P('ProbeProj.dpr'), '--platform', 'Win64', '--compile', '--format', 'json'], Fx.Work);
    var J: TJSONValue:= TT4.Json(Raw.StdOut);
    try
      Chk('P3', J <> nil, Raw.StdOut);
      var Cc: TArray<TCompileFind>:= CompileFinds(J);
      Chk('P4', C4IsTrue(J, 'compiled'), 'compiled is not true');
      Chk('P5', CountFile(Cc, 'ProbeA1') >= 1, 'ProbeA1 calls FreeProc, which the buffer removed');
      Chk('P6', CountFile(Cc, 'ProbeD') >= 1, 'dcc stops at ProbeA1, so ProbeD is only compiled on the second pass');
      var CodeErr: Boolean:= False;
      var DfmErr: Boolean:= False;
      for var F: TCompileFind in Cc do
      begin
        if C4Rx(F.FileName, 'ProbeD') and C4Rx(F.Message, 'E2003') then
          CodeErr:= True;
        if C4Rx(F.Message, 'F1026') and C4Rx(F.Message, '\.dfm') then
          DfmErr:= True;
      end;
      Chk('P7', CodeErr and not DfmErr, 'ProbeD carries a resource directive; without its .dfm staged it dies F1026 before reaching the real error');
      Chk('P8', CountFile(Cc, 'draglint_tree_') = 0, 'a shadow path cannot be opened by an IDE');
      Chk('P9', CountFile(Cc, 'draglint_probe') = 0, 'the generated probe unit appears as a finding');
    finally
      J.Free;
    end;
    // NEG: an unchanged buffer must not compile anything at all.
    var Raw2: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, ['lint-tree', '--unit', Fx.P('ProbeB.pas'), '--db', Db, '--buffer', Fx.P('ProbeB.pas'), '--baseline', Base,
      '--project', Fx.P('ProbeProj.dpr'), '--platform', 'Win64', '--compile', '--format', 'json'], Fx.Work);
    var J2: TJSONValue:= TT4.Json(Raw2.StdOut);
    try
      Chk('P10', not C4IsTrue(J2, 'compiled'), 'compiling a closure on an unchanged interface burns a core per keystroke');
    finally
      J2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4LintTreeCompileProbeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4LintTreeCompileProbeTest.T1LintTreeCompileProbeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1LintTreeCompileProbeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4LintTreeCompileProbeTest);

end.