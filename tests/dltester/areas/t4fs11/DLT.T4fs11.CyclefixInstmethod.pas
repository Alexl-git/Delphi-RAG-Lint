unit DLT.T4fs11.CyclefixInstmethod;

/// <summary>Twin of run_cyclefix_instmethod.ps1 (plan B2, R2m, lane W6-cyc4; DTEST4F slice 11, 1.68/1.69, under the parity gate): the member hand-over recipe carries INSTANCE methods the consumer calls inside `with ... as TX do` as interface methods, the signature copied verbatim. (a) tests\fixtures\cyclefix\instmethod: Mark and Touch (static), Reset (virtual, default parameter), GetNamePath (override) are mechanical (a1), the leaf interface declares them verbatim (a2), the prose names them (a3), no getter for a method (a4), the follower applies cycle 1 (a5), the class keeps its methods and implements the interface (a6), no cycle remains after a re-index (a7); POSITIVE CONTROLS that must still refuse: (b) a call through the class name (class-method), c1 a class method, d1 an overloaded Mark (with-member), e1 a parameter typed by an enum of the cycle unit (signature-in-cycle), f1 a procedure taken as a method pointer (class-method).</summary>
/// <remarks>Twin of run_cyclefix_instmethod.ps1, check for check (12 labels, loop-free apart from the four refused cases). `cycles --plan` reads class ancestry from the ONE scratch copy of the platform library DB (TS11Lib.Path), never from the real DB; without the library the twin SKIPs exactly as the runner does. Check a5 spawns the follower tools\follow-cycle-plan.ps1 in a pwsh child, as the runner does (PWSH-ALLOW: subject tools\follow-cycle-plan.ps1, unit DLT.T4fs11.CyclefixInstmethod, why: the check asserts the follower's exit code on the plan). The compile and dispatch arms are run_cyclefix_instmethod_dcc.ps1, not this runner. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_instmethod.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixInstmethodTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1InstmethodCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  CRLF = #13#10;
  FileUic = 'DemoUIConnect.pas';
  FileGage = 'DemoGagePort.pas';
  Mechanical = 'by **member hand-over through an extracted interface**';
  IdA1 = 'a1 mechanical by member hand-over';
  IdA2 = 'a2 the leaf interface declares the three methods, signatures verbatim, directives dropped';
  IdA3 = 'a3 the prose names the carried methods';
  IdA4 = 'a4 no getter for a method (no GetMark / GetTouch / GetReset / GetGetNamePath)';
  IdA5 = 'a5 the follower applies cycle 1 (exit 0)';
  IdA6 = 'a6 the class keeps its methods and directives, and implements the interface';
  IdA7 = 'a7 no cycle remains after a re-index';
  IdB1 = 'b1 a call through the class name stays refused: class-method';
  MarkDecl = '    procedure Mark(const pText: string);'#10;
  CaseC1 = 'c1';
  CaseD1 = 'd1';
  CaseE1 = 'e1';
  CaseF1 = 'f1';
  KindClass = 'class-method';
  ReasonC1 = 'line 67 calls `Stamp`, a class method of `TDemoGagePort`';
  ReasonD1 = '`Mark` at line 67 names a member of `TDemoGagePort`';
  ReasonE1 = 'names `TDemoGageUnit`, declared in `demogageport`';
  ReasonF1 = 'line 68 names the method `Touch` without calling it';

type
  /// <summary>One refused positive-control case of the runner's $Cases table.</summary>
  TInstCase = record
    Name: string;
    Kind: string;
    Reason: string;
    Edits: TArray<TEd>;
  end;

function MakeCase(const pName, pKind, pReason: string; const pEdits: TArray<TEd>): TInstCase;
begin
  Result.Name:= pName;
  Result.Kind:= pKind;
  Result.Reason:= pReason;
  Result.Edits:= pEdits;
end;

/// <summary>The runner's $Cases table.</summary>
function Cases: TArray<TInstCase>;
begin
  Result:= [
    MakeCase(CaseC1, KindClass, ReasonC1, [
      TT3s5bTx.Ed(FileGage, MarkDecl, MarkDecl + '    /// <summary>A class method.</summary>'#10'    class procedure Stamp;'#10),
      TT3s5bTx.Ed(FileGage, 'procedure TDemoGagePort.Mark(', 'class procedure TDemoGagePort.Stamp;'#10'begin'#10'end;'#10#10'procedure TDemoGagePort.Mark('),
      TT3s5bTx.Ed(FileUic, '    Mark(InBuf);'#10, '    Stamp;'#10'    Mark(InBuf);'#10)]),
    MakeCase(CaseD1, 'with-member', ReasonD1, [
      TT3s5bTx.Ed(FileGage, MarkDecl, '    procedure Mark(const pText: string); overload;'#10'    /// <summary>An overload.</summary>'#10'    procedure Mark(const pValue: Integer); overload;'#10),
      TT3s5bTx.Ed(FileGage, 'procedure TDemoGagePort.Mark(', 'procedure TDemoGagePort.Mark(const pValue: Integer);'#10'begin'#10'end;'#10#10'procedure TDemoGagePort.Mark(')]),
    MakeCase(CaseE1, 'signature-in-cycle', ReasonE1, [
      TT3s5bTx.Ed(FileGage, 'type'#10'  /// <summary>Stand-in for the gage-port form', 'type'#10'  /// <summary>Units.</summary>'#10'  TDemoGageUnit = (guMm, guInch);'#10#10'  /// <summary>Stand-in for the gage-port form'),
      TT3s5bTx.Ed(FileGage, MarkDecl, '    procedure Mark(const pText: string; pUnit: TDemoGageUnit = guMm);'#10),
      TT3s5bTx.Ed(FileGage, 'procedure TDemoGagePort.Mark(const pText: string);', 'procedure TDemoGagePort.Mark(const pText: string; pUnit: TDemoGageUnit);')]),
    MakeCase(CaseF1, KindClass, ReasonF1, [
      TT3s5bTx.Ed(FileUic, '    FInBuf: string;'#10, '    FInBuf: string;'#10'    FOnTouch: TProc;'#10),
      TT3s5bTx.Ed(FileUic, '    Mark(InBuf);'#10, '    FOnTouch := Touch;'#10)])];
end;

/// <summary>The runner's label of one refused case.</summary>
function CaseId(const pC: TInstCase): string;
begin
  Result:= Format('%s refused: %s (%s)', [pC.Name, pC.Kind, pC.Reason]);
end;

/// <summary>Every check id of the runner in print order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [IdA1, IdA2, IdA3, IdA4, IdA5, IdA6, IdA7, IdB1];
  for var C: TInstCase in Cases do
    Result:= Result + [CaseId(C)];
end;

type
  /// <summary>The runner script over one scratch fixture, one library copy and one recorder.</summary>
  TInstScript = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FMw: TS11Mw;
    FFix: string;
    procedure PartA;
    procedure PartB;
    procedure PartCases;
  public
    /// <summary>Binds the script.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pLib">The library copy.</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>Frees the machinery.</summary>
    destructor Destroy; override;
    /// <summary>The runner's body, check for check.</summary>
    procedure Run;
  end;

constructor TInstScript.Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FMw:= TS11Mw.Create(pFx, pLib);
  FFix:= TDLPaths.Repo('tests\fixtures\cyclefix');
end;

destructor TInstScript.Destroy;
begin
  FMw.Free;
  inherited Destroy;
end;

procedure TInstScript.PartA;
begin
  var Va: TS11Plan:= FMw.Plan(FMw.Variant(TPath.Combine(FFix, 'instmethod'), 'a', []), 'a');
  FRec.Add(IdA1, Va.Ok and (Va.Verdict = 'mechanical') and Va.Text.Contains(Mechanical), Va.Detail);
  FRec.Add(IdA2, Va.Text.Contains('    procedure Mark(const pText: string);' + CRLF + '    procedure Touch;' + CRLF + '    procedure Reset(const pCount: Integer = 1);' + CRLF +
    '    function GetNamePath: string;' + CRLF));
  FRec.Add(IdA3, Va.Text.Contains('calls on it, the signature copied verbatim: Mark(const pText: string), Touch, Reset(const pCount: Integer = 1), GetNamePath: string.'));
  FRec.Add(IdA4, not PsMatch(Va.Text, 'GetMark|GetTouch|GetReset|GetGetNamePath'));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Va.OutFile, 1, TPath.Combine(FFx.Work, 'a'));
  FRec.Add(IdA5, Fo.ExitCode = 0, Fo.Text);
  var Gp: string:= TT3s5.ReadText(TPath.Combine(FFx.Work, 'a\' + FileGage));
  FRec.Add(IdA6, Gp.Contains('TDemoGagePort = class(TComponent, IDemoGagePortSurface)') and Gp.Contains('    procedure Reset(const pCount: Integer = 1); virtual;') and
    Gp.Contains('    function GetNamePath: string; override;'));
  TT3.Go(FFx, ['index', '--project', Va.Dproj, '--db', Va.Db]);
  var After: string:= TT3s5.RunCycles(FFx, Va.Db, 'a-after', []).Text;
  FRec.Add(IdA7, PsMatch(After, 'No circular unit dependencies found\.'), After.Trim.Replace(CRLF, ' | '));
end;

procedure TInstScript.PartB;
begin
  var Vb: TS11Plan:= FMw.Plan(FMw.Variant(TPath.Combine(FFix, 'classmethod'), 'b', []), 'b');
  FRec.Add(IdB1, Vb.Ok and (Vb.Verdict = 'refused') and Vb.Text.Contains('refused: class-method -- line 54 calls `ClassName` through the class `TDemoGagePort`'), Vb.Detail);
end;

procedure TInstScript.PartCases;
begin
  for var C: TInstCase in Cases do
  begin
    var Tag: string:= 'v-' + C.Name;
    var V: TS11Plan:= FMw.Plan(FMw.Variant(TPath.Combine(FFix, 'instmethod'), Tag, C.Edits), Tag);
    FRec.Add(CaseId(C), V.Ok and (V.Verdict = 'refused') and V.HasKind(C.Kind) and V.Text.Contains('refused: ' + C.Kind + ' -- ') and V.Text.Contains(C.Reason),
      V.Detail + ' ok=' + BoolToStr(V.Ok, True));
  end;
end;

procedure TInstScript.Run;
begin
  PartA;
  PartB;
  PartCases;
end;

procedure TDLT4fs11CyclefixInstmethodTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-inst');
  try
    var Script: TInstScript:= TInstScript.Create(Fx, FRec, TS11Lib.Path(True));
    try
      Script.Run;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CyclefixInstmethodTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixInstmethodTest.T1InstmethodCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InstmethodCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixInstmethodTest);

end.
