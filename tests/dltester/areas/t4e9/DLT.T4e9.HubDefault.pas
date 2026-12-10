unit DLT.T4e9.HubDefault;

/// <summary>Twin of run_v152_HUB_default.ps1: lane v152 HUB (owner ruling B9b): the hub surface (recipe R3) is the DEFAULT for `cycles --causes --format json`, `cycles --plan --apply` and `cycles --fix` for a group R3 predicts to break; every other group gets exactly the old default and `--no-hub-surface` restores it everywhere; plus the four R3 findings of the 1.51.1 website review (var argument refusal, no ":0" place, accessor block indentation, --help text).</summary>
/// <remarks>Compile-free except r3b: every project is a scratch copy of tests\fixtures\cyclefix\hubsurface / guardeduses; the dry runs use --no-compile, `--plan --apply` writes the R3 unit without a build, and only r3b (`--fix --apply`, the engine compiles) runs through TT4eDcc.GatedRun. rsvars.bat missing -> r3b passes with the runner's SKIP text. 15 checks -> 15 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_HUB_default.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9HubDefaultTest = class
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
    procedure TT4e9HubDefaultCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  System.Math,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  TAIL_LINES = 4;  // dl:ok unused-global@e9c1 -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
  NAMES: array[0..15] of string = (
    'j1 --causes json default = --hub-surface byte for byte (fix.part r3)',
    'j2 control: --no-hub-surface = the planner''s fix object (part is not r3)',
    'j3 a knot: the default = --no-hub-surface byte for byte (its fix commands minus the flag)',
    'x1 --fix default: part r3, recipe hub-surface, = --hub-surface byte for byte',
    'x2 control: --fix --no-hub-surface = the planner (part is not r3)',
    'x3 a knot: --fix default = --no-hub-surface byte for byte (not refused not-hub-shaped)',
    'x4 a hub group R3 cannot break: default --fix = --no-hub-surface byte for byte; --hub-surface still refuses it',
    'x5 --fix --hub-surface --no-hub-surface: exit 2',
    'a1 --plan --apply default writes R3: the same bytes as --hub-surface --apply',
    'a2 control: --plan --apply --no-hub-surface writes nothing',
    'r1 review #1: a hub field passed to a var parameter refuses its spoke at plan time (no write, no E2197 rollback)',
    'r2 review #2: the group refusal names no `:0` place',
    'r3 review #3: the accessor block sits at the class''s section column (2), its members at 4',
    'r3b (dcc) default --fix --apply on the hub group: r3, compile ok, verified',
    'r4 review #4: --help names --no-hub-surface on every cycles line and says nothing of a missing compile gate / switch-by-name',
    'unused');

type
  /// <summary>New-Proj's result.</summary>
  THdProj = record
    Root, Dproj, Db: string;
  end;

  /// <summary>One `cycles` run: stdout (Out), stdout with the project / DB paths masked (Norm), stderr, parsed document.</summary>
  THdRun = record
    Exit: Integer;
    Out, Norm, Err: string;
    Doc: TJSONValue;
  end;

  /// <summary>How a project copy is patched before it is indexed.</summary>
  THdPatch = (hpNone, hpWithSpoke, hpVarArg);

function Ids: TArray<string>;
begin
  Result:= [];
  for var I: Integer:= 0 to 14 do  // dl:ok magic-literal@d4cc -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Result:= Result + [NAMES[I]];
end;

procedure EditText(const pPath, pFrom, pTo: string);  // dl:ok duplicate-code@702a -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  var F: string:= pFrom.Replace(#13#10, #10).Replace(#10, #13#10);
  if not T.Contains(F) then
    raise ET4e9.CreateFmt('patch anchor not found in %s: %s', [pPath, pFrom]);
  TFile.WriteAllText(pPath, T.Replace(F, pTo.Replace(#13#10, #10).Replace(#10, #13#10)), TEncoding.ASCII);
end;

function SrcHash(const pDir: string): string;  // dl:ok duplicate-code@3783 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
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

function NewProj(pFx: TT4e9Fx; var pN: Integer; const pFixture, pName: string; pPatch: THdPatch): THdProj;  // dl:ok duplicate-code@5573 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Inc(pN);
  Result.Root:= pFx.P('p' + pN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\' + pFixture)) do
    if C4Rx(TPath.GetExtension(F), '^\.(pas|dpr|dproj)$') then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  case pPatch of
    hpWithSpoke:
      EditText(TPath.Combine(Result.Root, 'HubSpokeC.pas'), '  hubMainForm.log.Add(',
        '  with HubMainForm do'#10'    Note(''w'');'#10'  hubMainForm.log.Add(');
    hpVarArg:
      EditText(TPath.Combine(Result.Root, 'HubSpokeA.pas'), 'procedure SpokeA;'#10'begin'#10'  Inc(HubMainForm.Counter, 2);',
        'procedure AddTwo(var pN: Integer);'#10'begin'#10'  Inc(pN, 2);'#10'end;'#10#10'procedure SpokeA;'#10'begin'#10'  AddTwo(HubMainForm.Counter);');
  end;
  Result.Dproj:= TPath.Combine(Result.Root, pName + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  pFx.IndexProj(Result.Dproj, Result.Db, ['--library-db', 'none']);
end;

function FirstJson(const pText: string): TJSONValue;  // dl:ok duplicate-code@491b -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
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

// the runner's Invoke-Cycles: stdout and stderr apart; the project / DB paths and the temp-dir number are masked in Norm so two copies compare
function Cycles(pFx: TT4e9Fx; pJsons: TObjectList<TJSONValue>; const pP: THdProj; const pArgs: array of string; pGated: Boolean = False): THdRun;  // dl:ok parameter-type-too-wide@2e85 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['cycles', '--db', pP.Db, '--library-db', 'none'];
  var WantJson: Boolean:= False;
  for var X: string in pArgs do
  begin
    A:= A + [X];
    if X = 'json' then
      WantJson:= True;
  end;
  var R: TDLProcResult:= (if pGated then TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work) else TDLProcess.Run(TDLPaths.EngineExe, A, pFx.Work));
  Result.Exit:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  var N: string:= R.StdOut.Replace(pP.Root, '<P>').Replace(pP.Root.Replace('\', '\\'), '<P>').Replace(pP.Db, '<DB>').Replace(pP.Db.Replace('\', '\\'), '<DB>');
  Result.Norm:= TRegEx.Replace(N, 'draglint_cyclefix_\d+', 'draglint_cyclefix_N');
  Result.Doc:= (if WantJson then FirstJson(Result.Out) else nil);
  if Result.Doc <> nil then
    pJsons.Add(Result.Doc);
end;

function FixArgs(const pP: THdProj; const pExtra: array of string): TArray<string>;
begin
  Result:= ['--fix', '--project', pP.Dproj, '--platform', 'win64', '--build-timeout', '600'];
  for var X: string in pExtra do
    Result:= Result + [X];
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

// the first element of a JSON array root, or the object itself (PowerShell's @($doc)[0])
function Root0(pJ: TJSONValue): TJSONValue;
begin
  Result:= pJ;
  if (pJ is TJSONArray) then
    Result:= (if TJSONArray(pJ).Count > 0 then TJSONArray(pJ).Items[0] else nil);
end;

function Cycle0(const pR: THdRun): TJSONValue;
begin
  Result:= nil;
  var V: TJSONValue:= (if pR.Doc = nil then nil else pR.Doc.FindValue('cycles'));
  if (V is TJSONArray) and (TJSONArray(V).Count > 0) then
    Result:= TJSONArray(V).Items[0];
end;

function MatchLines(const pText, pRx: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, pRx) then
      Result:= Result + [L];
end;

procedure TDLT4e9HubDefaultTest.SetupFixture;  // dl:ok too-many-exit-points@5dd2, cyclomatic-complexity@1c49 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9hubdef');  // dl:ok duplicate-code@638e -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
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
        // j: cycles --causes --format json
        var H: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
        var Jd: THdRun:= Cycles(Fx, Jsons, H, ['--causes', '--format', 'json']);
        var Jh: THdRun:= Cycles(Fx, Jsons, H, ['--causes', '--format', 'json', '--hub-surface']);
        var Jn: THdRun:= Cycles(Fx, Jsons, H, ['--causes', '--format', 'json', '--no-hub-surface']);
        Ck((Jd.Exit = 0) and (Jd.Out = Jh.Out) and (JStr(Root0(Jd.Doc), 'fix.part') = 'r3'),
          Format('exit=%d part=%s', [Jd.Exit, JStr(Root0(Jd.Doc), 'fix.part')]));
        Ck((Jn.Exit = 0) and (Root0(Jn.Doc) <> nil) and (Root0(Jn.Doc).FindValue('fix') <> nil) and (JStr(Root0(Jn.Doc), 'fix.part') <> 'r3'),
          Format('exit=%d part=%s', [Jn.Exit, JStr(Root0(Jn.Doc), 'fix.part')]));
        var K: THdProj:= NewProj(Fx, N, 'guardeduses', 'GuardedUses', hpNone);
        var Kd: THdRun:= Cycles(Fx, Jsons, K, ['--causes', '--format', 'json']);
        var Kn: THdRun:= Cycles(Fx, Jsons, K, ['--causes', '--format', 'json', '--no-hub-surface']);
        // 1.52.3 CYCLES-FIXHINT: the --no-hub-surface fix.dry_run / fix.apply commands carry --no-hub-surface; equal once the flag is taken out (and it must be there)
        Ck((Kd.Exit = Kn.Exit) and C4Rx(Kn.Out, 'cycles --fix --no-hub-surface') and (Kd.Out = Kn.Out.Replace(' --no-hub-surface', '')) and
          (Length(Kd.Out) > 0), Kd.Out + ' // ' + Kn.Out);  // dl:ok length-zero-compare@c25f -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it

        // x: cycles --fix (dry run, --no-compile)
        var Xd: THdRun:= Cycles(Fx, Jsons, H, FixArgs(H, ['--cycle', '1', '--format', 'json', '--no-compile']));
        var Xh: THdRun:= Cycles(Fx, Jsons, H, FixArgs(H, ['--cycle', '1', '--format', 'json', '--no-compile', '--hub-surface']));
        var Xn: THdRun:= Cycles(Fx, Jsons, H, FixArgs(H, ['--cycle', '1', '--format', 'json', '--no-compile', '--no-hub-surface']));
        var Xc: TJSONValue:= Cycle0(Xd);
        Ck((Xd.Exit = 0) and (Xc <> nil) and (JStr(Xc, 'part') = 'r3') and (JStr(Xc, 'recipe') = 'hub-surface') and (Xd.Norm = Xh.Norm),
          Format('exit=%d part=%s out=%s', [Xd.Exit, JStr(Xc, 'part'), Xd.Out.Substring(0, Min(400, Length(Xd.Out)))]));  // dl:ok magic-literal@220c, large-magic-number@220c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        var Nc: TJSONValue:= Cycle0(Xn);
        Ck((Nc <> nil) and (JStr(Nc, 'part') <> 'r3') and (JStr(Nc, 'recipe') <> 'hub-surface'), Format('exit=%d %s', [Xn.Exit, Xn.Out]));
        var Kfd: THdRun:= Cycles(Fx, Jsons, K, FixArgs(K, ['--cycle', '1', '--format', 'json', '--no-compile']));
        var Kfn: THdRun:= Cycles(Fx, Jsons, K, FixArgs(K, ['--cycle', '1', '--format', 'json', '--no-compile', '--no-hub-surface']));
        Ck((Kfd.Exit = Kfn.Exit) and (Kfd.Norm = Kfn.Norm) and not Kfd.Out.Contains('not-hub-shaped'),
          Format('exit=%d/%d %s', [Kfd.Exit, Kfn.Exit, Kfd.Out]));
        var W: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpWithSpoke);
        var Wd: THdRun:= Cycles(Fx, Jsons, W, FixArgs(W, ['--cycle', '1', '--format', 'json', '--no-compile']));
        var Wn: THdRun:= Cycles(Fx, Jsons, W, FixArgs(W, ['--cycle', '1', '--format', 'json', '--no-compile', '--no-hub-surface']));
        var Wh: THdRun:= Cycles(Fx, Jsons, W, FixArgs(W, ['--cycle', '1', '--format', 'json', '--no-compile', '--hub-surface']));
        Ck((Wd.Exit = Wn.Exit) and (Wd.Norm = Wn.Norm) and Wh.Out.Contains('hub-surface-group-stays'),
          Format('exit=%d/%d/%d', [Wd.Exit, Wn.Exit, Wh.Exit]));
        var Bad: THdRun:= Cycles(Fx, Jsons, H, FixArgs(H, ['--cycle', '1', '--no-compile', '--hub-surface', '--no-hub-surface']));
        Ck(Bad.Exit = 2, Format('exit=%d %s', [Bad.Exit, Bad.Err]));

        // a: cycles --plan --apply
        var A1: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
        var A2: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
        var Ad: THdRun:= Cycles(Fx, Jsons, A1, ['--plan', '--cycle', '1', '--apply', '--no-backup']);
        var Ah: THdRun:= Cycles(Fx, Jsons, A2, ['--plan', '--cycle', '1', '--apply', '--no-backup', '--hub-surface']);
        Ck((Ad.Exit = 0) and TFile.Exists(TPath.Combine(A1.Root, 'HubMain.Hub.pas')) and (SrcHash(A1.Root) = SrcHash(A2.Root)),
          Format('exit=%d/%d %s %s', [Ad.Exit, Ah.Exit, Ad.Out.Substring(0, Min(300, Length(Ad.Out))), Ad.Err]));  // dl:ok magic-literal@75ec, large-magic-number@75ec -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        var A3: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
        var A30: string:= SrcHash(A3.Root);
        var An: THdRun:= Cycles(Fx, Jsons, A3, ['--plan', '--cycle', '1', '--apply', '--no-hub-surface']);
        Ck((SrcHash(A3.Root) = A30) and not TFile.Exists(TPath.Combine(A3.Root, 'HubMain.Hub.pas')), 'exit=' + An.Exit.ToString);

        // r: the 1.51.1 website review
        var V: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpVarArg);
        var V0: string:= SrcHash(V.Root);
        var Vt: THdRun:= Cycles(Fx, Jsons, V, FixArgs(V, ['--cycle', '1', '--no-compile', '--hub-surface']));
        Ck((Vt.Exit = 1) and C4Rx(Vt.Out, 'refused `HubSpokeA\.pas`: [a-z-]+ -- line \d+: .*var') and not Vt.Out.Contains('Verdict: mechanical') and
          (SrcHash(V.Root) = V0), Format('exit=%d %s', [Vt.Exit, Vt.Out]));
        var Ws: THdRun:= Cycles(Fx, Jsons, W, FixArgs(W, ['--cycle', '1', '--no-compile', '--hub-surface']));
        var RefLine: string:= string.Join('', MatchLines(Ws.Out, '^\s*- hub-surface-group-stays\b'));
        Ck((RefLine <> '') and not C4Rx(RefLine, ':0\b') and not C4Rx(TRegEx.Split(RefLine, ' -- ')[0], ':\s*$') and
          C4Rx(RefLine, '--no-hub-surface\)'), RefLine);
        var Hc: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
        var Hh: THdRun:= Cycles(Fx, Jsons, Hc, ['--plan', '--cycle', '1', '--apply', '--no-backup', '--hub-surface']);
        var Hub: string:= TFile.ReadAllText(TPath.Combine(Hc.Root, 'HubMain.pas'), TEncoding.ASCII);
        Ck((Hh.Exit = 0) and C4Rx(Hub, #13#10'  private \{ drag-lint cycles --hub-surface') and
          C4Rx(Hub, #13#10'    function HubGetCounter: Integer;'#13#10) and
          C4Rx(Hub, #13#10'  public'#13#10'    procedure AfterConstruction; override;'), 'exit=' + Hh.Exit.ToString);
        if TT4eDcc.Available then
        begin
          var Hd: THdProj:= NewProj(Fx, N, 'hubsurface', 'HubSurface', hpNone);
          var Hf: THdRun:= Cycles(Fx, Jsons, Hd, FixArgs(Hd, ['--cycle', '1', '--apply', '--format', 'json']), True);
          var Hfc: TJSONValue:= Cycle0(Hf);
          Ck((Hf.Exit = 0) and (Hfc <> nil) and (JStr(Hfc, 'part') = 'r3') and (JStr(Hfc, 'compile.status') = 'ok') and JTrue(Hfc, 'verified'),
            Format('exit=%d %s %s', [Hf.Exit, Hf.Out, Hf.Err]));
        end
        else
          Ck(True, 'SKIP r3b: no rsvars.bat');
        var Help: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['cycles', '--help'], Fx.Work);
        var Cyc: TArray<string>:= MatchLines(Help.Both, '^\s*drag-lint cycles\b');
        var Lacking: Integer:= 0;
        for var L: string in Cyc do
          if not C4Rx(L, '--no-hub-surface') then
            Inc(Lacking);
        Ck((Length(Cyc) > 0) and (Lacking = 0) and
          not C4Rx(Help.Both, 'runs no compile gate|no compile gate yet|cannot run R3 yet|needs? the switch by name'), string.Join(#10, Cyc));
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

procedure TDLT4e9HubDefaultTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9HubDefaultTest.TT4e9HubDefaultCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9HubDefaultCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9HubDefaultTest);

end.