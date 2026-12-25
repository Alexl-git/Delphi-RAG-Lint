unit DLT.T4fs8.MenuDriftGuard;

/// <summary>Twin of run_menu_drift_guard.ps1: `menu-drift` compares the menu a project builds with its registry: an unseeded registry is clean, a deleted entry is exactly one UNREGISTERED, a changed caption one MISSING with "renamed? -&gt; ...", a changed parent one MOVED ("now at ..."), a renamed builder helper changes nothing, a dynamic caption only adds one note, a unit touched after indexing gives exit 3 "stale index", and the real plugin menu (dclDragLintWizard) matches the repo's feature registry.</summary>
/// <remarks>All 9 checks of the runner. Fixture copies of tests\fixtures\menutree are indexed into scratch DBs (the runner does the same). The runner's "real" step reads src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite (kept fresh by tests\battery.bat prepare); the twin indexes the worktree's own dclDragLintWizard.dproj into a scratch DB first (an index can never be stale against the tree it was just built from), so the real DB is never opened. Every call is a spawned engine process. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_menu_drift_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8MenuDriftGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MenuDriftGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  StaleExitCode = 3;

type
  TDriftRun = record
    Exit_: Integer;
    Text: string;
    Missing, Unregistered, Moved, Notes: Integer;
    function Counts: string;
  end;

function TDriftRun.Counts: string;
begin
  Result:= Format('exit=%d missing=%d unregistered=%d moved=%d notes=%d', [Exit_, Missing, Unregistered, Moved, Notes]);
end;

function InvokeDrift(pFx: TC4Fx; const pProj, pDb, pReg: string): TDriftRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['menu-drift', '--project', pProj, '--db', pDb, '--registry', pReg]);
  Result.Exit_:= R.ExitCode;
  Result.Text:= R.Both;
  Result.Missing:= -1;
  Result.Unregistered:= -1;
  Result.Moved:= -1;
  Result.Notes:= -1;
  var M: TMatch:= TRegEx.Match(Result.Text, 'menu-drift: missing=(\d+) unregistered=(\d+) moved=(\d+) notes=(\d+)');
  if M.Success then
  begin
    Result.Missing:= StrToInt(M.Groups[1].Value);
    Result.Unregistered:= StrToInt(M.Groups[2].Value);
    Result.Moved:= StrToInt(M.Groups[3].Value);
    Result.Notes:= StrToInt(M.Groups[4].Value);
  end;
end;

function NoDrift(const pR: TDriftRun): Boolean;
begin
  Result:= (pR.Exit_ = 0) and (pR.Missing = 0) and (pR.Unregistered = 0) and (pR.Moved = 0);
end;

procedure SetRegistryPath(const pRegDir, pEntry, pFrom, pTo: string);
begin
  var F: string:= TPath.Combine(pRegDir, 'entries\' + pEntry + '.json');
  var T: string:= TFile.ReadAllText(F);
  if not T.Contains(pFrom) then raise EArgumentException.Create('seed: ''' + pFrom + ''' not in ' + F);
  TFile.WriteAllText(F, T.Replace(pFrom, pTo), TUTF8Encoding.Create(False));
end;

procedure TDLT4fs8MenuDriftGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1MenuDriftGuardCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-menudriftguard');
  try
    var NewCopy: TFunc<string, string>:= function(pName: string): string
      begin
        Result:= Fx.P(pName);
        Fx.CopyFixture('tests\fixtures\menutree', pName);
      end;
    var IndexCopy: TFunc<string, string>:= function(pDir: string): string
      begin
        Result:= TT4fDb.Guard(pDir + '.sqlite');
        var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(pDir, 'MenuTreeFixture.dproj'), '--db', Result]);
        if R.ExitCode <> 0 then raise EArgumentException.Create('index of ' + pDir + ' failed (exit ' + IntToStr(R.ExitCode) + ')');
      end;

    var Fx1: string:= NewCopy('fx');
    var Db: string:= IndexCopy(Fx1);
    var Proj: string:= TPath.Combine(Fx1, 'MenuTreeFixture.dproj');
    var Base: TDriftRun:= InvokeDrift(Fx, Proj, Db, TPath.Combine(Fx1, 'registry'));
    FRec.Add('negative control: unseeded -> exit 0, missing=0 unregistered=0 moved=0', NoDrift(Base), Base.Counts);

    var Reg1: string:= Fx.P('reg1');
    TDirectory.Copy(TPath.Combine(Fx1, 'registry'), Reg1);
    TFile.Delete(TPath.Combine(Reg1, 'entries\about.json'));
    var R1: TDriftRun:= InvokeDrift(Fx, Proj, Db, Reg1);
    FRec.Add('control 1: entry deleted -> exit 1, exactly one UNREGISTERED', (R1.Exit_ = 1) and (R1.Unregistered = 1) and (R1.Missing = 0) and (R1.Moved = 0) and
      R1.Text.Contains('UNREGISTERED Fixture > About'), R1.Counts);

    var Reg2: string:= Fx.P('reg2');
    TDirectory.Copy(TPath.Combine(Fx1, 'registry'), Reg2);
    SetRegistryPath(Reg2, 'export', 'Fixture > Export Everything', 'Fixture > Export Everything Now');
    var R2: TDriftRun:= InvokeDrift(Fx, Proj, Db, Reg2);
    FRec.Add('control 2: caption changed -> exit 1, exactly one MISSING with renamed?', (R2.Exit_ = 1) and (R2.Missing = 1) and (R2.Unregistered = 0) and (R2.Moved = 0) and
      S8Match(R2.Text, 'renamed\? -> ''Export Everything'''), R2.Counts);

    var Reg3: string:= Fx.P('reg3');
    TDirectory.Copy(TPath.Combine(Fx1, 'registry'), Reg3);
    SetRegistryPath(Reg3, 'about', 'Fixture > About', 'Fixture > Catalog > About');
    var R3: TDriftRun:= InvokeDrift(Fx, Proj, Db, Reg3);
    FRec.Add('control 3: parent changed -> exit 1, exactly one MOVED', (R3.Exit_ = 1) and (R3.Moved = 1) and (R3.Missing = 0) and (R3.Unregistered = 0) and
      S8Match(R3.Text, 'now at Fixture > About'), R3.Counts);

    var Fx4: string:= NewCopy('fx4');
    var B4: string:= TPath.Combine(Fx4, 'MT.Builder.pas');
    TFile.WriteAllText(B4, TRegEx.Replace(TFile.ReadAllText(B4), '\bAddItem\b', 'PutItem'), TEncoding.ASCII);
    var Db4: string:= IndexCopy(Fx4);
    var R4: TDriftRun:= InvokeDrift(Fx, TPath.Combine(Fx4, 'MenuTreeFixture.dproj'), Db4, TPath.Combine(Fx4, 'registry'));
    FRec.Add('control 4: helper renamed -> exit 0, no drift', NoDrift(R4), R4.Counts);

    var Fx5: string:= NewCopy('fx5');
    var B5: string:= TPath.Combine(Fx5, 'MT.Builder.pas');
    var Src5: string:= TFile.ReadAllText(B5);
    if not Src5.Contains('AddItem(Root, ''Open...'', DoOpen);') then raise EArgumentException.Create('seed 5: Open... call not found');
    TFile.WriteAllText(B5, Src5.Replace('AddItem(Root, ''Open...'', DoOpen);', 'AddItem(Root, ParamStr(0), DoOpen);'), TEncoding.ASCII);
    var Db5: string:= IndexCopy(Fx5);
    var R5: TDriftRun:= InvokeDrift(Fx, TPath.Combine(Fx5, 'MenuTreeFixture.dproj'), Db5, TPath.Combine(Fx5, 'registry'));
    FRec.Add('control 5: dynamic caption -> exit 0, missing=0, notes = baseline + 1', (R5.Exit_ = 0) and (R5.Missing = 0) and (Base.Notes >= 0) and (R5.Notes = Base.Notes + 1),
      R5.Counts + ' baseline notes=' + IntToStr(Base.Notes));

    TFile.AppendAllText(TPath.Combine(Fx1, 'MT.Catalog.pas'), #13#10'{ touched by run_menu_drift_guard }', TEncoding.ASCII);
    var Rs: TDriftRun:= InvokeDrift(Fx, Proj, Db, TPath.Combine(Fx1, 'registry'));
    FRec.Add('stale control: touched unit -> exit 3 + stale message', (Rs.Exit_ = StaleExitCode) and S8Match(Rs.Text, 'menu-drift: stale index'), Rs.Counts);

    // the real plugin menu vs the repo's feature registry, on a fresh scratch index of the worktree's own plugin project
    var PlugProj: string:= TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dproj');
    var PlugDb: string:= TT4fDb.Guard(Fx.P('plugin.sqlite'));
    var Pi: TDLProcResult:= TT3.Go(Fx, ['index', '--project', PlugProj, '--db', PlugDb]);
    if (Pi.ExitCode <> 0) or not TFile.Exists(PlugDb) then raise EArgumentException.Create('GUARD BROKEN: the plugin scratch index did not build: ' + Pi.Both);
    var Real: TDriftRun:= InvokeDrift(Fx, PlugProj, PlugDb, TDLPaths.Repo('features'));
    if (Real.Exit_ = StaleExitCode) and S8Match(Real.Text, 'stale index') then raise EArgumentException.Create('GUARD BROKEN: the freshly built plugin index is stale: ' + Real.Text);
    FRec.Add('real: the plugin menu matches the registry (menu-drift exit 0)', Real.Exit_ = 0, Real.Counts + ' ' + S8FirstLineMatching(Real.Text, '^(MISSING|MOVED|UNREGISTERED)'));
    FRec.Finish('run_menu_drift_guard');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8MenuDriftGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8MenuDriftGuardTest.T1MenuDriftGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MenuDriftGuardCheck', ['negative control: unseeded -> exit 0, missing=0 unregistered=0 moved=0', 'control 1: entry deleted -> exit 1, exactly one UNREGISTERED',
    'control 2: caption changed -> exit 1, exactly one MISSING with renamed?', 'control 3: parent changed -> exit 1, exactly one MOVED', 'control 4: helper renamed -> exit 0, no drift',
    'control 5: dynamic caption -> exit 0, missing=0, notes = baseline + 1', 'stale control: touched unit -> exit 3 + stale message',
    'real: the plugin menu matches the registry (menu-drift exit 0)', 'run_menu_drift_guard']);
  TDUnitX.RegisterTestFixture(TDLT4fs8MenuDriftGuardTest);

end.
