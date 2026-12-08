unit DLT.T4fs3.LspFullRulesGuard;

/// <summary>Twin of run_lsp_full_rules_guard.ps1 (C1), PARTIAL: `lsp --full-rules` (opt-in) runs `lint --json` out-of-process and publishes that set (missing-inherited-ctor and code-after-exit that the subset lacks) plus a stderr cost line whose finding count equals the published count; without the flag the subset stays and no cost line appears; a clean unit publishes an empty array, a missing file does not kill the server, the server's --db list reaches the child (used-unit-not-resolvable), and the flag-OFF publish stdout is byte-identical to the recorded baseline fixture (tests\autotest\fixtures\lsp\c1-off-baseline.txt).</summary>
/// <remarks>16 of the runner's checks (1:1): every check except the child-stub group (T1 / L1 / S1 / E1: 23 checks). That group compiles tests\autotest\fixtures\lsp\FullRulesChildStub.cs with csc.exe into a substitute child (DRAGLINT_FULLRULES_CHILD_EXE) and waits out the lint budget (8 s), a 12 s burn and a 30 s supersede burn, i.e. it needs a compiler and minutes of wall time per run; it stays in the runner (untwinned arms listed in TWINNED.txt). The runner was listed as realdb-blocked by a keyword match: its library is a scratch library-Win64.sqlite it indexes from a one-unit fixture (DRAGLINT_CONTEXT_DEFAULTS names it). The runner's `lsp` calls carried no --db; the twin passes a scratch fixture DB (the fixtures stay unowned by it), spawned private engine. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_full_rules_guard.ps1 twin (partial).</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspFullRulesGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspFullRulesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  DirtySrc =
    'unit FxDirty;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA = class'#13#10'    constructor Create;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'constructor TA.Create;'#13#10 +
    'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10#13#10'procedure Go(const S: string);'#13#10'begin'#13#10'  Exit;'#13#10'  Writeln(S);'#13#10'end;'#13#10#13#10'end.'#13#10;
  CleanSrc =
    'unit FxClean;'#13#10#13#10'interface'#13#10#13#10'/// <summary>Answer.</summary>'#13#10'function Answer: Integer;'#13#10#13#10'implementation'#13#10#13#10'function Answer: Integer;'#13#10 +
    'begin'#13#10'  Result := 0;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  /// <summary>One `lsp` run: the raw stdout / stderr and the published codes (',code,code,').</summary>
  TRun = record
    Out: string;
    Err: string;
    Codes: string;
  end;

/// <summary>The runner's RunLsp: initialize, didSave pSaves times, shutdown, exit; `lsp --db pDb` plus pFlags.</summary>
function RunLsp(pFx: TC4Fx; const pPas, pDb: string; const pFlags: array of string): TRun;
begin
  var Uri: string:= TT4fRpc.FileUri(pPas);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) +  // dl:ok large-magic-number@704c -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  var Args: TArray<string>:= ['lsp'];
  if pDb <> '' then
    Args:= Args + ['--db', TT4fDb.Guard(pDb)];
  for var F: string in pFlags do
    Args:= Args + [F];
  var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, Args, Stdin, pFx.Work, True);
  try
    Result.Out:= R.Proc.StdOut;
    Result.Err:= R.Proc.StdErr;
    Result.Codes:= ',';
    for var M: TMatch in TRegEx.Matches(Result.Out, '"code":"([a-z0-9\-]+)"') do
      Result.Codes:= Result.Codes + M.Groups[1].Value + ',';
  finally
    R.Free;
  end;
end;

/// <summary>The runner's NormOff: per-run paths, the version, Content-Length and the capabilities object masked.</summary>
function NormOff(const pS, pWork: string): string;
begin
  Result:= pS.Replace(pWork, '<W>').Replace(pWork.Replace('\', '/'), '<W>');
  Result:= TRegEx.Replace(Result, '"version":"[^"]*"', '"version":"<V>"');
  Result:= TRegEx.Replace(Result, 'Content-Length: \d+', 'Content-Length: <N>');
  var K: Integer:= Result.IndexOf('"capabilities":{');
  if K >= 0 then
  begin
    var Start: Integer:= K + Length('"capabilities":');
    var Depth: Integer:= 0;
    var EndPos: Integer:= -1;
    for var I: Integer:= Start to Length(Result) - 1 do
    begin
      if Result[I + 1] = '{' then
        Inc(Depth)
      else if Result[I + 1] = '}' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          EndPos:= I;
          Break;
        end;
      end;
    end;
    if EndPos >= 0 then
      Result:= Result.Substring(0, Start) + '"<CAPS>"' + Result.Substring(EndPos + 1);
  end;
end;

procedure TDLT4fs3LspFullRulesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-frules');
  try
    // a tiny private Win64 library the defaults file names: hover / notice text never depends on the user's real defaults
    Fx.Put('libsrc\FxLib.pas', 'unit FxLib;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    var LibDb: string:= Fx.P('library-Win64.sqlite');
    TT4s1.Idx(Fx, Fx.P('libsrc'), LibDb);
    Fx.Put('context-defaults.json', '{"libraries":{"Win64":{"libraryDb":' + TT4fRpc.JStr(LibDb) + '}}}');
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('context-defaults.json')));
    try
      Fx.Put('FxDirty.pas', DirtySrc);
      Fx.Put('FxClean.pas', CleanSrc);
      var Dirty: string:= Fx.P('FxDirty.pas');
      var Clean: string:= Fx.P('FxClean.pas');
      // the scratch project DB: indexes a folder that holds neither fixture (so both stay unowned by it) and the I1 fixtures
      Fx.Put('dbsrc\FxBase.pas', 'unit FxBase;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TBase = class'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
      Fx.Put('dbsrc\FxUses.pas', 'unit FxUses;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses FxBase, NoSuchUnitAnywhere;'#13#10#13#10'end.'#13#10);
      var Db: string:= Fx.P('fx.sqlite');
      TT4s1.Idx(Fx, Fx.P('dbsrc'), Db);
      var UsesF: string:= Fx.P('dbsrc\FxUses.pas');
      var Cli: string:= TT3.Go(Fx, ['lint', Dirty, '--json', '--db', TT4fDb.Guard(Db)]).Both;
      FRec.Add('CONTROL: `lint --json` reports missing-inherited-ctor on the fixture', Cli.Contains('"missing-inherited-ctor"'));
      // the OFF run carries NO --db, as the runner and the recorded baseline: an explicit --db adds a context-defaults fallback notice frame to the stdout the baseline pins.
      // The engine has no manifest and the defaults file names the scratch library, so no real DB is reachable.
      var Off: TRun:= RunLsp(Fx, Dirty, '', []);
      FRec.Add('flag OFF: missing-inherited-ctor is NOT published (baseline shape)', not Off.Codes.Contains(',missing-inherited-ctor,'));
      FRec.Add('flag OFF: no full-rules cost line on stderr', not TRegEx.IsMatch(Off.Err, 'drag-lint lsp: full-rules .+ \d+ ms \d+ findings'));
      var On_: TRun:= RunLsp(Fx, Dirty, Db, ['--full-rules']);
      FRec.Add('flag ON: missing-inherited-ctor IS published', On_.Codes.Contains(',missing-inherited-ctor,'));
      FRec.Add('flag ON: code-after-exit IS published', On_.Codes.Contains(',code-after-exit,'));
      FRec.Add('flag ON: source is drag-lint (unowned)', On_.Out.Contains('"source":"drag-lint (unowned)"'));
      var M: TMatch:= TRegEx.Match(On_.Err, 'drag-lint lsp: full-rules (.+) (\d+) ms (\d+) findings');
      FRec.Add('flag ON: stderr carries the cost line with numeric ms and count', M.Success, '[' + M.Value + ']');
      FRec.Add('flag ON: reported finding count equals the published diagnostic count', M.Success and (StrToIntDef(M.Groups[3].Value, -1) = TRegEx.Matches(On_.Out, '"source":"drag-lint').Count));
      var Cl: TRun:= RunLsp(Fx, Clean, Db, ['--full-rules']);
      FRec.Add('flag ON, clean fixture: publishes an empty diagnostics array', Cl.Out.Contains('"diagnostics":[]'));
      var Mc: TMatch:= TRegEx.Match(Cl.Err, 'full-rules (.+) (\d+) ms (\d+) findings');
      FRec.Add('flag ON, clean fixture: cost line reports 0 findings', Mc.Success and (Mc.Groups[3].Value = '0'), '[' + Mc.Value + ']');
      var Gone: TRun:= RunLsp(Fx, Fx.P('Nope.pas'), Db, ['--full-rules']);
      FRec.Add('flag ON, missing file: server survives and publishes an empty set', Gone.Out.Contains('"diagnostics":[]'));
      // I1: the child must get the server's own --db list
      var CliNoDb: string:= TT3.Go(Fx, ['lint', UsesF, '--json']).Both;
      var CliDb: string:= TT3.Go(Fx, ['lint', UsesF, '--db', TT4fDb.Guard(Db), '--json']).Both;
      FRec.Add('CONTROL: lint --json WITHOUT --db lacks used-unit-not-resolvable', not CliNoDb.Contains('"used-unit-not-resolvable"'));
      FRec.Add('CONTROL: lint --json WITH --db reports used-unit-not-resolvable', CliDb.Contains('"used-unit-not-resolvable"'));
      var DbOn: TRun:= RunLsp(Fx, UsesF, Db, ['--full-rules']);
      FRec.Add('flag ON with --db: the DB-dependent finding used-unit-not-resolvable IS published', DbOn.Codes.Contains(',used-unit-not-resolvable,'));
      // I2: the OFF-path byte identity against the recorded baseline
      var Rec: string:= TFile.ReadAllText(TDLPaths.Repo('tests\autotest\fixtures\lsp\c1-off-baseline.txt'), TEncoding.UTF8);
      var OffNorm: string:= NormOff(Off.Out, Fx.Work);
      FRec.Add('flag OFF: publish stdout is byte-identical to the recorded baseline fixture', OffNorm = Rec, 'len ' + IntToStr(Length(Rec)) + ' vs ' + IntToStr(Length(OffNorm)) +
        #13#10'rec=' + Rec.Substring(0, Rec.Length) + #13#10'off=' + OffNorm);
      FRec.Add('flag OFF: the recorded baseline is not vacuous (initialize result + publishDiagnostics)', Rec.Contains('publishDiagnostics') and Rec.Contains('capabilities'));
    finally
      SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspFullRulesGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspFullRulesGuardTest.T1LspFullRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspFullRulesCheck', ['CONTROL: `lint --json` reports missing-inherited-ctor on the fixture', 'flag OFF: missing-inherited-ctor is NOT published (baseline shape)',
    'flag OFF: no full-rules cost line on stderr', 'flag ON: missing-inherited-ctor IS published', 'flag ON: code-after-exit IS published', 'flag ON: source is drag-lint (unowned)',
    'flag ON: stderr carries the cost line with numeric ms and count', 'flag ON: reported finding count equals the published diagnostic count',
    'flag ON, clean fixture: publishes an empty diagnostics array', 'flag ON, clean fixture: cost line reports 0 findings',
    'flag ON, missing file: server survives and publishes an empty set', 'CONTROL: lint --json WITHOUT --db lacks used-unit-not-resolvable',
    'CONTROL: lint --json WITH --db reports used-unit-not-resolvable', 'flag ON with --db: the DB-dependent finding used-unit-not-resolvable IS published',
    'flag OFF: publish stdout is byte-identical to the recorded baseline fixture', 'flag OFF: the recorded baseline is not vacuous (initialize result + publishDiagnostics)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspFullRulesGuardTest);

end.
