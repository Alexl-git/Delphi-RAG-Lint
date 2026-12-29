unit DLT.T4e9.BkGate;

/// <summary>Twin of run_v152_BK-GATE.ps1: lane BK-GATE (1.52) follow-ups of GATE2: B20 apply stall budget (source check on the plugin), B21 extract-method stand-down channel (`shutdown --db` stops a parked after-build, rolled back, exit 1), B22 a gated create-enum-helper says ".BCK backup written", B23 lint --fix --apply on a unit no project builds is REFUSED (no-project).</summary>
/// <remarks>ENGDCC: the engine verb that compiles (create-enum-helper --rsvars) runs on the process route; B21 runs the engine in a background child (TT4e9Bg) against a fake rsvars bat that parks on a unique ping host (no real compiler is started, so no gate slot is held; the parked ping is killed in finally). rsvars.bat missing -> B21/B22 SKIP (ids pass with the SKIP text). 9 checks -> 9 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-GATE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9BkGateTest = class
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
    procedure TT4e9BkGateCheck(const pId: string);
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
  DLT.Compiler,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  TAIL_LINES = 4;  // dl:ok unused-global@e9c1 -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
  PLUGIN_SRC = 'src\delphi-plugin';
  STALL_MIN_MS = 60000;
  PARK_WAIT_MS = 300000;
  END_WAIT_MS = 60000;
  POLL_MS = 250;
  C_B20A = 'B20a REFACTOR_APPLY_STALL_MS is declared and larger than REFACTOR_STALL_MS';
  C_B20B = 'B20b Rename apply and Extract Method apply pass it';
  C_S0 = 'S0 setup: the after-build parked';
  C_S1 = 'S1 shutdown stops it: exit 1 (rolled back), not killed';
  C_S2 = 'S2 the tree is byte-identical to before';
  C_M1 = 'M1 gated write: exit 0, the message says ".BCK backup written" and not ".bak"';
  C_F1 = 'F1 with --db, no project names the unit: exit 2, REFUSED (no-project), nothing written';
  C_F2 = 'F2 control: --no-compile-gate writes unbuilt (exit 0, parens stripped)';
  C_F3 = 'F3 control: a loose file with no index is unchanged (exit 0, parens stripped)';
  SRC_LINES = 'unit redundant_parens;'#13#10'interface'#13#10'implementation'#13#10#13#10 +
    'procedure P(var X: Integer; const A, B: Integer);'#13#10'begin'#13#10'  X := ((A + B));'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  /// <summary>New-Fx's result.</summary>
  TBkCase = record
    Dir, Db, Proj, Basic: string;
    From: Integer;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_B20A, C_B20B, C_S0, C_S1, C_S2, C_M1, C_F1, C_F2, C_F3];
end;

// the runner's Tree-Hash: name|SHA1 of every file outside the build-output filter, sorted by full name
function TreeHash(const pDir: string): string;
const
  SKIP_EXT = '.sqlite .dcu .exe .rsm .map .drc .sqlite-wal .sqlite-shm .res .identcache .local .flag .log .err .out';
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= '';
  for var F: string in Files do
  begin
    var Ext: string:= TPath.GetExtension(F).ToLower;
    if SameText(TPath.GetFileName(F), 'nul') or (Ext <> '') and (' ' + SKIP_EXT + ' ').Contains(' ' + Ext + ' ') or
      C4Rx(F, '\\(Win64|Win32|__history|__recovery)\\') then
      Continue;
    Result:= Result + TPath.GetFileName(F) + '|' + TT4e9.Sha1(F) + #10;
  end;
end;

function WaitFor(pCond: TFunc<Boolean>; pMs: Cardinal): Boolean;
begin
  var T0: UInt64:= TThread.GetTickCount64;
  while TThread.GetTickCount64 - T0 < pMs do
  begin
    if pCond() then
      Exit(True);
    TThread.Sleep(POLL_MS);
  end;
  Result:= pCond();
end;

function NewCase(pFx: TT4e9Fx; const pTag: string): TBkCase;
begin
  pFx.CopyFixture('tests\fixtures\refactor\narrowparam', pTag);
  Result.Dir:= pFx.P(pTag);
  Result.Basic:= TPath.Combine(Result.Dir, 'Basic.pas');
  var T: string:= TFile.ReadAllText(TDLPaths.Repo('tests\refactor\extractmethod\Basic.pas')).Replace(#13#10, #10).Replace(#10, #13#10);
  T:= T.Replace('procedure P(a: Integer);'#13#10'implementation', 'type'#13#10'  TColor = (cRed, cGreen, cBlue);'#13#10 +
    'procedure P(a: Integer);'#13#10'implementation');
  TFile.WriteAllText(Result.Basic, T, TEncoding.ASCII);
  var Dpr: string:= TPath.Combine(Result.Dir, 'NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'','#13#10'  Basic in ''Basic.pas'';'),
    TEncoding.ASCII);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'NarrowParam.dproj');
  var R: TC4Res:= pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e9.CreateFmt('index %s exit %d', [pTag, R.Code]);
  var L: TArray<string>:= TT4e9.Lines(T);
  Result.From:= 0;
  for var I: Integer:= 0 to High(L) do
    if C4Rx(L[I], 't := a \+ 1') then
    begin
      Result.From:= I + 1;
      Break;
    end;
end;

procedure StopParked(const pHost: string);
begin
  TT4e9.Pwsh('Get-CimInstance Win32_Process -Filter "Name = ''PING.EXE''" | Where-Object { "$($_.CommandLine)" -match ''' +
    StringReplace(pHost, '.', '\.', [rfReplaceAll]) + ''' } | ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force } catch { } }');
end;

procedure TDLT4e9BkGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9bkgate');
  try
    try
      var Rf: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(PLUGIN_SRC), 'DragLint.Plugin.RefactorRun.pas'));
      var M: TMatch:= TRegEx.Match(Rf, 'REFACTOR_APPLY_STALL_MS\s*=\s*(\d+)', [roIgnoreCase]);
      FRec.Add(C_B20A, M.Success and (StrToInt(M.Groups[1].Value) > STALL_MIN_MS), M.Value);
      { 2.1 F05: both dialogs are the shared TRefactorDialog; its one Apply run takes the long budget }
      var Rd: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(PLUGIN_SRC), 'DragLint.Plugin.RefactorDialog.pas'));
      FRec.Add(C_B20B, C4Cnt(Rd, 'else REFACTOR_APPLY_STALL_MS\)') = 1, 'count ' + C4Cnt(Rd, 'else REFACTOR_APPLY_STALL_MS\)').ToString);
      Randomize;
      var PingHost: string:= Format('127.%d.%d.%d', [2 + Random(248), 2 + Random(248), 2 + Random(248)]);  // dl:ok magic-literal@77f5, large-magic-number@77f5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      try
        if TT4eDcc.Available then
        begin
          var P: TBkCase:= NewCase(Fx, 'b21');
          var Before: string:= TreeHash(P.Dir);
          var Flag: string:= Fx.P('b21-parked.flag');
          var Bat: string:= Fx.P('b21-rsvars.bat');
          TFile.WriteAllText(Bat, '@echo off'#13#10 + StudioCall + #13#10'if not exist "' + P.Dir + '\*.BCK*" goto :eof'#13#10 +
            'echo.> "' + Flag + '"'#13#10'ping -n 300 ' + PingHost + ' > nul'#13#10, TEncoding.ASCII);
          var Run: TT4e9Bg:= TT4e9Bg.Create(TDLPaths.EngineExe, ['extract-method', '--file', P.Basic, '--from-line', P.From.ToString,
            '--to-line', (P.From + 1).ToString, '--name', 'Extracted', '--apply', '--db', P.Db, '--rsvars', Bat, '--build-timeout', '600'],
            Fx.Work, Fx.P('b21.out'));
          try  // dl:ok nested-try-depth@d93d -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
            var Parked: Boolean:= WaitFor(function: Boolean begin Result:= TFile.Exists(Flag) or Run.HasExited; end, PARK_WAIT_MS);
            var IsParked: Boolean:= Parked and TFile.Exists(Flag) and not Run.HasExited;
            FRec.Add(C_S0, IsParked, 'the fake after-build never parked');
            if IsParked then
            begin
              TDLProcess.Run(TDLPaths.EngineExe, ['shutdown', '--db', P.Db, '--wait', '60'], Fx.Work);
              var Ended: Boolean:= Run.WaitFor(END_WAIT_MS);
              var Code: Integer:= -1;
              if Ended then
                Code:= Run.ExitCode
              else
                Run.Kill;
              FRec.Add(C_S1, Code = 1, 'exit ' + Code.ToString);
              FRec.Add(C_S2, TreeHash(P.Dir) = Before, 'the tree changed');
            end
            else
            begin
              Run.Kill;
              FRec.Add(C_S1, False, 'not reached: S0 failed');
              FRec.Add(C_S2, False, 'not reached: S0 failed');
            end;
          finally
            Run.Free;
          end;
          StopParked(PingHost);

          P:= NewCase(Fx, 'b22');
          var R: TC4Res:= Fx.Run(['create-enum-helper', '--qname', 'Basic.TColor', '--db', P.Db, '--library-db', 'none', '--apply',
            '--rsvars', T4E_RSVARS]);
          FRec.Add(C_M1, (R.Code = 0) and C4Rx(R.Out, '\.BCK backup written') and not C4Rx(R.Out, '\.bak written'),
            'exit ' + R.Code.ToString + '; ' + R.Out);
        end
        else
          for var Id: string in [C_S0, C_S1, C_S2, C_M1] do
            FRec.Add(Id, True, 'SKIP B21/B22: no rsvars.bat');
      finally
        StopParked(PingHost);
      end;

      var D: string:= Fx.P('b23');
      TDirectory.CreateDirectory(D);
      var U: string:= TPath.Combine(D, 'redundant_parens.pas');
      TFile.WriteAllText(U, SRC_LINES, TEncoding.ASCII);
      var Db: string:= TPath.Combine(D, 'loose.sqlite');
      Fx.Run(['index', D, '--db', Db, '--library-db', 'none']);
      var Fix: TArray<string>:= ['lint', '--file', U, '--db', Db, '--library-db', 'none', '--fix', '--fix-line', '7', '--fix-rule',
        'redundant-parentheses', '--apply'];
      var H0: string:= TreeHash(D);
      var Rr: TC4Res:= Fx.Run(Fix);
      FRec.Add(C_F1, (Rr.Code = 2) and C4Rx(Rr.Out, 'REFUSED \(no-project\)') and (TreeHash(D) = H0), 'exit ' + Rr.Code.ToString + '; ' + Rr.Out);
      Rr:= Fx.Run(Fix + ['--no-compile-gate']);
      FRec.Add(C_F2, (Rr.Code = 0) and C4Rx(TFile.ReadAllText(U), 'X := \(A \+ B\);'), 'exit ' + Rr.Code.ToString + '; ' + Rr.Out);
      var D2: string:= Fx.P('b23loose');
      TDirectory.CreateDirectory(D2);
      var U2: string:= TPath.Combine(D2, 'redundant_parens.pas');
      TFile.WriteAllText(U2, SRC_LINES, TEncoding.ASCII);
      Rr:= Fx.Run(['lint', U2, '--fix', '--fix-line', '7', '--fix-rule', 'redundant-parentheses', '--apply']);
      FRec.Add(C_F3, (Rr.Code = 0) and C4Rx(TFile.ReadAllText(U2), 'X := \(A \+ B\);'), 'exit ' + Rr.Code.ToString + '; ' + Rr.Out);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9BkGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9BkGateTest.TT4e9BkGateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9BkGateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9BkGateTest);

end.
