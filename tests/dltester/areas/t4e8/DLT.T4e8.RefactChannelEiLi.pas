unit DLT.T4e8.RefactChannelEiLi;

/// <summary>Twin of run_refact_channel_ei_li.ps1 (wave 148 RN 9a): `extract-interface --apply` and `lazy-init --apply` open the
/// control channel, so `drag-lint shutdown --db &lt;db&gt;` kills the build they wait on, rolls the written files back and ends the
/// run with exit 1. A fake rsvars.bat (--rsvars) calls the real one and, once a .BCK backup exists in the project folder, parks
/// in a ping on a random loopback address; the cancel lands in the after-build by construction.</summary>
/// <remarks>The whole run of each verb holds one TT4eDcc slot. The engine runs as a background child (TT4e8Bg) in the scratch
/// folder; parked pings are found and killed through a spawned pwsh (Get-CimInstance), as the runner does. Without rsvars.bat
/// the tests pass with a SKIP text. The runner's 10 checks (EI0-EI3, EI-C, LI0-LI3, LI-C) -> 10 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refact_channel_ei_li.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RefactChannelEiLiTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs both verbs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RefactChannelEiLiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Compiler,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

const
  PARK_WAIT_MS = 400000;
  END_WAIT_MS = 60000;
  POLL_MS = 250;
  SETTLE_MS = 500;
  RANDOM_SPAN = 248;
  RANDOM_BASE = 2;
  BUILD_TIMEOUT_S = '600';
  SHUTDOWN_WAIT_S = '60';
  SKIP_TEXT = 'SKIP: no rsvars.bat';
  SKIP_EXT: array[0..13] of string = ('.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res',
    '.identcache', '.local', '.flag', '.log', '.err');
  IDS_ALL: array[0..9] of string = ('EI0 setup: the after-build parked', 'EI1 shutdown stops it: exit 1 (rolled back), not killed',
    'EI2 the tree is byte-identical to before', 'EI3 the parked build is gone',
    'EI-C POSITIVE CONTROL: the same --apply without shutdown writes (exit 0, tree changed)', 'LI0 setup: the after-build parked',
    'LI1 shutdown stops it: exit 1 (rolled back), not killed', 'LI2 the tree is byte-identical to before',
    'LI3 the parked build is gone',
    'LI-C POSITIVE CONTROL: the same --apply without shutdown writes (exit 0, tree changed)');

function Ids: TArray<string>;
begin
  SetLength(Result, Length(IDS_ALL));
  for var I: Integer:= 0 to High(IDS_ALL) do
    Result[I]:= IDS_ALL[I];
end;

/// <summary>The runner's Tree-Hash: name|SHA1 of every file but build output (no times), newline-joined.</summary>
function TreeNames(const pDir: string): string;
begin
  var Rows: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    begin
      var Skip: Boolean:= SameText(TPath.GetFileName(F), 'nul') or F.Contains('\Win64\') or F.Contains('\Win32\') or
        F.Contains('\__history\') or F.Contains('\__recovery\');
      for var X: string in SKIP_EXT do
        if LowerCase(TPath.GetExtension(F)) = X then
          Skip:= True;
      if Skip then
        Continue;
      var H: THashSHA1:= THashSHA1.Create;
      H.Update(TFile.ReadAllBytes(F));
      Rows.Add(F + '|' + H.HashAsString);
    end;
    Rows.Sort;
    Result:= string.Join(#10, Rows.ToArray);
  finally
    Rows.Free;
  end;
end;

/// <summary>Pings parked on the host: counts them (and kills them when pKill).</summary>
function Parked(const pHost: string; pKill: Boolean): Integer;
begin
  var Script: string:= '$p = @(Get-CimInstance Win32_Process -Filter "Name = ''PING.EXE''" | Where-Object { "$($_.CommandLine)" -match [regex]::Escape(''' +
    pHost + ''') }); ' + (if pKill then 'foreach ($x in $p) { try { [Diagnostics.Process]::GetProcessById([int]$x.ProcessId).Kill() } catch { } }; ' else '') +
    '$p.Count';
  Result:= StrToIntDef(TT4e8.Pwsh(Script), 0);
end;

function WaitFlag(const pFlag: string; pBg: TT4e8Bg; pMs: Cardinal): Boolean;
begin
  var T0: UInt64:= GetTickCount64;
  while (GetTickCount64 - T0 < pMs) and not TFile.Exists(pFlag) and not pBg.HasExited do
    Sleep(POLL_MS);
  Result:= TFile.Exists(pFlag) and not pBg.HasExited;
end;

procedure RunCase(pRec: TC4Rec; pFx: TT4e8Fx; const pTag, pFixtureRel, pDproj: string; const pVerb: TArray<string>);
begin
  var R: TT4e8Refact:= TT4e8Refact.Create(pFx, pFixtureRel, pDproj);
  try
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-08 DTEST4E-LINT: the reference IS the held gate slot; dropping it releases the slot
    var P: TT4e8Proj:= R.NewProject(pTag.ToLower + 'x');
    var Before: string:= TreeNames(P.Dir);
    var Host: string:= Format('127.%d.%d.%d', [Random(RANDOM_SPAN) + RANDOM_BASE, Random(RANDOM_SPAN) + RANDOM_BASE,
      Random(RANDOM_SPAN) + RANDOM_BASE]);
    var Flag: string:= pFx.P(pTag + '-parked.flag');
    var Bat: string:= pFx.P(pTag + '-rsvars.bat');
    TFile.WriteAllText(Bat, '@echo off'#13#10 + StudioCall + #13#10'if not exist "' + P.Dir + '\*.BCK*" goto :eof'#13#10 +
      'echo.> "' + Flag + '"'#13#10'ping -n 300 ' + Host + ' > nul'#13#10, TEncoding.ASCII);
    var Parked1: Boolean;
    var Code: Integer:= -1;
    var Left: Integer:= 0;
    var Err: string:= '';  // dl:ok overwrite-before-read@1fcc -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
    var Run: TT4e8Bg:= TT4e8Bg.Create(TDLPaths.EngineExe, pVerb + ['--apply', '--project', P.Proj, '--db', P.Db, '--library-db', 'none',
      '--rsvars', Bat, '--build-timeout', BUILD_TIMEOUT_S], pFx.Work, pFx.P(pTag + '.out'));
    try
      Parked1:= WaitFlag(Flag, Run, PARK_WAIT_MS);
      if Parked1 then
      begin
        TDLProcess.Run(TDLPaths.EngineExe, ['shutdown', '--db', P.Db, '--wait', SHUTDOWN_WAIT_S], pFx.Work);
        if Run.WaitFor(END_WAIT_MS) then
          Code:= Run.ExitCode
        else
          Run.Kill;
        Sleep(SETTLE_MS);
        Left:= Parked(Host, False);
      end
      else
        Run.Kill;
      Err:= TT4e8.ReadShared(pFx.P(pTag + '.out.err'));
    finally
      Run.Free;
      Parked(Host, True);
    end;
    pRec.Add(pTag + '0 setup: the after-build parked', Parked1, 'the engine never reached the after-build');
    pRec.Add(pTag + '1 shutdown stops it: exit 1 (rolled back), not killed', Code = 1, 'exit ' + Code.ToString + '; ' + TT4e8.OneLine(Err));
    pRec.Add(pTag + '2 the tree is byte-identical to before', TreeNames(P.Dir) = Before, 'the tree changed');
    pRec.Add(pTag + '3 the parked build is gone', Left = 0, Left.ToString + ' left');
    var Q: TT4e8Proj:= R.NewProject(pTag.ToLower + 'c');
    var QBefore: string:= TreeNames(Q.Dir);
    pFx.OutOnly:= False;
    var C: TC4Res:= pFx.Run(pVerb + ['--apply', '--project', Q.Proj, '--db', Q.Db, '--library-db', 'none', '--rsvars', T4E_RSVARS]);
    pRec.Add(pTag + '-C POSITIVE CONTROL: the same --apply without shutdown writes (exit 0, tree changed)',
      (C.Code = 0) and (TreeNames(Q.Dir) <> QBefore), 'exit ' + C.Code.ToString);
    Held:= nil;
  finally
    R.Free;
  end;
end;

procedure TDLT4e8RefactChannelEiLiTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= SKIP_TEXT;
    Exit;
  end;
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8chan');
  try
    try
      RunCase(FRec, Fx, 'EI', 'tests\fixtures\refactor\extractiface', 'EiProj.dproj', ['extract-interface', '--class', 'TEiWidget']);
      RunCase(FRec, Fx, 'LI', 'tests\fixtures\refactor\lazyinit', 'LiProj.dproj', ['lazy-init', '--unit', 'LiHeavy']);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RefactChannelEiLiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RefactChannelEiLiTest.TT4e8RefactChannelEiLiCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RefactChannelEiLiCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RefactChannelEiLiTest);

end.
