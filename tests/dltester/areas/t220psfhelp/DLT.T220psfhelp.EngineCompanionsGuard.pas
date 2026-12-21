unit DLT.T220psfhelp.EngineCompanionsGuard;

/// <summary>Twin of run_engine_companions_guard.ps1: pins tests\autotest\lib\EngineCompanions.ps1 (Initialize-EngineCompanions).</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1. A fake repo (rules\, third_party\dll-win64\, docs\examples\convrules\,
/// src\cli\Win64\Debug\ with a STALE rules\ copy, plus a decoy exe elsewhere) is built in a scratch folder; the helper runs in
/// pwsh children (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt) and the twin checks the return value and the folders after
/// each call. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_engine_companions_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEngineCompanionsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EngineCompanionsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_B = 'B control: stale copy differs from source before the call';
  ID_C1 = 'C decoy exe (not the build output) -> $false';
  ID_C2 = 'C decoy neighbours untouched';
  ID_A1 = 'A build-output exe -> $true';
  ID_A2 = 'A tree-sitter dll staged';
  ID_A3 = 'A casts.castlib staged';
  ID_A4 = 'A sqlite3.dll staged';
  ID_A5 = 'A changed rule refreshed';
  ID_A6 = 'A orphan rule removed';
  ID_A7 = 'A rules mirror equals source set';
  ID_D = 'D second call is idempotent';

procedure Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

function RulesSet(const pDir: string): string;
begin
  var Names: TArray<string>:= [];
  if TDirectory.Exists(pDir) then
    for var F: string in TDirectory.GetFiles(pDir) do
      Names:= Names + [ExtractFileName(F)];
  TArray.Sort<string>(Names);
  Result:= string.Join(',', Names);
end;

function CallInit(const pLib, pExe, pRepo, pSqlite: string): string;
begin
  var R: TDLProcResult:= PsfRunCommand('. ' + PsfQ(pLib) + '; $rc = Initialize-EngineCompanions -Exe ' + PsfQ(pExe)
    + ' -Repo ' + PsfQ(pRepo) + ' -SqliteSrc ' + PsfQ(pSqlite) + '; "RC=$rc"');
  Result:= R.Both;
end;

procedure TDLT220psfhelpEngineCompanionsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfengcomp');
  try
    var Lib: string:= TDLPaths.Repo('tests\autotest\lib\EngineCompanions.ps1');
    var Repo: string:= Fx.P('repo');
    var Ed: string:= TPath.Combine(Repo, 'src\cli\Win64\Debug');
    Put(TPath.Combine(Repo, 'rules\a.scm'), 'new-a');
    Put(TPath.Combine(Repo, 'rules\b.json'), '{}');
    Put(TPath.Combine(Repo, 'third_party\dll-win64\tree-sitter-x.dll'), 'dll');
    Put(TPath.Combine(Repo, 'docs\examples\convrules\casts.castlib'), 'cast');
    var Sq: string:= Fx.P('sqlite3.dll');
    Put(Sq, 'sq');
    var BuildExe: string:= TPath.Combine(Ed, 'drag-lint.exe');
    Put(BuildExe, 'exe');
    Put(TPath.Combine(Ed, 'rules\a.scm'), 'stale-a-longer');
    Put(TPath.Combine(Ed, 'rules\orphan.scm'), 'orphan');
    var Decoy: string:= TPath.Combine(Repo, 'third_party\dll-win64\drag-lint.exe');
    Put(Decoy, 'exe');

    FRec.Add(ID_B, TFile.ReadAllText(TPath.Combine(Ed, 'rules\a.scm')).Trim <> 'new-a', 'stale copy equals source');
    var O1: string:= CallInit(Lib, Decoy, Repo, Sq);
    FRec.Add(ID_C1, O1.Contains('RC=False'), O1);
    FRec.Add(ID_C2, not TFile.Exists(TPath.Combine(Repo, 'third_party\dll-win64\sqlite3.dll'))
      and not TDirectory.Exists(TPath.Combine(Repo, 'third_party\dll-win64\rules')), 'decoy neighbours touched');

    var O2: string:= CallInit(Lib, BuildExe, Repo, Sq);
    FRec.Add(ID_A1, O2.Contains('RC=True'), O2);
    FRec.Add(ID_A2, TFile.Exists(TPath.Combine(Ed, 'tree-sitter-x.dll')));
    FRec.Add(ID_A3, TFile.Exists(TPath.Combine(Ed, 'casts.castlib')));
    FRec.Add(ID_A4, TFile.Exists(TPath.Combine(Ed, 'sqlite3.dll')));
    FRec.Add(ID_A5, TFile.ReadAllText(TPath.Combine(Ed, 'rules\a.scm')).Trim = 'new-a');
    FRec.Add(ID_A6, not TFile.Exists(TPath.Combine(Ed, 'rules\orphan.scm')));
    var Got: string:= RulesSet(TPath.Combine(Ed, 'rules'));
    FRec.Add(ID_A7, Got = 'a.scm,b.json', Got);
    var O3: string:= CallInit(Lib, BuildExe, Repo, Sq);
    FRec.Add(ID_D, O3.Contains('RC=True') and (RulesSet(TPath.Combine(Ed, 'rules')) = 'a.scm,b.json'), O3);
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psfhelpEngineCompanionsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEngineCompanionsGuardTest.EngineCompanionsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('EngineCompanionsCheck', [ID_B, ID_C1, ID_C2, ID_A1, ID_A2, ID_A3, ID_A4, ID_A5, ID_A6, ID_A7, ID_D]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEngineCompanionsGuardTest);

end.
