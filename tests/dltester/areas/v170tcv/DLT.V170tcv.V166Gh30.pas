unit DLT.V170tcv.V166Gh30;

/// <summary>Twin of run_v166_GH30.ps1 (GH #30, 1.66): `query find-callers` answered "0 caller(s)" with the usages --rw hint for a name no symbol has, the same as for a real routine nobody calls. Now an unknown name says "no symbol &lt;name&gt; in this database" on stderr, drops the usages hint and exits 1; positive controls: a called routine answers (1 callers, exit 0), an uncalled routine keeps the usages hint.</summary>
/// <remarks>Check for check with the runner (2 + 4 x 3 + 1 + 2 = 17 checks). stdout and stderr are kept apart as the runner's Invoke-DL does (TDLProcResult.StdOut / StdErr). The fixture units Ov2 and Use are written by the twin. Category V170tcv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH30.ps1 twin.</summary>
  [TestFixture]
  [Category('V170tcv')]
  TDLV170tcvV166Gh30Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Gh30Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  IdIndex = 'index exits 0';
  IdCtl = 'control: TFoo.Bar --resolved answers 1, exit 0';
  IdJson = 'unknown --json: stdout is []';
  UnknownNames: array[0..3] of string = ('TFoo.Barr --resolved', 'TFooo.Bar --resolved', 'Nope', 'TFooo.Bar');
  UncalledNames: array[0..1] of string = ('Lonely', 'Lonely --resolved');
  SrcOv2 = 'unit Ov2;'#10#10'interface'#10#10'type'#10'  TFoo = class'#10'  public'#10'    procedure Bar;'#10'  end;'#10#10'implementation'#10#10
    + 'procedure TFoo.Bar;'#10'begin'#10'end;'#10#10'end.'#10;
  SrcUse = 'unit Use;'#10#10'interface'#10#10'uses Ov2;'#10#10'type'#10'  TBaz = class'#10'  public'#10'    procedure Bar;'#10'  end;'#10#10
    + 'procedure Run;'#10'procedure Lonely;'#10#10'implementation'#10#10'procedure TBaz.Bar;'#10'begin'#10'end;'#10#10'procedure Lonely;'#10'begin'#10'end;'#10#10
    + 'procedure Run;'#10'var'#10'  F: TFoo;'#10'  Z: TBaz;'#10'begin'#10'  F := TFoo.Create;'#10'  Z := TBaz.Create;'#10'  F.Bar;'#10'  Z.Bar;'#10'end;'#10#10'end.'#10;

function UnknownId(const pCase, pSuffix: string): string;
begin
  Result:= 'unknown ' + pCase + ': ' + pSuffix;
end;

function UncalledId(const pCase: string): string;
begin
  Result:= 'control: uncalled ' + pCase + ' keeps the usages hint';
end;

function AllIds: TArray<string>;
begin
  Result:= [IdIndex, IdCtl];
  for var C: string in UnknownNames do
    Result:= Result + [UnknownId(C, 'says no symbol'), UnknownId(C, 'no usages --rw hint'), UnknownId(C, 'exit 1')];
  Result:= Result + [IdJson];
  for var C: string in UncalledNames do
    Result:= Result + [UncalledId(C)];
end;

function CaseArgs(const pCase, pDb: string): TArray<string>;
begin
  Result:= ['query', 'find-callers', '--name'] + pCase.Split([' ']) + ['--db', pDb];
end;

procedure TDLV170tcvV166Gh30Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170tcv-gh30');
  try
    Fx.Put('src\Ov2.pas', SrcOv2);
    Fx.Put('src\Use.pas', SrcUse);
    var Db: string:= Fx.P('fx.sqlite');
    var R: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(IdIndex, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'TFoo.Bar', '--resolved', '--db', Db]);
    FRec.Add(IdCtl, (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, '1 callers', [roIgnoreCase]), R.StdOut);
    for var C: string in UnknownNames do
    begin
      var Name: string:= C.Split([' '])[0];
      R:= TT3.Go(Fx, CaseArgs(C, Db));
      FRec.Add(UnknownId(C, 'says no symbol'), TRegEx.IsMatch(R.StdErr, 'no symbol ' + TRegEx.Escape(Name) + ' in this database', [roIgnoreCase]), R.StdErr);
      FRec.Add(UnknownId(C, 'no usages --rw hint'), not TRegEx.IsMatch(R.StdErr, 'usages --rw', [roIgnoreCase]), R.StdErr);
      FRec.Add(UnknownId(C, 'exit 1'), R.ExitCode = 1, IntToStr(R.ExitCode));
    end;
    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Nope', '--json', '--db', Db]);
    FRec.Add(IdJson, TRegEx.IsMatch(R.StdOut.Trim, '^\[\s*\]$') and TRegEx.IsMatch(R.StdErr, 'no symbol Nope', [roIgnoreCase]), R.StdOut + R.StdErr);
    for var C: string in UncalledNames do
    begin
      R:= TT3.Go(Fx, CaseArgs(C, Db));
      FRec.Add(UncalledId(C), TRegEx.IsMatch(R.StdErr, 'usages --rw', [roIgnoreCase]) and not TRegEx.IsMatch(R.StdErr, 'no symbol', [roIgnoreCase]), R.StdErr);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcvV166Gh30Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcvV166Gh30Test.T1Gh30Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Gh30Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLV170tcvV166Gh30Test);

end.
