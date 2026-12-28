unit DLT.V311nops.Atoms;

/// <summary>The names that ended VCL programs leave in the atom table of the test station are removed, those of living ones stay.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLGuiStop.ReclaimAtoms.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311AtomsTest = class
  public
    /// <summary>The names of a process and a thread that do not exist go; those of this process stay.</summary>
    [Test]
    procedure OnlyNamesOfEndedProgramsGo;
    /// <summary>A window test as they all begin: it asks for atoms first. The next test runs it in a tester whose table counts as full.</summary>
    [Test]
    procedure AWindowTestAsksFirst;
    /// <summary>A run in which a window test had no atoms ends with exit code 5, the one of a run without a test, although no test failed.</summary>
    [Test]
    procedure ARunWithoutAtomsIsNotGreen;  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.GuiStop,
  DLT.Process;

procedure TV311AtomsTest.OnlyNamesOfEndedProgramsGo;
const
  NOBODY = $7FFFFFF1; // ids are multiples of four
begin
  if TDLGuiStop.Interactive then Assert.Pass('SKIP: the table of the interactive station is not touched; run it with --own-station');
  var Gone: TArray<string>:= [Format('Delphi%.8X', [NOBODY]), Format('ControlOfs%.8X%.8X', [NOBODY, NOBODY]), Format('WndProcPtr%.8X%.8X', [NOBODY, NOBODY])];
  var Kept: TArray<string>:= [Format('Delphi%.8X', [GetCurrentProcessId]), Format('ControlOfs%.8X%.8X', [NOBODY, GetCurrentThreadId]), 'DelphiIsNoNumber'];
  for var Name: string in Gone + Kept do GlobalAddAtom(PChar(Name));
  try
    Assert.IsTrue(TDLGuiStop.ReclaimAtoms >= Length(Gone), 'the count');
    for var Name: string in Gone do Assert.AreEqual(0, Integer(GlobalFindAtom(PChar(Name))), Name);
    for var Name: string in Kept do Assert.AreNotEqual(0, Integer(GlobalFindAtom(PChar(Name))), Name);
  finally
    for var Name: string in Kept do GlobalDeleteAtom(GlobalFindAtom(PChar(Name)));
  end;
end;

procedure TV311AtomsTest.AWindowTestAsksFirst;
var
  Why: string;
begin
  if TDLGuiStop.ShortOfAtoms(Why) then Assert.Pass(Why);
  Assert.AreEqual('', Why);
end;

procedure TV311AtomsTest.ARunWithoutAtomsIsNotGreen;
const
  EXIT_NOT_RUN = 5;
begin
  SetEnvironmentVariable(PLANT_ATOMS_ENV, '1');
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--run:' + QualifiedClassName + '.AWindowTestAsksFirst']);
  finally
    SetEnvironmentVariable(PLANT_ATOMS_ENV, nil);
  end;
  Assert.IsTrue(R.Both.Contains('Tests Failed  : 0'), R.Both);
  Assert.AreEqual(EXIT_NOT_RUN, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdErr.Contains(ATOMS_NOT_RUN), R.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TV311AtomsTest);

end.