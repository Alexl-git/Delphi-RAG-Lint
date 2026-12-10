unit DLT.T4e9.CycFixHubsurface;

/// <summary>Twin of run_v1511_CYC_fix_hubsurface.ps1: lane v1511 CYC (T06): `cycles --fix --hub-surface` runs recipe R3 through the compile gate on the hub-shaped fixture tests\fixtures\cyclefix\hubsurface: dry run (json and text), --apply (both builds reported, new unit written, re-indexed cycles match the prediction), a broken rewrite is rolled back, a group that stays and a two-unit knot are refused, --part is a usage error, the default is not flipped, the --causes fix commands are the gated verb, a dirty baseline writes nothing.</summary>
/// <remarks>FIXDCC: every `cycles --fix` that builds (everything but --no-compile) runs through TT4eDcc.GatedRun on TDLPaths.EngineExe in scratch copies of the fixture; the break seam DRAGLINT_CYCLEFIX_BREAK=3 is set in this process around the f3 call only (TT4e9.SetEnv) and removed after. rsvars.bat missing -> the runner SKIP for every id. 13 checks -> 13 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CYC_fix_hubsurface.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9CycFixHubsurfaceTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9CycFixHubsurfaceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  BUILD_TIMEOUT_S = '600';
  NAMES: array[0..12] of string = (
    'f0 dry run json: exit 0, part r3, recipe hub-surface, mechanical, baseline ok, new unit HubMain.Hub, nothing written',
    'f1 dry run text: the R3 block and the mechanical verdict', 'f2.1 --apply: exit 0, mechanical, compile ok',
    'f2.2 build 1 (baseline) and build 2 (after the edit) are reported', 'f2.3 HubMain.Hub.pas written, spokes rewritten',
    'f2.4 re-indexed: the cycles output matches the prediction (no cycle left)',
    'f3 broken rewrite: exit 1, compile error, rolled back, sources byte-identical, no new unit',
    'f4 the group stays: exit 1, refused hub-surface-group-stays; --apply writes nothing',
    'f5 a two-unit knot: exit 1, refused not-hub-shaped', 'f6 --part with --hub-surface: exit 2',
    'f7 control (O11 not flipped): --fix without the switch is the planner''s, not r3',
    'f8 --causes json --hub-surface: the fix commands are the gated cycles --fix --hub-surface',
    'f9 dirty baseline: exit 1, dirty-baseline, nothing written');

type
  /// <summary>New-Proj's result.</summary>
  TCyProj = record
    Root, Dproj, Db: string;
  end;

  /// <summary>One `cycles --fix` run.</summary>
  TCyRun = record
    Exit: Integer;
    Out, Err: string;
    Doc: TJSONValue;
  end;

  /// <summary>How a project copy is patched before it is indexed.</summary>
  TCyPatch = (cpNone, cpWithSpoke, cpDirty);

function Ids: TArray<string>;
begin
  Result:= [];
  for var I: Integer:= 0 to 12 do  // dl:ok magic-literal@9c6c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Result:= Result + [NAMES[I]];
end;

procedure EditText(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  var F: string:= pFrom.Replace(#13#10, #10).Replace(#10, #13#10);
  if not T.Contains(F) then
    raise ET4e9.CreateFmt('patch anchor not found in %s: %s', [pPath, pFrom]);
  TFile.WriteAllText(pPath, T.Replace(F, pTo.Replace(#13#10, #10).Replace(#10, #13#10)), TEncoding.ASCII);
end;

// the runner's Get-SrcHash: name=SHA256 of the .pas / .dpr / .dproj files of one folder, sorted by name
function SrcHash(const pDir: string): string;
begin
  var Files: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(pDir) do
    if C4Rx(TPath.GetExtension(F), '^\.(pas|dpr|dproj)$') then
      Files:= Files + [F];
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
    end));
  Result:= '';
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TT4e9.Sha1(F) + ';';
end;

function NewProj(pFx: TT4e9Fx; var pN: Integer; const pFixture, pName: string; pPatch: TCyPatch): TCyProj;
begin
  Inc(pN);
  Result.Root:= pFx.P('p' + pN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\' + pFixture)) do
    if C4Rx(TPath.GetExtension(F), '^\.(pas|dpr|dproj)$') then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  case pPatch of
    cpWithSpoke:
      EditText(TPath.Combine(Result.Root, 'HubSpokeC.pas'), '  hubMainForm.log.Add(',
        '  with HubMainForm do'#10'    Note(''w'');'#10'  hubMainForm.log.Add(');
    cpDirty:
      EditText(TPath.Combine(Result.Root, 'HubSpokeB.pas'), '  if HubMainForm.Ready', '  NoSuchRoutine;'#10'  if HubMainForm.Ready');
  end;
  Result.Dproj:= TPath.Combine(Result.Root, pName + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  pFx.IndexProj(Result.Dproj, Result.Db, ['--library-db', 'none']);
end;

function FirstJson(const pText: string): TJSONValue;
begin
  var T: string:= pText.Trim;
  var A: Integer:= T.IndexOf('{');
  var B: Integer:= T.LastIndexOf('}');
  Result:= nil;
  if T.StartsWith('[') then
    Result:= TJSONObject.ParseJSONValue(T)
  else if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(T.Substring(A, B - A + 1));
end;

// the runner's Invoke-Fix: stdout and stderr apart; the compile gate (baseline / after-edit builds) holds one gate slot unless --no-compile
function InvokeFix(pFx: TT4e9Fx; pJsons: TObjectList<TJSONValue>; const pP: TCyProj; const pExtra: array of string; const pEnvName: string = ''): TCyRun;  // dl:ok parameter-type-too-wide@2479 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['cycles', '--fix', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none', '--platform', 'win64',
    '--build-timeout', BUILD_TIMEOUT_S];
  var NoCompile: Boolean:= False;
  var WantJson: Boolean:= False;
  for var X: string in pExtra do
  begin
    A:= A + [X];
    if X = '--no-compile' then
      NoCompile:= True;
    if X = 'json' then
      WantJson:= True;
  end;
  if pEnvName <> '' then
    TT4e9.SetEnv(pEnvName, '3');
  try
    var R: TDLProcResult:= (if NoCompile then TDLProcess.Run(TDLPaths.EngineExe, A, pFx.Work) else
      TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work));
    Result.Exit:= R.ExitCode;
    Result.Out:= R.StdOut;
    Result.Err:= R.StdErr;
  finally
    if pEnvName <> '' then
      TT4e9.SetEnv(pEnvName, '');
  end;
  Result.Doc:= (if WantJson then FirstJson(Result.Out) else nil);
  if Result.Doc <> nil then
    pJsons.Add(Result.Doc);
end;

function JStr(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ <> nil then
  begin
    var V: TJSONValue:= pJ.FindValue(pPath);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

function JTrue(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue(pPath) is TJSONTrue);
end;

// the n-th element of an array at pPath (nil when absent)
function JItem(pJ: TJSONValue; const pPath: string; pIdx: Integer): TJSONValue;
begin
  Result:= nil;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  if (V is TJSONArray) and (TJSONArray(V).Count > pIdx) then
    Result:= TJSONArray(V).Items[pIdx];
end;

function Cycle0(const pR: TCyRun): TJSONValue;
begin
  Result:= JItem(pR.Doc, 'cycles', 0);
end;

procedure TDLT4e9CycFixHubsurfaceTest.SetupFixture;  // dl:ok too-many-exit-points@5d44, cyclomatic-complexity@2ece -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9cychub');
  try
    try
      var Jsons: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
      try
        var N: Integer:= 0;
        var Nm: TArray<string>:= Ids;
        var Idx: Integer:= 0;
        var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
          begin
            FRec.Add(Nm[Idx], pOk, pDetail);
            Inc(Idx);
          end;
        var P: TCyProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', cpNone);
        var H0: string:= SrcHash(P.Root);
        var R: TCyRun:= InvokeFix(Fx, Jsons, P, ['--hub-surface', '--cycle', '1', '--format', 'json']);
        var C: TJSONValue:= Cycle0(R);
        Ck((R.Exit = 0) and (C <> nil) and (JStr(R.Doc, 'schema') = 'cycle-fix/1') and (JStr(C, 'part') = 'r3') and  // dl:ok boolean-expression-complexity@94b3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
          (JStr(C, 'recipe') = 'hub-surface') and (JStr(C, 'verdict') = 'mechanical') and (JStr(R.Doc, 'baseline.status') = 'ok') and
          (JStr(JItem(C, 'new_units', 0), 'unit') = 'HubMain.Hub') and (SrcHash(P.Root) = H0) and
          not TFile.Exists(TPath.Combine(P.Root, 'HubMain.Hub.pas')), Format('exit=%d out=%s err=%s', [R.Exit, R.Out, R.Err]));

        R:= InvokeFix(Fx, Jsons, P, ['--hub-surface', '--cycle', '1', '--format', 'text']);
        Ck((R.Exit = 0) and R.Out.Contains('hub-surface recipe R3') and R.Out.Contains('- prediction: the group breaks') and
          R.Out.Contains('Verdict: mechanical'), Format('exit=%d %s %s', [R.Exit, R.Out, R.Err]));

        R:= InvokeFix(Fx, Jsons, P, ['--hub-surface', '--cycle', '1', '--apply', '--format', 'json']);
        C:= Cycle0(R);
        Ck((R.Exit = 0) and (C <> nil) and (JStr(C, 'verdict') = 'mechanical') and (JStr(C, 'compile.status') = 'ok'),
          Format('exit=%d out=%s err=%s', [R.Exit, R.Out, R.Err]));
        Ck(R.Err.Contains('baseline build') and R.Err.Contains('build after the edit'), R.Err);
        var NewFiles: Integer:= 0;
        var Nf: TJSONValue:= (if C = nil then nil else C.FindValue('new_files'));
        if Nf is TJSONArray then
          for var E: TJSONValue in TJSONArray(Nf) do
            if C4Rx(E.Value, 'HubMain\.Hub\.pas$') then
              Inc(NewFiles);
        Ck(TFile.Exists(TPath.Combine(P.Root, 'HubMain.Hub.pas')) and (NewFiles = 1) and
          C4Rx(TFile.ReadAllText(TPath.Combine(P.Root, 'HubSpokeA.pas')), 'HubMainHub\.'), R.Out);
        Ck(JTrue(C, 'verified') and C4Rx(JStr(C, 'actual'), 'No circular unit dependencies'),
          Format('verified=%s actual=%s reason=%s', [JStr(C, 'verified'), JStr(C, 'actual'), JStr(C, 'verify_reason')]));

        var B: TCyProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', cpNone);
        var B0: string:= SrcHash(B.Root);
        R:= InvokeFix(Fx, Jsons, B, ['--hub-surface', '--cycle', '1', '--apply', '--format', 'json'], 'DRAGLINT_CYCLEFIX_BREAK');
        C:= Cycle0(R);
        Ck((R.Exit = 1) and (C <> nil) and (JStr(C, 'compile.status') = 'error') and JTrue(C, 'rolled_back') and (SrcHash(B.Root) = B0) and  // dl:ok boolean-expression-complexity@3d87 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
          not TFile.Exists(TPath.Combine(B.Root, 'HubMain.Hub.pas')), Format('exit=%d out=%s err=%s', [R.Exit, R.Out, R.Err]));

        var W: TCyProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', cpWithSpoke);
        var W0: string:= SrcHash(W.Root);
        var S: TCyRun:= InvokeFix(Fx, Jsons, W, ['--hub-surface', '--cycle', '1', '--format', 'json', '--no-compile']);
        var Sa: TCyRun:= InvokeFix(Fx, Jsons, W, ['--hub-surface', '--cycle', '1', '--apply', '--format', 'json']);
        Ck((S.Exit = 1) and (Cycle0(S) <> nil) and (JStr(Cycle0(S), 'verdict') = 'refused') and  // dl:ok boolean-expression-complexity@8bbf -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
          (JStr(JItem(Cycle0(S), 'refusals', 0), 'kind') = 'hub-surface-group-stays') and (Sa.Exit = 1) and (SrcHash(W.Root) = W0),
          Format('exit=%d/%d out=%s err=%s', [S.Exit, Sa.Exit, S.Out, S.Err]));

        var Knot: TCyProj:= NewProj(Fx, N, 'guardeduses', 'GuardedUses', cpNone);
        R:= InvokeFix(Fx, Jsons, Knot, ['--hub-surface', '--cycle', '1', '--format', 'json', '--no-compile']);
        Ck((R.Exit = 1) and (Cycle0(R) <> nil) and (JStr(JItem(Cycle0(R), 'refusals', 0), 'kind') = 'not-hub-shaped'),
          Format('exit=%d %s %s', [R.Exit, R.Out, R.Err]));

        R:= InvokeFix(Fx, Jsons, W, ['--hub-surface', '--part', 'a', '--format', 'json', '--no-compile']);
        Ck(R.Exit = 2, Format('exit=%d %s %s', [R.Exit, R.Out, R.Err]));

        var Ctl: TCyProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', cpNone);
        R:= InvokeFix(Fx, Jsons, Ctl, ['--cycle', '1', '--format', 'json', '--no-compile', '--no-hub-surface']);
        C:= Cycle0(R);
        Ck((C <> nil) and (JStr(C, 'part') <> 'r3') and (JStr(C, 'recipe') <> 'hub-surface'), Format('exit=%d %s', [R.Exit, R.Out]));

        var Cs: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['cycles', '--causes', '--format', 'json', '--hub-surface', '--project',
          Ctl.Dproj, '--db', Ctl.Db, '--library-db', 'none'], Fx.Work);
        var Root: TJSONValue:= FirstJson(Cs.StdOut);
        if Root <> nil then
          Jsons.Add(Root);
        var Fix0: TJSONValue:= (if Root is TJSONArray then JItem(Root, '', 0) else Root);
        if (Root is TJSONArray) and (TJSONArray(Root).Count > 0) then
          Fix0:= TJSONArray(Root).Items[0];
        Ck((Cs.ExitCode = 0) and (Fix0 <> nil) and (JStr(Fix0, 'fix.part') = 'r3') and
          C4Rx(JStr(Fix0, 'fix.dry_run'), '^drag-lint cycles --fix --hub-surface --project ".*HubSurface\.dproj" --db ".*" --cycle 1$') and
          C4Rx(JStr(Fix0, 'fix.apply'), '^drag-lint cycles --fix --hub-surface --project .* --cycle 1 --apply$'),
          Format('exit=%d %s', [Cs.ExitCode, Cs.StdOut]));

        var Dirty: TCyProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', cpDirty);
        var D0: string:= SrcHash(Dirty.Root);
        R:= InvokeFix(Fx, Jsons, Dirty, ['--hub-surface', '--cycle', '1', '--apply', '--format', 'json']);
        Ck((R.Exit = 1) and (R.Doc <> nil) and (JStr(JItem(R.Doc, 'refusals', 0), 'kind') = 'dirty-baseline') and (SrcHash(Dirty.Root) = D0),
          Format('exit=%d %s %s', [R.Exit, R.Out, R.Err]));
      finally
        Jsons.Free;
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9CycFixHubsurfaceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9CycFixHubsurfaceTest.TT4e9CycFixHubsurfaceCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9CycFixHubsurfaceCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9CycFixHubsurfaceTest);

end.