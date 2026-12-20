unit DLT.V171smallfix.GateRollback;

/// <summary>The compile gate of extract-method and create-enum-helper on a change that really breaks the build: the new name is
/// already taken in the unit. The compile error is reported, exit 1, and the file is byte-identical.</summary>
/// <remarks>No test seam: the clash is in the source (a type with the name the verb is about to declare). Controls: the same call
/// without the clash is written and builds; the clashing text written with --no-compile-gate differs from the original.
/// Fixture tests\fixtures\refactor\narrowparam plus tests\refactor\extractmethod\Basic.pas. Every compiling call holds one
/// TT4eDcc slot. Category v171smallfix.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>Rollback of the two refactorings whose breaking change had no test.</summary>
  [TestFixture]
  [Category('v171smallfix')]
  TDLV171SmallfixGateRollbackTest = class
  strict private
    FFx: TT4e7Fx;
    function BasicPath: string;
    function Extract(const pName: string; const pExtra: array of string): TDLProcResult;
    function EnumHelper(const pExtra: array of string): TDLProcResult;
    procedure StageProject(const pTypes: string);
    procedure AssertRolledBack(const pRun: TDLProcResult; const pBefore: TBytes; const pClash: string);
  public
    /// <summary>Creates the scratch folder; skips the test when RAD Studio is missing.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>extract-method --name of an existing type: rolled back; a free name is written.</summary>
    [Test] procedure ExtractMethodIsRolledBack;
    /// <summary>create-enum-helper where a class already has the helper's name: rolled back; without it the helper is
    /// written.</summary>
    [Test] procedure CreateEnumHelperIsRolledBack;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc;

const
  SUB = 'gr';
  PROJECT = SUB + '\NarrowParam.dproj';
  ENUM_TYPE = '  TColor = (cRed, cGreen, cBlue);'#13#10;
  CLASH_HELPER = '  TColorHelper = class end;'#13#10;
  FREE_NAME = 'Extracted';
  FIRST_LINE = 't := a + 1';

function SameBytes(const pLeft, pRight: TBytes): Boolean;
begin
  Result:= (Length(pLeft) = Length(pRight)) and CompareMem(Pointer(pLeft), Pointer(pRight), Length(pLeft));
end;

procedure TDLV171SmallfixGateRollbackTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v171smallfixgate');
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
end;

procedure TDLV171SmallfixGateRollbackTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV171SmallfixGateRollbackTest.BasicPath: string;
begin
  Result:= FFx.P(SUB + '\Basic.pas');
end;

{ A fresh project whose unit Basic declares pTypes, with its index. }
procedure TDLV171SmallfixGateRollbackTest.StageProject(const pTypes: string);
begin
  FFx.CopyFixture('tests\fixtures\refactor\narrowparam', SUB);
  var Source: string:= TFile.ReadAllText(TDLPaths.Repo('tests\refactor\extractmethod\Basic.pas')).Replace(#13#10, #10);
  Source:= Source.Replace('interface'#10, 'interface'#10'type'#10 + pTypes).Replace(#13#10, #10).Replace(#10, #13#10);
  TFile.WriteAllText(BasicPath, Source, TEncoding.ASCII);
  var Dpr: string:= FFx.P(SUB + '\NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'','#13#10 +
    '  Basic in ''Basic.pas'';'), TEncoding.ASCII);
  Assert.Contains(TFile.ReadAllText(Dpr), 'Basic.pas', 'setup: the program compiles the unit');
  Assert.AreEqual(0, FFx.IndexProj(FFx.P(PROJECT), FFx.P('gr.sqlite'), ['--library-db', 'none']).Code, 'index of the project');
end;

function TDLV171SmallfixGateRollbackTest.Extract(const pName: string; const pExtra: array of string): TDLProcResult;
begin
  var From: Integer:= 0;
  var Source: TArray<string>:= TFile.ReadAllLines(BasicPath);
  for var I: Integer:= 0 to High(Source) do
    if Source[I].Contains(FIRST_LINE) then
      From:= I + 1;
  var Args: TArray<string>:= ['extract-method', '--file', BasicPath, '--from-line', From.ToString, '--to-line',
    (From + 1).ToString, '--name', pName, '--apply'];
  for var Arg: string in pExtra do
    Args:= Args + [Arg];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, FFx.Work);
end;

function TDLV171SmallfixGateRollbackTest.EnumHelper(const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['create-enum-helper', '--qname', 'Basic.TColor', '--db', FFx.P('gr.sqlite'), '--library-db', 'none',
    '--apply'];
  for var Arg: string in pExtra do
    Args:= Args + [Arg];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, FFx.Work);
end;

procedure TDLV171SmallfixGateRollbackTest.AssertRolledBack(const pRun: TDLProcResult; const pBefore: TBytes;
  const pClash: string);
begin
  Assert.AreEqual(1, pRun.ExitCode, pRun.Both);
  Assert.Contains(pRun.Both, 'REFUSED (compile-error)');
  Assert.Contains(pRun.Both, 'Identifier redeclared: ''' + pClash + '''');
  Assert.Contains(pRun.Both, 'rolled back');
  Assert.IsTrue(SameBytes(pBefore, TFile.ReadAllBytes(BasicPath)), 'the file is byte-identical');
end;

procedure TDLV171SmallfixGateRollbackTest.ExtractMethodIsRolledBack;
begin
  StageProject(ENUM_TYPE);
  var Before: TBytes:= TFile.ReadAllBytes(BasicPath);
  var Gate: TArray<string>:= ['--project', FFx.P(PROJECT), '--rsvars', T4E_RSVARS];
  AssertRolledBack(Extract('TColor', Gate), Before, 'TColor');

  var Control: TDLProcResult:= Extract(FREE_NAME, Gate);
  Assert.AreEqual(0, Control.ExitCode, 'control: a free name is written. ' + Control.Both);
  Assert.Contains(TFile.ReadAllText(BasicPath), 'procedure ' + FREE_NAME);

  TFile.WriteAllBytes(BasicPath, Before);
  Assert.AreEqual(0, Extract('TColor', ['--no-compile-gate']).ExitCode, 'control: ungated, the clash is written');
  Assert.IsFalse(SameBytes(Before, TFile.ReadAllBytes(BasicPath)), 'control: a file not rolled back differs');
end;

procedure TDLV171SmallfixGateRollbackTest.CreateEnumHelperIsRolledBack;
begin
  var Gate: TArray<string>:= ['--project', FFx.P(PROJECT), '--rsvars', T4E_RSVARS];
  StageProject(ENUM_TYPE + CLASH_HELPER);
  var Before: TBytes:= TFile.ReadAllBytes(BasicPath);
  AssertRolledBack(EnumHelper(Gate), Before, 'TColorHelper');
  Assert.AreEqual(0, EnumHelper(['--no-compile-gate']).ExitCode, 'control: ungated, the clash is written');
  Assert.IsFalse(SameBytes(Before, TFile.ReadAllBytes(BasicPath)), 'control: a file not rolled back differs');

  StageProject(ENUM_TYPE);
  var Control: TDLProcResult:= EnumHelper(Gate);
  Assert.AreEqual(0, Control.ExitCode, 'control: without the clash the helper is written. ' + Control.Both);
  Assert.Contains(TFile.ReadAllText(BasicPath), 'TColorHelper = record helper for TColor');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171SmallfixGateRollbackTest);

end.