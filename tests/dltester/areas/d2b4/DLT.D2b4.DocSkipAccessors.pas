unit DLT.D2b4.DocSkipAccessors;

/// <summary>document --unit skips trivial one-line accessors unless --include-accessors; --qname bypasses the filter (run_doc_skip_accessors.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_skip_accessors.ps1 (21 checks -> 21 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Accessor skipping (twin of run_doc_skip_accessors.ps1).</summary>
  [TestFixture]  // dl:ok god-class@979c -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('d2b4')]
  TDLD2b4DocSkipAccessorsTest = class
  strict private
    FS1: TD4Fx;
    FS1b: TD4Fx;
    FS2: TD4Fx;
    FS3: TD4Fx;
    FS3b: TD4Fx;
    FEc1: Integer;
    FOut1: string;
    FEcJ1b: Integer;
    FJ1b: string;
    FEc2: Integer;
    FEc3: Integer;
    FEcJ3b: Integer;
    FJ3b: string;
    FLines1: TArray<string>;
    FLines2: TArray<string>;
    FLines3: TArray<string>;
    function Stage(const pTag: string): TD4Fx;
    function Above(const pLines: TArray<string>; const pPattern: string): Boolean;
  public
    /// <summary>Runs the five scenarios.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1 exit 0.</summary>
    [Test] procedure S1Exit;
    /// <summary>S1 GetB documented.</summary>
    [Test] procedure S1GetB;
    /// <summary>S1 DoWork documented.</summary>
    [Test] procedure S1DoWork;
    /// <summary>S1 GetA NOT documented.</summary>
    [Test] procedure S1GetANot;
    /// <summary>S1 SetA NOT documented.</summary>
    [Test] procedure S1SetANot;
    /// <summary>S1 summary reports "2 trivial accessor(s) skipped".</summary>
    [Test] procedure S1Summary;
    /// <summary>S1b json: exit 0.</summary>
    [Test] procedure S1bExit;
    /// <summary>S1b json: declCount = 3.</summary>
    [Test] procedure S1bDeclCount;
    /// <summary>S1b json: docCount = 2.</summary>
    [Test] procedure S1bDocCount;
    /// <summary>S1b json: accessorsSkipped = 2.</summary>
    [Test] procedure S1bSkipped;
    /// <summary>S2 exit 0.</summary>
    [Test] procedure S2Exit;
    /// <summary>S2 GetA IS documented via --qname.</summary>
    [Test] procedure S2GetA;
    /// <summary>S3 exit 0.</summary>
    [Test] procedure S3Exit;
    /// <summary>S3 GetA documented.</summary>
    [Test] procedure S3GetA;
    /// <summary>S3 SetA documented.</summary>
    [Test] procedure S3SetA;
    /// <summary>S3 GetB documented.</summary>
    [Test] procedure S3GetB;
    /// <summary>S3 DoWork documented.</summary>
    [Test] procedure S3DoWork;
    /// <summary>S3b json: exit 0.</summary>
    [Test] procedure S3bExit;
    /// <summary>S3b json: declCount = 5.</summary>
    [Test] procedure S3bDeclCount;
    /// <summary>S3b json: docCount = 4.</summary>
    [Test] procedure S3bDocCount;
    /// <summary>S3b json: accessorsSkipped = 0.</summary>
    [Test] procedure S3bSkipped;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

function TDLD2b4DocSkipAccessorsTest.Stage(const pTag: string): TD4Fx;
begin
  Result:= TD4.Stage(pTag, 'uAccessorSkip', [
    'unit uAccessorSkip;', 'interface', 'type', '  TThing = class', '  private', '    FA: Integer;', '    FB: Integer;',
    '    function GetA: Integer;', '    procedure SetA(Value: Integer);', '    function GetB: Integer;', '  public',
    '    property A: Integer read GetA write SetA;', '    property B: Integer read GetB;', '    procedure DoWork;',
    '  end;', 'implementation', 'function TThing.GetA: Integer; begin Result := FA; end;',
    'procedure TThing.SetA(Value: Integer); begin FA := Value; end;', 'function TThing.GetB: Integer;', 'var',
    '  LTemp: Integer;', 'begin', '  LTemp := FB * 2;', '  Result := LTemp + 1;', 'end;', 'procedure TThing.DoWork;',
    'var', '  LVal: Integer;', 'begin', '  LVal := GetA();', '  SetA(LVal + 1);', '  FB := GetB();', 'end;', 'end.']);
end;

function TDLD2b4DocSkipAccessorsTest.Above(const pLines: TArray<string>; const pPattern: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pPattern) then
      Exit((I > 0) and TD1.M(pLines[I - 1], '^\s*///'));
end;

procedure TDLD2b4DocSkipAccessorsTest.SetupFixture;
begin
  FS1:= Stage('acc1');
  FOut1:= TD4.Doc(FS1, ['--unit', FS1.Pas, '--apply', '--no-backup'], FEc1);
  FLines1:= TD1.Lines(TD1.Get(FS1.Pas));
  FS1b:= Stage('acc1b');
  FJ1b:= TD4.Doc(FS1b, ['--unit', FS1b.Pas, '--json'], FEcJ1b);
  FS2:= Stage('acc2');
  TD4.Doc(FS2, ['--qname', 'uAccessorSkip.TThing.GetA', '--apply', '--no-backup'], FEc2);
  FLines2:= TD1.Lines(TD1.Get(FS2.Pas));
  FS3:= Stage('acc3');
  TD4.Doc(FS3, ['--unit', FS3.Pas, '--include-accessors', '--apply', '--no-backup'], FEc3);
  FLines3:= TD1.Lines(TD1.Get(FS3.Pas));
  FS3b:= Stage('acc3b');
  FJ3b:= TD4.Doc(FS3b, ['--unit', FS3b.Pas, '--include-accessors', '--json'], FEcJ3b);
end;

procedure TDLD2b4DocSkipAccessorsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FS1.Work);
  TDLWorkDir.Drop(FS1b.Work);
  TDLWorkDir.Drop(FS2.Work);
  TDLWorkDir.Drop(FS3.Work);
  TDLWorkDir.Drop(FS3b.Work);
end;

procedure TDLD2b4DocSkipAccessorsTest.S1Exit;
begin
  Assert.AreEqual(0, FEc1, 'exit');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1GetB;
begin
  Assert.IsTrue(Above(FLines1, '^\s*function GetB: Integer;\s*$'), 'GetB undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1DoWork;
begin
  Assert.IsTrue(Above(FLines1, '^\s*procedure DoWork;\s*$'), 'DoWork undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1GetANot;
begin
  Assert.IsFalse(Above(FLines1, '^\s*function GetA: Integer;\s*$'), 'GetA documented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1SetANot;
begin
  Assert.IsFalse(Above(FLines1, '^\s*procedure SetA\(Value: Integer\);\s*$'), 'SetA documented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1Summary;
begin
  Assert.IsTrue(TD1.M(FOut1, '2 trivial accessor\(s\) skipped'), FOut1);
end;

procedure TDLD2b4DocSkipAccessorsTest.S1bExit;
begin
  Assert.AreEqual(0, FEcJ1b, 'exit');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1bDeclCount;
begin
  Assert.AreEqual('3', TD1.JField(FJ1b, 'declCount'), 'declCount');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1bDocCount;
begin
  Assert.AreEqual('2', TD1.JField(FJ1b, 'docCount'), 'docCount');
end;

procedure TDLD2b4DocSkipAccessorsTest.S1bSkipped;
begin
  Assert.AreEqual('2', TD1.JField(FJ1b, 'accessorsSkipped'), 'accessorsSkipped');
end;

procedure TDLD2b4DocSkipAccessorsTest.S2Exit;
begin
  Assert.AreEqual(0, FEc2, 'exit');
end;

procedure TDLD2b4DocSkipAccessorsTest.S2GetA;
begin
  Assert.IsTrue(Above(FLines2, '^\s*function GetA: Integer;\s*$'), 'GetA undocumented via --qname');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3Exit;
begin
  Assert.AreEqual(0, FEc3, 'exit');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3GetA;
begin
  Assert.IsTrue(Above(FLines3, '^\s*function GetA: Integer;\s*$'), 'GetA undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3SetA;
begin
  Assert.IsTrue(Above(FLines3, '^\s*procedure SetA\(Value: Integer\);\s*$'), 'SetA undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3GetB;
begin
  Assert.IsTrue(Above(FLines3, '^\s*function GetB: Integer;\s*$'), 'GetB undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3DoWork;
begin
  Assert.IsTrue(Above(FLines3, '^\s*procedure DoWork;\s*$'), 'DoWork undocumented');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3bExit;
begin
  Assert.AreEqual(0, FEcJ3b, 'exit');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3bDeclCount;
begin
  Assert.AreEqual('5', TD1.JField(FJ3b, 'declCount'), 'declCount');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3bDocCount;
begin
  Assert.AreEqual('4', TD1.JField(FJ3b, 'docCount'), 'docCount');
end;

procedure TDLD2b4DocSkipAccessorsTest.S3bSkipped;
begin
  Assert.AreEqual('0', TD1.JField(FJ3b, 'accessorsSkipped'), 'accessorsSkipped');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocSkipAccessorsTest);

end.
