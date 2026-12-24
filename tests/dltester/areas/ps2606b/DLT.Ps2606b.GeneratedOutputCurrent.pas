unit DLT.Ps2606b.GeneratedOutputCurrent;

/// <summary>Twin of run_generated_output_current_guard.ps1: `featuregen build --check` renders every ported output (src\cli\DRagLint.CLI.HelpText.pas, the docs\wiki pages, the README / AI-USAGE dl:registry blocks, features\generated) in memory and exits 1 when any file differs on disk, so a hand-edited or stale generated file is caught before the next `featuregen build` silently overwrites it. Positive control on a scratch repo (junctions to the repo folders, a real COPY of src\cli): unedited exits 0, a hand-edited HelpText.pas exits 1 with changed>=1; then the real tree must exit 0.</summary>
/// <remarks>The 3 checks of the runner plus its baseline check (printed only when the unedited scratch copy is already stale), one test case each (the ids are the runner's messages). The runner's GUARD BROKEN exits (featuregen.exe or engine missing, HelpText.pas missing, the control not behaving) fail every check here. featuregen.exe is the tree's own (FEATUREGEN_EXE overrides; rebuilt with build\_build_featuregen_local.bat when missing or older than its sources, as tools\featuregen-ensure.ps1 did); the engine is TDLPaths.EngineExe (DLTESTER_ENGINE_EXE). Junctions are made with mklink /J and removed by RemoveDir (never a recursive delete through them). Category ps2606b.</remarks>

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_generated_output_current_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2606b')]
  TDLPs2606bGeneratedOutputCurrentTest = class
  strict private
    FRec: TS8Rec;
    /// <summary>The whole script; records every id of pDone-tracked checks into FRec.</summary>
    /// <param name="pDone">Ids already recorded (a GUARD BROKEN exit fills in only the others).</param>
    procedure RunAll(pDone: TStrings);
  public
    /// <summary>Runs the control and the real-tree check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GeneratedOutputCurrentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.FeatureGen,
  DLT.WorkDir;

const
  ID_BASE = 'control baseline: the unedited scratch copy exits 0';
  ID_CTL_OK = 'control: unedited scratch repo exits 0';
  ID_CTL_RED = 'control: hand-edited HelpText.pas exits 1';
  ID_REAL = 'featuregen would rewrite nothing (HelpText.pas, wiki pages, README/AI-USAGE blocks, features\generated)';
  HELP = 'src\cli\DRagLint.CLI.HelpText.pas';
  CHECK_LIMIT_MS = 600000;

type
  /// <summary>The runner's Invoke-Check answer.</summary>
  TCheckAnswer = record
    Rc: Integer;
    Changed: Integer;
    Out: string;
  end;

/// <summary>Runs featuregen build --check against pRepoDir (the runner's Invoke-Check).</summary>
/// <param name="pExe">featuregen.exe.</param>
/// <param name="pEngine">The engine whose live surface featuregen reads.</param>
/// <param name="pRepoDir">Repository (or scratch repository) root.</param>
/// <returns>Exit code, the changed= count (-1 when absent) and the trimmed output.</returns>
function InvokeCheck(const pExe, pEngine, pRepoDir: string): TCheckAnswer;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['build', '--check', '--engine', pEngine, '--repo', pRepoDir], '', CHECK_LIMIT_MS);
  Result.Rc:= R.ExitCode;
  Result.Out:= R.Both.Trim;
  var M: TMatch:= TRegEx.Match(Result.Out, 'changed=(\d+)');
  Result.Changed:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

/// <summary>Records every id not yet recorded as failed with the same text (the runner's GUARD BROKEN exit).</summary>
procedure Broken(pRec: TS8Rec; pDone: TStrings; const pMsg: string);
begin
  for var Id: string in [ID_BASE, ID_CTL_OK, ID_CTL_RED, ID_REAL] do
    if pDone.IndexOf(Id) < 0 then
      pRec.Add(Id, False, 'GUARD BROKEN: ' + pMsg);
end;

/// <summary>Records one verdict and remembers its id.</summary>
procedure Put(pRec: TS8Rec; pDone: TStrings; const pId: string; pOk: Boolean; const pDetail: string);
begin
  pDone.Add(pId);
  pRec.Add(pId, pOk, pDetail);
end;

/// <summary>Builds the scratch repo: junctions to every folder of the repo (and of src, except cli), copies of the files, a real copy of src\cli.</summary>
/// <param name="pRepo">Real repo root.</param>
/// <param name="pScratch">Scratch repo root (must not exist).</param>
/// <param name="pLinks">Receives every junction made, for RemoveLinks.</param>
procedure BuildScratch(const pRepo, pScratch: string; pLinks: TList<string>);
begin
  TDirectory.CreateDirectory(TPath.Combine(pScratch, 'src\cli'));
  for var Group: string in ['', 'src'] do
  begin
    var Src: string:= (if Group = '' then pRepo else TPath.Combine(pRepo, Group));
    var Dst: string:= (if Group = '' then pScratch else TPath.Combine(pScratch, Group));
    for var E: string in TDirectory.GetFileSystemEntries(Src) do
    begin
      var Name: string:= ExtractFileName(E);
      if ((Group = '') and MatchText(Name, ['src', '.git'])) or (SameText(Group, 'src') and SameText(Name, 'cli')) then
        Continue;
      var Target: string:= TPath.Combine(Dst, Name);
      if TDirectory.Exists(E) then
      begin
        var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'mklink', '/J', Target, E]);
        if R.ExitCode <> 0 then
          raise EInOutError.Create('mklink /J failed for ' + Target + ': ' + R.Both);
        pLinks.Add(Target);
      end
      else
        TFile.Copy(E, Target);
    end;
  end;
  TDirectory.Copy(TPath.Combine(pRepo, 'src\cli'), TPath.Combine(pScratch, 'src\cli'));
end;

/// <summary>Removes the junctions of the scratch repo (the link only: RemoveDir on a junction never touches its target).</summary>
/// <param name="pLinks">The junctions BuildScratch made.</param>
/// <returns>True when every link is gone; False means the scratch folder must NOT be deleted (a recursive delete could follow the link).</returns>
function RemoveLinks(pLinks: TList<string>): Boolean;
begin
  Result:= True;
  for var L: string in pLinks do
    if (not RemoveDir(L)) and TDirectory.Exists(L) then
      Result:= False;
end;

procedure TDLPs2606bGeneratedOutputCurrentTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1GeneratedOutputCurrentCheck');
  var Done: TStringList:= TStringList.Create;
  try
    RunAll(Done);
  finally
    Done.Free;
  end;
end;

procedure TDLPs2606bGeneratedOutputCurrentTest.RunAll(pDone: TStrings);
begin
  var Repo: string:= TDLPaths.RepoRoot;
  var Why: string:= '';
  var Exe: string:= '';
  try
    Exe:= FeatureGenExe;
  except
    on E: Exception do Why:= E.Message; // a missing exe is a red check with this text, not an abort
  end;
  var Engine: string:= '';
  try
    Engine:= TDLPaths.EngineExe;
  except
    on E: Exception do
      Why:= E.Message;
  end;
  if Exe = '' then
  begin
    Broken(FRec, pDone, Why + ' (build\_build_featuregen_local.bat builds it)');
    Exit;
  end;
  if (Engine = '') or (not TFile.Exists(Engine)) then
  begin
    Broken(FRec, pDone, 'engine not found: ' + Engine + ' ' + Why);
    Exit;
  end;
  if not TFile.Exists(TPath.Combine(Repo, HELP)) then
  begin
    Broken(FRec, pDone, HELP + ' missing under ' + Repo);
    Exit;
  end;
  var Work: string:= TDLWorkDir.New('ps2606b-genout');
  var Links: TList<string>:= TList<string>.Create;
  try
    try
      var Scratch: string:= TPath.Combine(Work, 'repo');
      BuildScratch(Repo, Scratch, Links);
      var Base: TCheckAnswer:= InvokeCheck(Exe, Engine, Scratch);
      if Base.Rc <> 0 then
      begin
        Put(FRec, pDone, ID_BASE, False, '(rc=' + Base.Rc.ToString + '; the real tree is stale, regenerate with featuregen build) ' + Copy(Base.Out, 1, 300));
        Put(FRec, pDone, ID_CTL_OK, False, 'not run: baseline failed');
        Put(FRec, pDone, ID_CTL_RED, False, 'not run: baseline failed');
        Put(FRec, pDone, ID_REAL, False, 'not run: baseline failed');
        Exit;
      end;
      Put(FRec, pDone, ID_BASE, True, '');
      var Hp: string:= TPath.Combine(Scratch, HELP);
      TFile.AppendAllText(Hp, '// hand edit'#13#10, TEncoding.ASCII);
      var Red: TCheckAnswer:= InvokeCheck(Exe, Engine, Scratch);
      if (Red.Rc <> 1) or (Red.Changed < 1) then
      begin
        Broken(FRec, pDone, 'positive control: a hand-edited HelpText.pas gave rc=' + Red.Rc.ToString + ' changed=' + Red.Changed.ToString + ', expected rc=1 changed>=1');
        Exit;
      end;
      Put(FRec, pDone, ID_CTL_OK, True, '(changed=' + Base.Changed.ToString + ')');
      Put(FRec, pDone, ID_CTL_RED, True, '(changed=' + Red.Changed.ToString + ')');
      var Real: TCheckAnswer:= InvokeCheck(Exe, Engine, Repo);
      Put(FRec, pDone, ID_REAL, Real.Rc = 0, '(rc=' + Real.Rc.ToString + ' changed=' + Real.Changed.ToString + ') ' + Copy(Real.Out, 1, 300));
    except
      on E: Exception do
        Broken(FRec, pDone, E.ClassName + ': ' + E.Message);
    end;
  finally
    var Unlinked: Boolean:= RemoveLinks(Links);
    Links.Free;
    if Unlinked then
      TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2606bGeneratedOutputCurrentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2606bGeneratedOutputCurrentTest.T1GeneratedOutputCurrentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GeneratedOutputCurrentCheck', [ID_BASE, ID_CTL_OK, ID_CTL_RED, ID_REAL]);
  TDUnitX.RegisterTestFixture(TDLPs2606bGeneratedOutputCurrentTest);

end.
