unit DLT.T4cs2.IndexNamesNewDb;

/// <summary>Twin of run_index_names_new_db.ps1 (ORM3DB-WRITER): an `index &lt;folder&gt;` with no --db that is about to CREATE a database says so. a) first run, DB absent: a "(new database: this file does not exist yet" note follows the Database: line; b) second run, DB exists: no such note (the note is not printed unconditionally); c) an explicit --db to a new file: no note (the user named it).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). The default DB path of a run without --db depends on where the engine lives, so, as the runner does, the twin copies the engine exe, its DLLs and its rules folder into its own scratch folder and runs THAT copy (never the lane engine itself). Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_names_new_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexNamesNewDbTest = class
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
    procedure T1NamesNewDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_A_LINE = 'a: Database: line present';
  ID_A_NEW = 'a: names the new database';
  ID_B = 'b: second run (DB exists) does not say new';
  ID_C = 'c: explicit --db to a new file is not announced';

/// <summary>The runner's copy of the engine: exe, every *.dll beside it and the rules folder.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <returns>The full path of the copy's drag-lint.exe.</returns>
function CopyEngine(pFx: TC4Fx): string;
begin
  var SrcExe: string:= TT3.Exe;
  var SrcDir: string:= ExtractFilePath(SrcExe);
  var Eng: string:= pFx.P('eng');
  TDirectory.CreateDirectory(Eng);
  Result:= TPath.Combine(Eng, 'drag-lint.exe');
  TFile.Copy(SrcExe, Result, True);
  for var D: string in TDirectory.GetFiles(SrcDir, '*.dll') do
    TFile.Copy(D, TPath.Combine(Eng, ExtractFileName(D)), True);
  if TDirectory.Exists(TPath.Combine(SrcDir, 'rules')) then
    TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), TPath.Combine(Eng, 'rules'));
end;

procedure TDLT4cs2IndexNamesNewDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2newdb');
  try
    var EngExe: string:= CopyEngine(Fx);
    Fx.Put('proj\src\uA.pas', 'unit uA;'#10'interface'#10'implementation'#10'end.'#10);
    var Proj: string:= Fx.P('proj');
    var A: string:= TDLProcess.Run(EngExe, ['index', Proj], Fx.Work).Both;
    FRec.Add(ID_A_LINE, C4Rx(A, '(?m)^Database: '), A);
    FRec.Add(ID_A_NEW, C4Rx(A, '\(new database: this file does not exist yet'), A);
    var B: string:= TDLProcess.Run(EngExe, ['index', Proj], Fx.Work).Both;
    FRec.Add(ID_B, not C4Rx(B, 'new database:'), B);
    var C: string:= TDLProcess.Run(EngExe, ['index', Proj, '--db', Fx.P('named.sqlite')], Fx.Work).Both;
    FRec.Add(ID_C, C4Rx(C, '(?m)^Database: ') and not C4Rx(C, 'new database:'), C);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexNamesNewDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexNamesNewDbTest.T1NamesNewDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NamesNewDbCheck', [ID_A_LINE, ID_A_NEW, ID_B, ID_C]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexNamesNewDbTest);

end.
