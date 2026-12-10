unit DLT.T4e7.GateAdoption;

/// <summary>Twin of run_gate_adoption.ps1: `narrow-param --apply` and `lint --fix --fix-rule redundant-cast --apply` stand
/// down on `shutdown --db` during their after-build (exit 1, tree byte-identical, parked build gone); `lint --fix --fix-rule
/// with-statement` is `unwith` (same plan, --apply needs --project); `extract-method` and `create-enum-helper` write through
/// the compile gate (a dirty baseline is refused with nothing written; --no-compile-gate writes unbuilt).</summary>
/// <remarks>ENGDCC: every engine run that compiles holds one TT4eDcc slot: the stand-down runs start the engine in the background
/// (TT4e7Bg) under a held slot with the runner's FAKE rsvars.bat (parks in a ping on a private loopback address once a .BCK
/// exists), the gated extract-method / create-enum-helper runs go through TT4eDcc.GatedRun. Plan / index / shutdown calls run
/// on the process route (TT4e7Fx). The parked pings are found and stopped through a spawned pwsh (Get-CimInstance, as the
/// runner). rsvars.bat missing -> the runner's SKIP text for every id. 18 checks -> 18 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_gate_adoption.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7GateAdoptionTest = class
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
    procedure TT4e7GateAdoptionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Diagnostics,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e7.Common;

type
  /// <summary>New-Project's result.</summary>
  TGaProj = record
    Dir, Db, Proj, Basic: string;
  end;

  /// <summary>Cancel-Run's result.</summary>
  TGaCancel = record
    Parked: Boolean;
    Ended: Boolean;
    Exit_: Integer;
    Left: Integer;
  end;

const
  FX_ROOT = 'tests\fixtures\refactor\';
  CRLF = #13#10;
  POLL_MS = 250;
  PARK_WAIT_S = 300;
  END_WAIT_S = 60;
  MS_PER_S = 1000;
  HOST_MIN = 2;
  HOST_SPAN = 248;
  MIN_PLAN_LEN = 40;
  SKIP_EXT: array[0..14] of string = ('.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res',
    '.identcache', '.local', '.flag', '.log', '.err', '.out');
  C_N0 = 'N0 setup: the after-build parked';
  C_N1 = 'N1 shutdown stops it: exit 1 (rolled back), not killed';
  C_N2 = 'N2 the tree is byte-identical to before';
  C_N3 = 'N3 the parked build is gone';
  C_R0 = 'R0 setup: the after-build parked';
  C_R1 = 'R1 shutdown stops it: exit 1 (rolled back)';
  C_R2 = 'R2 the tree is byte-identical to before';
  C_U0 = 'U0 control: the unwith plan is a real plan (not an error)';
  C_U1 = 'U1 lint --fix --fix-rule with-statement prints the same plan, same exit';
  C_U2 = 'U2 --apply without --project exits 2 (the gate needs a project), like unwith';
  C_U3 = 'U3 nothing was written';
  C_G1 = 'G1 gated, clean project: exit 0, the method was extracted, a .BCK backup was made';
  C_G2 = 'G2 gated, project does not build: exit 1, REFUSED (dirty-baseline)';
  C_G3 = 'G3 nothing was written';
  C_G4 = 'G4 control: --no-compile-gate writes unbuilt (1.52 GATE2: the gate is the default)';
  C_E1 = 'E1 control: the enum is found and a helper is planned';
  C_E2 = 'E2 gated, project does not build: exit 1, REFUSED (dirty-baseline), nothing written';
  C_E3 = 'E3 control: --no-compile-gate writes the helper unbuilt (1.52 GATE2)';
  NO_MANIFEST_NOTE = '(?m)^drag-lint: warning: no drag-lint\.json found[^\n]*\n?';

function Ids: TArray<string>;
begin
  Result:= [C_N0, C_N1, C_N2, C_N3, C_R0, C_R1, C_R2, C_U0, C_U1, C_U2, C_U3, C_G1, C_G2, C_G3, C_G4, C_E1, C_E2, C_E3];
end;

/// <summary>Tree-Hash: "name|sha1" of every source-like file under pDir (build output and logs skipped), sorted by path.</summary>
function TreeHash(const pDir: string): string;
begin
  var S: TStringList:= TStringList.Create;
  try
    S.Sorted:= False;
    var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
    TArray.Sort<string>(Files);
    for var F: string in Files do
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      var Skip: Boolean:= SameText(TPath.GetFileName(F), 'nul') or
        TRegEx.IsMatch(F, '\\Win64\\|\\Win32\\|\\__history\\|\\__recovery\\', [roIgnoreCase]); // dl:ok hardcoded-absolute-path@dae4 -- REVIEWED 2026-12-06 DTEST4E t4e7: a regex of folder names (Tree-Hash's filter), not a path
      for var X: string in SKIP_EXT do
        if Ext = X then
          Skip:= True;
      if not Skip then
        S.Add(TPath.GetFileName(F) + '|' + TT4e7.Sha1(F));
    end;
    Result:= string.Join(#10, S.ToStringArray);
  finally
    S.Free;
  end;
end;

function NewProject(pFx: TT4e7Fx; const pFixture, pDproj, pTag: string): TGaProj;
begin
  pFx.CopyFixture(FX_ROOT + pFixture, pTag);
  Result.Dir:= pFx.P(pTag);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, pDproj);
  Result.Basic:= '';
  var R: TC4Res:= pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e7.CreateFmt('index %s exit %d', [pTag, R.Code]);
end;

/// <summary>The parked pings (ping.exe naming pHost): counted, and killed when pKill, through a spawned pwsh.</summary>
function Parked(const pHost: string; pKill: Boolean): Integer;  // dl:ok boolean-flag-parameter@cd53 -- REVIEWED 2026-12-06 DTEST4E t4e7: Parked and Stop-Parked of the runner share one query
begin
  var Script: string:= '$p = @(Get-CimInstance Win32_Process -Filter "Name = ''PING.EXE'' OR Name = ''ping.exe''" | ' +
    'Where-Object { "$($_.CommandLine)" -match [regex]::Escape(''' + pHost + ''') }); ';
  if pKill then
    Script:= Script + '$p | ForEach-Object { try { [Diagnostics.Process]::GetProcessById([int]$_.ProcessId).Kill() } catch { } }; ';
  Result:= StrToIntDef(TT4e7.Pwsh(Script + '$p.Count'), -1);
end;

function WaitFor(const pCond: TFunc<Boolean>; pSeconds: Integer): Boolean;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while Sw.ElapsedMilliseconds < pSeconds * MS_PER_S do
  begin
    if pCond() then
      Exit(True);
    Sleep(POLL_MS);
  end;
  Result:= pCond();
end;

/// <summary>Cancel-Run: start the verb with the fake rsvars, wait for its after-build to park, send shutdown --db.</summary>
function CancelRun(pFx: TT4e7Fx; const pTag, pHost: string; const pP: TGaProj; const pArgs: TArray<string>): TGaCancel;
begin
  var Flag: string:= pFx.P(pTag + '-parked.flag');
  var Bat: string:= pFx.P(pTag + '-rsvars.bat');
  TFile.WriteAllText(Bat, '@echo off' + CRLF + 'call "' + T4E_RSVARS + '"' + CRLF + 'if not exist "' + pP.Dir +
    '\*.BCK*" goto :eof' + CRLF + 'echo.> "' + Flag + '"' + CRLF + 'ping -n 300 ' + pHost + ' > nul' + CRLF, TEncoding.ASCII);
  Result.Parked:= False;
  Result.Ended:= False;
  Result.Exit_:= -1;
  Result.Left:= 0;
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-06 DTEST4E t4e7: the reference IS the held gate slot for the backgrounded engine's builds
  var Run: TT4e7Bg:= TT4e7Bg.Create(TDLPaths.EngineExe, pArgs + ['--rsvars', Bat, '--build-timeout', '600'], pFx.Work,
    pFx.P(pTag + '.out'));
  try
    WaitFor(
      function: Boolean
      begin
        Result:= TFile.Exists(Flag) or Run.HasExited;
      end, PARK_WAIT_S);
    if not (TFile.Exists(Flag) and not Run.HasExited) then
    begin
      Run.Kill;
      Parked(pHost, True);
      Exit;
    end;
    Result.Parked:= True;
    pFx.Run(['shutdown', '--db', pP.Db, '--wait', '60']);
    Result.Ended:= Run.WaitFor(END_WAIT_S * MS_PER_S);
    if Result.Ended then
      Result.Exit_:= Run.ExitCode
    else
      Run.Kill;
    Result.Left:= Parked(pHost, False);
    Parked(pHost, True);
  finally
    Run.Free;
    Held:= nil;
  end;
end;

function NewGated(pFx: TT4e7Fx; const pTag: string; pDirty: Boolean): TGaProj;  // dl:ok boolean-flag-parameter@44b5 -- REVIEWED 2026-12-06 DTEST4E t4e7: mirrors New-Gated's [bool]$Dirty
begin
  Result:= NewProject(pFx, 'narrowparam', 'NarrowParam.dproj', pTag);
  Result.Basic:= TPath.Combine(Result.Dir, 'Basic.pas');
  TFile.Copy(TDLPaths.Repo('tests\refactor\extractmethod\Basic.pas'), Result.Basic, True);
  var T: string:= TFile.ReadAllText(Result.Basic).Replace('procedure P(a: Integer);' + CRLF + 'implementation', 'type' + CRLF +
    '  TColor = (cRed, cGreen, cBlue);' + CRLF + 'procedure P(a: Integer);' + CRLF + 'implementation');
  T:= T.Replace('procedure P(a: Integer);'#10'implementation', 'type'#10'  TColor = (cRed, cGreen, cBlue);'#10 +
    'procedure P(a: Integer);'#10'implementation');
  TFile.WriteAllText(Result.Basic, T, TEncoding.ASCII);
  var Dpr: string:= TPath.Combine(Result.Dir, 'NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'',' + CRLF +
    '  Basic in ''Basic.pas'';'), TEncoding.ASCII);
  if pDirty then
  begin
    var Np: string:= TPath.Combine(Result.Dir, 'NpRoot.pas');
    TFile.WriteAllText(Np, 'this is not pascal' + CRLF + TFile.ReadAllText(Np), TEncoding.ASCII);
  end;
  pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
end;

procedure TDLT4e7GateAdoptionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  Randomize;
  var Host: string:= Format('127.%d.%d.%d', [HOST_MIN + Random(HOST_SPAN), HOST_MIN + Random(HOST_SPAN),
    HOST_MIN + Random(HOST_SPAN)]);
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7gateadopt');
  try
    try
      var N: TGaProj:= NewProject(Fx, 'narrowparam', 'NarrowParam.dproj', 'np');
      var NBefore: string:= TreeHash(N.Dir);
      var Cr: TGaCancel:= CancelRun(Fx, 'np', Host, N, ['narrow-param', '--all', '--apply', '--project', N.Proj, '--db', N.Db,
        '--library-db', 'none']);
      FRec.Add(C_N0, Cr.Parked);
      FRec.Add(C_N1, Cr.Parked and Cr.Ended and (Cr.Exit_ = 1), 'exit ' + Cr.Exit_.ToString);
      FRec.Add(C_N2, TreeHash(N.Dir) = NBefore);
      FRec.Add(C_N3, Cr.Parked and (Cr.Left = 0), Cr.Left.ToString + ' left');

      var Rc: TGaProj:= NewProject(Fx, 'redcast', 'RedCast.dproj', 'rc');
      var RBefore: string:= TreeHash(Rc.Dir);
      Cr:= CancelRun(Fx, 'rc', Host, Rc, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--apply', '--project', Rc.Proj,
        '--db', Rc.Db, '--library-db', 'none']);
      FRec.Add(C_R0, Cr.Parked);
      FRec.Add(C_R1, Cr.Parked and Cr.Ended and (Cr.Exit_ = 1), 'exit ' + Cr.Exit_.ToString);
      var RAfter: string:= TreeHash(Rc.Dir);
      FRec.Add(C_R2, RAfter = RBefore, 'before=' + RBefore + ' after=' + RAfter);

      var U: TGaProj:= NewProject(Fx, 'unwith', 'UwDemo.dproj', 'uw');
      var UBefore: string:= TreeHash(U.Dir);
      var UFile: string:= TPath.Combine(U.Dir, 'UwCases.pas');
      { stdout and stderr each end on a line break before the manifest note is dropped (TDLProcResult.Both joins them bare) }
      var ViaUnwith: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['unwith', '--db', U.Db, '--library-db', 'none', '--in',
        UFile, '--plan'], Fx.Work);
      var ViaLint: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint', '--fix', '--fix-rule', 'with-statement', '--db',
        U.Db, '--library-db', 'none', '--in', UFile], Fx.Work);
      var UText: string:= (ViaUnwith.StdOut.TrimRight + #10 + ViaUnwith.StdErr).Replace(CRLF, #10).TrimRight;
      var LText: string:= (ViaLint.StdOut.TrimRight + #10 + ViaLint.StdErr).Replace(CRLF, #10).TrimRight;
      FRec.Add(C_U0, (ViaUnwith.ExitCode = 0) and (Length(UText) > MIN_PLAN_LEN), 'exit ' + ViaUnwith.ExitCode.ToString + '; ' + UText);
      FRec.Add(C_U1, (ViaLint.ExitCode = ViaUnwith.ExitCode) and (TRegEx.Replace(LText, NO_MANIFEST_NOTE, '').TrimRight =
        TRegEx.Replace(UText, NO_MANIFEST_NOTE, '').TrimRight), 'exit ' + ViaLint.ExitCode.ToString + '; ' + LText);
      var U2: TC4Res:= Fx.Run(['lint', '--fix', '--fix-rule', 'with-statement', '--apply', '--db', U.Db, '--library-db', 'none',
        '--in', UFile]);
      FRec.Add(C_U2, U2.Code = 2, 'exit ' + U2.Code.ToString);
      FRec.Add(C_U3, TreeHash(U.Dir) = UBefore);

      var G: TGaProj:= NewGated(Fx, 'g1', False);
      var Lines: TArray<string>:= TFile.ReadAllText(G.Basic).Replace(CRLF, #10).Split([#10]);
      var From: Integer:= 0;
      for var I: Integer:= High(Lines) downto 0 do
        if TRegEx.IsMatch(Lines[I], 't := a \+ 1', [roIgnoreCase]) then
          From:= I + 1;
      var Em: TArray<string>:= ['extract-method', '--from-line', From.ToString, '--to-line', (From + 1).ToString, '--name',
        'Extracted', '--apply'];
      var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Em + ['--file', G.Basic, '--project', G.Proj, '--rsvars',
        T4E_RSVARS], Fx.Work);
      FRec.Add(C_G1, (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(G.Basic), 'procedure Extracted') and
        (Length(TDirectory.GetFiles(G.Dir, 'Basic.pas.BCK*')) >= 1), 'exit ' + R.ExitCode.ToString);

      var D: TGaProj:= NewGated(Fx, 'g2', True);
      var DBefore: string:= TreeHash(D.Dir);
      R:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Em + ['--file', D.Basic, '--project', D.Proj, '--rsvars', T4E_RSVARS], Fx.Work);
      FRec.Add(C_G2, (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(dirty-baseline\)'), 'exit ' + R.ExitCode.ToString + '; ' +
        R.Both);
      FRec.Add(C_G3, TreeHash(D.Dir) = DBefore);
      var G4: TC4Res:= Fx.Run(Em + ['--file', D.Basic, '--no-compile-gate']);
      FRec.Add(C_G4, (G4.Code = 0) and C4Rx(TFile.ReadAllText(D.Basic), 'procedure Extracted'), 'exit ' + G4.Code.ToString);

      var E: TGaProj:= NewGated(Fx, 'e1', True);
      var EBefore: string:= TreeHash(E.Dir);
      R:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['create-enum-helper', '--qname', 'Basic.TColor', '--db', E.Db, '--library-db',
        'none', '--project', E.Proj, '--rsvars', T4E_RSVARS, '--apply'], Fx.Work);
      FRec.Add(C_E1, not C4Rx(R.Both, 'not_found|REFUSED: .*not found'), R.Both);
      FRec.Add(C_E2, (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(dirty-baseline\)') and (TreeHash(E.Dir) = EBefore),
        'exit ' + R.ExitCode.ToString + '; ' + R.Both);
      var E3: TC4Res:= Fx.Run(['create-enum-helper', '--qname', 'Basic.TColor', '--db', E.Db, '--library-db', 'none', '--apply',
        '--no-compile-gate']);
      FRec.Add(C_E3, (E3.Code = 0) and (TreeHash(E.Dir) <> EBefore), 'exit ' + E3.Code.ToString);
    except
      on Ex: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Parked(Host, True);
    Fx.Free;
  end;
end;

procedure TDLT4e7GateAdoptionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7GateAdoptionTest.TT4e7GateAdoptionCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7GateAdoptionCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7GateAdoptionTest);

end.
