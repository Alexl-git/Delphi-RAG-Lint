unit DLT.T4fs1.AutocreateProjectDb;

/// <summary>Twin of run_autocreate_project_db.ps1 (1.44 C8): a verb that needs a project's index builds it on first use, within limits. A deployed engine layout (exe under ...\third_party\dll-win64\) builds `query --name X --project App.dpr` (one NOTE), --no-create / a private engine copy / no --project / an explicit --db build nothing, a held `.creating` lock builds nothing and does not hang, resolve-dbs never builds, `usages --in` follows the same rule, lsp and serve never build, a build that times out after writing the DB says INCOMPLETE and every later reader is told.</summary>
/// <remarks>Same 22 checks as the runner (1:1). The runner was listed as realdb-blocked: it never touches a real DB, it copies the engine (exe, dlls, rules) twice under its work dir with an OWN empty drag-lint.json (TT4s1.EngineCopy: deployed = root\third_party\dll-win64, private = a sibling) and builds throw-away projects there. Every call is a spawned engine (cwd = the scratch cwd); K / L feed an empty stdin file (TDLProcess.RunStdIn, EOF ends the session). Arm M sets DRAGLINT_TEST_RESOLVE_DELAY_MS / DRAGLINT_TEST_REINDEX_TIMEOUT_MS for that one call. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_autocreate_project_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1AutocreateProjectDbTest = class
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
    procedure T1AutocreateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  UnitText = 'unit uA;'#10#10'interface'#10#10'procedure FooMarker;'#10#10'implementation'#10#10'procedure FooMarker;'#10'begin'#10'end;'#10#10'end.'#10;
  DprText = 'program App;'#10#10'uses'#10'  uA in ''uA.pas'';'#10#10'begin'#10'  FooMarker;'#10'end.'#10;
  NoteRx = 'building it now';
  LockWaitLimitMs = 60000;
  HolderWaitMs = 30000;
  EnvDelay = 'DRAGLINT_TEST_RESOLVE_DELAY_MS';
  EnvTimeout = 'DRAGLINT_TEST_REINDEX_TIMEOUT_MS';
  KillFirstMs = 20000;
  KillFactor = 4;
  HoldFactor = 3;
  MsPerSec = 1000;

type
  /// <summary>The scratch world of one run: work dir, the two engine copies, the cwd.</summary>
  TWorld = record
    /// <summary>The fixture scratch folder.</summary>
    Fx: TC4Fx;
    /// <summary>Deployed engine copy (under third_party\dll-win64).</summary>
    Deployed: string;
    /// <summary>Private engine copy.</summary>
    Priv: string;
    /// <summary>Child cwd.</summary>
    Cwd: string;
  end;

/// <summary>A throw-away project (uA.pas + App.dpr) under the scratch folder; returns its folder.</summary>
function NewProj(const pW: TWorld; const pName: string): string;
begin
  pW.Fx.Put(pName + '\uA.pas', UnitText);
  pW.Fx.Put(pName + '\App.dpr', DprText);
  Result:= pW.Fx.P(pName);
end;

/// <summary>The runner's Invoke-Q: one spawned engine of the given copy in the scratch cwd.</summary>
function Q(const pW: TWorld; const pEngine: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(pEngine, pArgs, pW.Cwd);
end;

/// <summary>The runner's Db: the project's own index path.</summary>
function Db(const pProj: string): string;
begin
  Result:= pProj + '\_D-RAG\App.sqlite';
end;

/// <summary>How many times pRx matches pText.</summary>
function Hits(const pText, pRx: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pRx).Count;
end;

/// <summary>Whether the timeout line names the wait that was set, one second less to nine more.</summary>
function NamesWait(const pText: string; pSeconds: Integer): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pText, 'did not finish within (\d+) s', [roIgnoreCase]);
  Result:= M.Success and InRange(StrToIntDef(M.Groups[1].Value, 0), pSeconds - 1, pSeconds + 9);
end;

procedure TDLT4fs1AutocreateProjectDbTest.SetupFixture;
var
  W: TWorld;
begin
  FRec:= TC4Rec.Create;
  W.Fx:= TC4Fx.Create('t4fs1-acp');
  try
    W.Deployed:= TT4s1.EngineCopy(W.Fx.P('root\third_party\dll-win64'));
    W.Priv:= TT4s1.EngineCopy(W.Fx.P('private'));
    W.Cwd:= W.Fx.P('cwd');
    TDirectory.CreateDirectory(W.Cwd);
    var PA: string:= NewProj(W, 'pa');
    var RA: TDLProcResult:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PA + '\App.dpr']);
    FRec.Add('A: deployed engine -- the project index was built at _D-RAG\App.sqlite', TFile.Exists(Db(PA)), 'stderr=' + RA.StdErr.Trim);
    FRec.Add('A: exactly one NOTE says so', Hits(RA.StdErr, NoteRx) = 1, 'stderr=' + RA.StdErr.Trim);
    FRec.Add('A: the query then finds the symbol', TRegEx.IsMatch(RA.StdOut, 'FooMarker', [roIgnoreCase]), 'stdout=' + RA.StdOut.Trim);
    var PB: string:= NewProj(W, 'pb');
    var RB: TDLProcResult:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PB + '\App.dpr', '--no-create']);
    FRec.Add('B: --no-create -- nothing built', not TFile.Exists(Db(PB)), 'stderr=' + RB.StdErr.Trim);
    var PC: string:= NewProj(W, 'pc');
    var RC: TDLProcResult:= Q(W, W.Priv, ['query', '--name', 'FooMarker', '--project', PC + '\App.dpr']);
    FRec.Add('C: private engine copy -- nothing built', not TFile.Exists(Db(PC)), 'stderr=' + RC.StdErr.Trim);
    var PD: string:= NewProj(W, 'pd');
    Q(W, W.Deployed, ['query', '--name', 'FooMarker']);
    FRec.Add('D: no --project -- nothing built', not TFile.Exists(Db(PD)) and not TDirectory.Exists(W.Cwd + '\_D-RAG'));
    var PE: string:= NewProj(W, 'pe');
    Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PE + '\App.dpr', '--db', W.Fx.P('nowhere.sqlite')]);
    FRec.Add('E: explicit --db -- the _D-RAG index was not built', not TFile.Exists(Db(PE)));
    var PF: string:= NewProj(W, 'pf');
    TDirectory.CreateDirectory(PF + '\_D-RAG');
    var Holder: TT4fPipe:= TT4fPipe.Create(FileSearch('pwsh.exe', GetEnvironmentVariable('PATH')),['-NoProfile', '-Command', '$fs = [IO.File]::Open(''' + PF + '\_D-RAG\App.sqlite.creating' +
      ''', [IO.FileMode]::Create, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None); [Console]::Out.WriteLine(''LOCKED''); [Console]::Out.Flush(); [void][Console]::In.ReadLine()'],
      W.Cwd);
    try
      var Said: string;
      Holder.ReadLine(HolderWaitMs, Said);
      var RF: TDLProcResult:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PF + '\App.dpr']);
      FRec.Add('F: another creator holds the lock -- nothing built', (Said = 'LOCKED') and not TFile.Exists(Db(PF)), 'holder=' + Said + ' stderr=' + RF.StdErr.Trim);
      FRec.Add('F: ... and the run did not hang', RF.ElapsedMs < LockWaitLimitMs, 'took ' + IntToStr(RF.ElapsedMs div 1000) + ' s');  // dl:ok magic-literal@5398 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    finally
      Holder.Free;
    end;    var PG: string:= NewProj(W, 'pg');
    Q(W, W.Deployed, ['resolve-dbs', '--project', PG + '\App.dpr']);
    FRec.Add('G: resolve-dbs --project never builds', not TFile.Exists(Db(PG)));  // dl:ok duplicate-code@8313 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    var PH: string:= NewProj(W, 'ph');
    var RH: TDLProcResult:= Q(W, W.Deployed, ['usages', '--name', 'FooMarker', '--in', PH + '\uA.pas']);
    FRec.Add('H: usages --in on a deployed engine -- the owner project index was built', TFile.Exists(Db(PH)), 'stderr=' + RH.StdErr.Trim);
    FRec.Add('H: exactly one NOTE says so', Hits(RH.StdErr, NoteRx) = 1, 'stderr=' + RH.StdErr.Trim);
    FRec.Add('H: the answer comes from that index, exit 0', (RH.ExitCode = 0) and TRegEx.IsMatch(RH.StdErr, 'usages: project ', [roIgnoreCase]),
      'exit=' + IntToStr(RH.ExitCode) + ' stderr=' + RH.StdErr.Trim);
    var PI: string:= NewProj(W, 'pi');
    var RI: TDLProcResult:= Q(W, W.Deployed, ['usages', '--name', 'FooMarker', '--in', PI + '\uA.pas', '--no-create']);
    FRec.Add('I: usages --in --no-create -- nothing built, says how', not TFile.Exists(Db(PI)) and (RI.ExitCode = 2) and
      TRegEx.IsMatch(RI.StdErr, 'no index yet', [roIgnoreCase]), 'exit=' + IntToStr(RI.ExitCode) + ' stderr=' + RI.StdErr.Trim);
    var PJ: string:= NewProj(W, 'pj');
    var RJ: TDLProcResult:= Q(W, W.Priv, ['usages', '--name', 'FooMarker', '--in', PJ + '\uA.pas']);
    FRec.Add('J: usages --in on a private engine copy -- nothing built', not TFile.Exists(Db(PJ)) and TRegEx.IsMatch(RJ.StdErr, 'no index yet', [roIgnoreCase]),
      'stderr=' + RJ.StdErr.Trim);

    TFile.WriteAllBytes(W.Fx.P('empty.txt'), nil);
    for var V: string in ['lsp', 'serve'] do
    begin
      var PS: string:= NewProj(W, 'p' + V);
      var RS: TDLProcResult:= TDLProcess.RunStdIn(W.Deployed, [V, '--project', PS + '\App.dpr'], W.Fx.P('empty.txt'), W.Cwd, LockWaitLimitMs);
      FRec.Add((if V = 'lsp' then 'K: lsp' else 'L: serve') + ' --project on a deployed engine -- nothing built', not TFile.Exists(Db(PS)), 'stderr=' + RS.StdErr.Trim);
    end;
    var PM: string:= NewProj(W, 'pm');
    { The kill must come after the schema is written. Arm A did the same work a moment ago, so its time says how long that takes on this machine now;
      with a fixed 20 s a full machine killed the child in the middle of the schema, and N1 then judged another state of the file. }
    var KillMs: Integer:= Max(KillFirstMs, KillFactor * Integer(RA.ElapsedMs));
    SetEnvironmentVariable(EnvDelay, PChar(IntToStr(HoldFactor * KillMs)));
    SetEnvironmentVariable(EnvTimeout, PChar(IntToStr(KillMs)));
    var RM: TDLProcResult;
    try
      RM:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PM + '\App.dpr']);
    finally
      SetEnvironmentVariable(EnvDelay, nil);
      SetEnvironmentVariable(EnvTimeout, nil);
    end;
    FRec.Add('M0: precondition -- the timed-out child left a DB file', TFile.Exists(Db(PM)), 'stderr=' + RM.StdErr.Trim);
    FRec.Add('M1: a timed-out build says the index is INCOMPLETE and how to finish it',
      TRegEx.IsMatch(RM.StdErr, 'INCOMPLETE.*drag-lint index --project', [roIgnoreCase]), 'stderr=' + RM.StdErr.Trim);
    FRec.Add('M2: the timeout line names the elapsed wait (~20 s), not the 600 s constant',
      NamesWait(RM.StdErr, KillMs div MsPerSec) and not TRegEx.IsMatch(RM.StdErr, 'within 600 s', [roIgnoreCase]), 'stderr=' + RM.StdErr.Trim);
    FRec.Add('O: the timed-out auto-create names its own verb, not rename:',
      TRegEx.IsMatch(RM.StdErr, 'auto-create: reindex failed', [roIgnoreCase]) and not TRegEx.IsMatch(RM.StdErr, 'rename: reindex failed', [roIgnoreCase]), 'stderr=' + RM.StdErr.Trim);
    var RN0: TDLProcResult:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PA + '\App.dpr']);
    FRec.Add('N0: control -- a completed index draws no INCOMPLETE note', not TRegEx.IsMatch(RN0.StdErr, 'INCOMPLETE', [roIgnoreCase]), 'stderr=' + RN0.StdErr.Trim);
    var RN: TDLProcResult:= Q(W, W.Deployed, ['query', '--name', 'FooMarker', '--project', PM + '\App.dpr']);
    FRec.Add('N1: a later reader of the half-built index is told it is INCOMPLETE', TRegEx.IsMatch(RN.StdErr, 'INCOMPLETE', [roIgnoreCase]), 'stderr=' + RN.StdErr.Trim);
  finally
    W.Fx.Free;
  end;
end;

procedure TDLT4fs1AutocreateProjectDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1AutocreateProjectDbTest.T1AutocreateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AutocreateCheck', ['A: deployed engine -- the project index was built at _D-RAG\App.sqlite', 'A: exactly one NOTE says so',
    'A: the query then finds the symbol', 'B: --no-create -- nothing built', 'C: private engine copy -- nothing built', 'D: no --project -- nothing built',
    'E: explicit --db -- the _D-RAG index was not built', 'F: another creator holds the lock -- nothing built', 'F: ... and the run did not hang',
    'G: resolve-dbs --project never builds', 'H: usages --in on a deployed engine -- the owner project index was built', 'H: exactly one NOTE says so',
    'H: the answer comes from that index, exit 0', 'I: usages --in --no-create -- nothing built, says how',
    'J: usages --in on a private engine copy -- nothing built', 'K: lsp --project on a deployed engine -- nothing built',
    'L: serve --project on a deployed engine -- nothing built', 'M0: precondition -- the timed-out child left a DB file',
    'M1: a timed-out build says the index is INCOMPLETE and how to finish it', 'M2: the timeout line names the elapsed wait (~20 s), not the 600 s constant',
    'O: the timed-out auto-create names its own verb, not rename:', 'N0: control -- a completed index draws no INCOMPLETE note',
    'N1: a later reader of the half-built index is told it is INCOMPLETE']);
  TDUnitX.RegisterTestFixture(TDLT4fs1AutocreateProjectDbTest);

end.
