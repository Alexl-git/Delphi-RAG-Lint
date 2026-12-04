unit DLT.T2o1.RaceReaddfm;

/// <summary>Twin of run_v160_RACE_readdfm.ps1 (lane RACE): `repo read-dfm` must not die with "The specified path was not found" when a folder of the project tree it walks for ancestor / module DFMs disappears while it walks. R1 a dangling junction under the project folder; R2 sub-folders created and deleted during 20 reads; R3 a stray project file in the system temp folder is never the project folder; R4 a junction loop is not walked forever.</summary>
/// <remarks>Same checks and expectations as the runner (R1a, R1b, R2, R3c, R3a, R3b, R4a, R4b). The churn is a Delphi thread (the runner's separate powershell process); R1-R3 read in-process (TDLEngine), R3 points the temp variables at its own folder for the read only; R4 is a spawned engine process (TDLProcess, DLTESTER_ENGINE_EXE) with the runner's 60 s limit. Junctions are made with cmd mklink /J and removed with RemoveDirectory before the scratch folder is dropped, so a delete never walks a loop. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_RACE_readdfm.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1RaceReaddfmTest = class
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
    procedure O1RaceReaddfmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.Paths,
  DLT.Process;

const
  Reads = 20;
  ChurnSlots = 40;
  R4TimeoutMs = 60000;
  TailDivisor = 4;
  Ancestor = 'memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmDerived\.tblOrders\)';

type
  /// <summary>Creates and deletes sub folders of a root until stopped (the runner's churn process).</summary>
  TChurn = class(TThread)
  strict private
    FRoot: string;
  protected
    procedure Execute; override;
  public
    /// <summary>Starts the churn over a folder.</summary>
    /// <param name="pRoot">The folder whose sub folders come and go.</param>
    constructor Create(const pRoot: string);
  end;

constructor TChurn.Create(const pRoot: string);
begin
  inherited Create(False);
  FRoot:= pRoot;
end;

procedure TChurn.Execute;
begin
  var I: Integer:= 0;
  while not Terminated do
  begin
    var D: string:= TPath.Combine(FRoot, 'c' + IntToStr(I mod ChurnSlots));
    Inc(I);
    try
      TDirectory.CreateDirectory(TPath.Combine(D, 'a\b'));
    except  // dl:ok try-except-swallowed@bb18 -- REVIEWED 2026-12-04 DTEST2o: the churn races the engine on purpose; a lost race on a folder it creates or deletes is expected and must not stop the churn
      on Exception do
        Sleep(0);
    end;
    try
      TDirectory.Delete(D, True);
    except  // dl:ok try-except-swallowed@bb18 -- REVIEWED 2026-12-04 DTEST2o: the churn races the engine on purpose; a lost race on a folder it creates or deletes is expected and must not stop the churn
      on Exception do
        Sleep(0);
    end;
  end;
end;

/// <summary>A project folder: forms\ with the ancdfm fixture, p.dproj and an empty repository.</summary>
procedure NewProject(pFx: TC4Fx; const pRoot: string; out pDfm, pRepo: string);
begin
  pFx.CopyFixture('tests\fixtures\fieldrepo\ancdfm', pRoot + '\forms');
  TFile.WriteAllText(pFx.P(pRoot + '\p.dproj'), '<Project/>'#13#10);
  pRepo:= pFx.P(pRoot + '\x.dlrepo');
  TDLEngine.Run(['repo', 'init', '--repo', pRepo], pFx.Work);
  pDfm:= pFx.P(pRoot + '\forms\uForm.dfm');
end;

/// <summary>Reads one DFM into a repository in-process; the output has LF line ends.</summary>
function ReadDfm(pFx: TC4Fx; const pRepo, pDfm: string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'], pFx.Work);
  pCode:= R.ExitCode;
  Result:= R.Both.Replace(#13#10, #10);
end;

/// <summary>Makes a directory junction with cmd mklink /J.</summary>
procedure MakeJunction(pFx: TC4Fx; const pLink, pTarget: string);
begin
  TDLProcess.Run('cmd.exe', ['/c', 'mklink', '/J', pLink, pTarget], pFx.Work);
end;

/// <summary>Copies the ancdfm fixture files into two folders: uForm.* to pFormDir, the rest to pOtherDir.</summary>
procedure SplitFixture(const pFormDir, pOtherDir: string);
begin
  TDirectory.CreateDirectory(pFormDir);
  TDirectory.CreateDirectory(pOtherDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\fieldrepo\ancdfm')) do
    TFile.Copy(F, TPath.Combine((if SameText(TPath.GetFileNameWithoutExtension(F), 'uForm') then pFormDir else pOtherDir), TPath.GetFileName(F)), True);
end;

procedure TDLT2o1RaceReaddfmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2oracedfm');
  var Junctions: TArray<string>:= nil;
  var Churn: TChurn:= nil;
  try
    // ---- R1: dangling junction
    var Dfm1, Repo1: string;
    NewProject(Fx, 'r1', Dfm1, Repo1);
    var Target: string:= Fx.P('r1-target');
    TDirectory.CreateDirectory(Target);
    MakeJunction(Fx, Fx.P('r1\gone'), Target);
    Junctions:= Junctions + [Fx.P('r1\gone')];
    TDirectory.Delete(Target);
    var Code: Integer;
    var Out1: string:= ReadDfm(Fx, Repo1, Dfm1, Code);
    FRec.Add('R1a a dangling junction in the project tree: the read runs', (Code = 0) and not Out1.Contains('specified path was not found'), 'exit=' + IntToStr(Code) + #10 + Out1);
    FRec.Add('R1b ... and still follows the ancestor', TRegEx.IsMatch(Out1, Ancestor), Out1);

    // ---- R2: churn
    var Dfm2, Repo2: string;
    NewProject(Fx, 'r2', Dfm2, Repo2);
    Churn:= TChurn.Create(Fx.P('r2'));
    var Bad: string:= '';
    var BadCount: Integer:= 0;
    for var K: Integer:= 1 to Reads do
    begin
      var O: string:= ReadDfm(Fx, Repo2, Dfm2, Code);
      if (Code <> 0) or not TRegEx.IsMatch(O, Ancestor) then
      begin
        Inc(BadCount);
        Bad:= Bad + 'read ' + IntToStr(K) + ' exit=' + IntToStr(Code) + ': ' + O.Substring(Length(O) - Length(O) div TailDivisor) + #10;
      end;
    end;
    Churn.Terminate;
    Churn.WaitFor;
    FreeAndNil(Churn);
    FRec.Add('R2 20 reads while sub-folders come and go: every one runs and follows the ancestor', BadCount = 0, IntToStr(BadCount) + ' bad' + #10 + Bad);

    // ---- R3: a stray project file in the system temp folder is never the project folder
    // Layout: <tmpRoot>\stray.dproj, <tmpRoot>\w\forms\uForm.*, the module DFMs in <tmpRoot>\other (NOT beside the form).
    var TmpRoot: string:= Fx.P('r3tmp');
    SplitFixture(TPath.Combine(TmpRoot, 'w\forms'), TPath.Combine(TmpRoot, 'other'));
    TFile.WriteAllText(TPath.Combine(TmpRoot, 'stray.dproj'), '<Project/>'#13#10);
    var Repo3: string:= Fx.P('r3.dlrepo');
    TDLEngine.Run(['repo', 'init', '--repo', Repo3], Fx.Work);
    var Dfm3: string:= TPath.Combine(TmpRoot, 'w\forms\uForm.dfm');
    var Out3c: string:= ReadDfm(Fx, Repo3, Dfm3, Code);
    FRec.Add('R3c control: stray .dproj two levels up in an ordinary folder: the module beside it IS found', TRegEx.IsMatch(Out3c, Ancestor), Out3c);
    var OldTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok restores the tester's own redirected value after the read; nothing is written there
    var OldTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok restores the tester's own redirected value after the read; nothing is written there
    var Out3a: string;
    var Code3: Integer;
    SetEnvironmentVariable('TEMP', PChar(TmpRoot));
    SetEnvironmentVariable('TMP', PChar(TmpRoot));
    try
      Out3a:= ReadDfm(Fx, Repo3, Dfm3, Code3);
    finally
      SetEnvironmentVariable('TEMP', PChar(OldTemp));
      SetEnvironmentVariable('TMP', PChar(OldTmp));
    end;
    FRec.Add('R3a the same tree with that folder as the system temp folder: the walk stays in the form folder (module not found)', not TRegEx.IsMatch(Out3a, Ancestor), Out3a);
    FRec.Add('R3b ... and the read still runs', Code3 = 0, 'exit=' + IntToStr(Code3));

    // ---- R4: a junction loop
    var R4: string:= Fx.P('r4');
    SplitFixture(TPath.Combine(R4, 'forms'), TPath.Combine(R4, 'mods'));
    TFile.WriteAllText(TPath.Combine(R4, 'p.dproj'), '<Project/>'#13#10);
    MakeJunction(Fx, TPath.Combine(R4, 'mods\loop'), R4);
    Junctions:= Junctions + [TPath.Combine(R4, 'mods\loop')];
    var Repo4: string:= Fx.P('r4.dlrepo');
    TDLEngine.Run(['repo', 'init', '--repo', Repo4], Fx.Work);
    var P: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'read-dfm', '--repo', Repo4, '--dfm', TPath.Combine(R4, 'forms\uForm.dfm'), '--direction', 'dfm-to-repo'], Fx.Work, R4TimeoutMs);
    FRec.Add('R4a a junction loop in the project tree: the read completes within 60 s, exit 0', not P.TimedOut and (P.ExitCode = 0), 'timedOut=' + BoolToStr(P.TimedOut, True) + ' exit=' + IntToStr(P.ExitCode) + ' engine=' + TDLPaths.EngineExe);
    FRec.Add('R4b ... and the module DFM (one real copy, the loop is not walked) is found: ancestor followed', TRegEx.IsMatch(P.StdOut, Ancestor), P.StdOut);
  finally
    if Churn <> nil then
    begin
      Churn.Terminate;
      Churn.WaitFor;
      Churn.Free;
    end;
    for var J: string in Junctions do
      RemoveDirectory(PChar(J));
    Fx.Free;
  end;
end;

procedure TDLT2o1RaceReaddfmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1RaceReaddfmTest.O1RaceReaddfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1RaceReaddfmCheck', ['R1a a dangling junction in the project tree: the read runs', 'R1b ... and still follows the ancestor',
    'R2 20 reads while sub-folders come and go: every one runs and follows the ancestor',
    'R3c control: stray .dproj two levels up in an ordinary folder: the module beside it IS found',
    'R3a the same tree with that folder as the system temp folder: the walk stays in the form folder (module not found)', 'R3b ... and the read still runs',
    'R4a a junction loop in the project tree: the read completes within 60 s, exit 0', 'R4b ... and the module DFM (one real copy, the loop is not walked) is found: ancestor followed']);
  TDUnitX.RegisterTestFixture(TDLT2o1RaceReaddfmTest);

end.
