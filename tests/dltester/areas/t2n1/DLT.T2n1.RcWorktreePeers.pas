unit DLT.T2n1.RcWorktreePeers;

/// <summary>Twin of run_v158_RC_worktree_peers.ps1: a shared unit linted from a WORKTREE copy of a project DB is judged by the worktree copies of its sibling projects (v158 RC-5): ONLY_B (named by SecB alone) stays silent, NOBODY is reported, no trace line opens a registered R\ DB, and a worktree copy without a sibling copy drops the sibling.</summary>
/// <remarks>Same checks and expectations as the runner (0, A1, A2, B1..B4, C1). Hermetic fixture via --config. The engine runs in-process (TDLEngine); DRAGLINT_PEER_TRACE is set around each lint-all call and cleared after. Scratch folder from TC4Fx. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v158_RC_worktree_peers.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1RcWorktreePeersTest = class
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
    procedure N8WorktreePeersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine;

const
  TraceVar = 'DRAGLINT_PEER_TRACE';

/// <summary>The unused-global messages of `lint-all` on a DB, with the peer trace written to a file.</summary>
function LintGlobals(pFx: TC4Fx; const pDb, pCfg, pTrace: string): string;
begin
  SetEnvironmentVariable(TraceVar, PChar(pTrace));
  try
    var Txt: string:= TDLEngine.Run(['lint-all', '--db', pDb, '--config', pCfg, '--rule', 'unused-global', '--library-db', 'none', '--json'], pFx.Work).StdOut;
    Result:= '';
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Trim);
    try
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
          if C4Str(V, 'rule') = 'unused-global' then
            Result:= Result + (if Result = '' then '' else ' | ') + C4Str(V, 'message');
    finally
      J.Free;
    end;
  finally
    SetEnvironmentVariable(TraceVar, nil);
  end;
end;

/// <summary>The text of a trace file ('' when it was not written).</summary>
function ReadTrace(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '');
end;

procedure TDLT2n1RcWorktreePeersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nwtpeers');
  try
    var Scratch: string:= Fx.Work;
    var R: string:= Fx.P('R');
    var W: string:= Fx.P('W');
    for var D: string in ['R\shared', 'R\pa', 'R\pb', 'W\pa\_D-RAG', 'W\pb\_D-RAG', 'W2\pa\_D-RAG'] do
      TDirectory.CreateDirectory(Fx.P(D));
    Fx.Put('R\shared\consts.pas', 'unit consts;'#10#10'interface'#10#10'const'#10'  ONLY_B = 7;'#10'  NOBODY = 9;'#10'  BOTH = 3;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('R\pa\a.pas', 'unit a;'#10#10'interface'#10#10'function RunA: Integer;'#10#10'implementation'#10#10'uses'#10'  consts;'#10#10'function RunA: Integer;'#10'begin'#10'  Result:= BOTH;'#10'end;'#10#10'end.'#10);
    Fx.Put('R\pb\b.pas', 'unit b;'#10#10'interface'#10#10'function RunB: Integer;'#10#10'implementation'#10#10'uses'#10'  consts;'#10#10'function RunB: Integer;'#10'begin'#10'  Result:= ONLY_B + BOTH;'#10'end;'#10#10'end.'#10);
    var DbA: string:= Fx.P('R\pa\_D-RAG\a.sqlite');
    var DbB: string:= Fx.P('R\pb\_D-RAG\b.sqlite');
    var Cfg: string:= Fx.P('manifest.drag-lint.json');
    { the names stand in the interface part (2.18) }
    TFile.WriteAllText(Cfg, '{'#13#10'  "params": { "unused-global": { "sections": "all" } },'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
      '  "indexes": {'#13#10'    "outDir": "out",'#13#10'    "sections": ['#13#10 +
      '      { "name": "SecA", "db": "' + DbA.Replace('\', '\\') + '", "include": ["R\\shared", "R\\pa"] },'#13#10 +
      '      { "name": "SecB", "db": "' + DbB.Replace('\', '\\') + '", "include": ["R\\shared", "R\\pb"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10, TEncoding.ASCII);
    // each DB is a PROJECT index (its project_tag names it), as a real _D-RAG index is
    Fx.Put('R\pa\pa.dpr', 'program pa;'#10#10'uses'#10'  consts in ''..\shared\consts.pas'','#10'  a in ''a.pas'';'#10#10'begin'#10'  RunA;'#10'end.'#10);
    Fx.Put('R\pb\pb.dpr', 'program pb;'#10#10'uses'#10'  consts in ''..\shared\consts.pas'','#10'  b in ''b.pas'';'#10#10'begin'#10'  RunB;'#10'end.'#10);
    TDLEngine.Run(['index', '--project', Fx.P('R\pa\pa.dpr'), '--db', DbA, '--library-db', 'none'], Scratch);
    TDLEngine.Run(['index', '--project', Fx.P('R\pb\pb.dpr'), '--db', DbB, '--library-db', 'none'], Scratch);
    FRec.Add('0. sanity: both registered DBs exist in their _D-RAG folders', TFile.Exists(DbA) and TFile.Exists(DbB));

    // A -- the registered DB: the manifest's sibling judges the shared unit
    var MA: string:= LintGlobals(Fx, DbA, Cfg, Fx.P('traceA.txt'));
    FRec.Add('A1. registered: ONLY_B (named by SecB) is not reported', not TRegEx.IsMatch(MA, '\bONLY_B\b'), MA);
    FRec.Add('A2. registered: NOBODY is reported (positive control)', TRegEx.IsMatch(MA, '\bNOBODY\b'), MA);

    // B -- the worktree copy set
    var CpA: string:= TPath.Combine(W, 'pa\_D-RAG\a.sqlite');
    var CpB: string:= TPath.Combine(W, 'pb\_D-RAG\b.sqlite');
    TFile.Copy(DbA, CpA, True);
    TFile.Copy(DbB, CpB, True);
    var TrB: string:= Fx.P('traceB.txt');
    var MB: string:= LintGlobals(Fx, CpA, Cfg, TrB);
    var TB: string:= ReadTrace(TrB);
    FRec.Add('B1. worktree copy: ONLY_B is not reported (judged by the worktree copy of SecB)', not TRegEx.IsMatch(MB, '\bONLY_B\b'), MB);
    FRec.Add('B2. worktree copy: NOBODY is still reported', TRegEx.IsMatch(MB, '\bNOBODY\b'), MB);
    FRec.Add('B3. the sibling is remapped to the worktree copy', TRegEx.IsMatch(TB, '^sibling-remap [^\r\n]*\\pb\\_D-RAG\\b\.sqlite -> ' + TRegEx.Escape(CpB), [roMultiLine, roIgnoreCase]), TB);
    FRec.Add('B4. no trace line opens or runs a registered R\ DB', not TRegEx.IsMatch(TB, '^(peer|sibling-open) [^\r\n]*' + TRegEx.Escape(R + '\'), [roMultiLine, roIgnoreCase]), TB);

    // C -- the sibling's worktree copy is missing: dropped, as before
    var CpA2: string:= Fx.P('W2\pa\_D-RAG\a.sqlite');
    TFile.Copy(DbA, CpA2, True);
    var TrC: string:= Fx.P('traceC.txt');
    LintGlobals(Fx, CpA2, Cfg, TrC);
    var TC: string:= ReadTrace(TrC);
    FRec.Add('C1. no worktree copy of the sibling: remapped to (none)', TRegEx.IsMatch(TC, '^sibling-remap [^\r\n]*\\pb\\_D-RAG\\b\.sqlite -> \(none\)', [roMultiLine, roIgnoreCase]), TC);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1RcWorktreePeersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1RcWorktreePeersTest.N8WorktreePeersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N8WorktreePeersCheck', ['0. sanity: both registered DBs exist in their _D-RAG folders', 'A1. registered: ONLY_B (named by SecB) is not reported',
    'A2. registered: NOBODY is reported (positive control)', 'B1. worktree copy: ONLY_B is not reported (judged by the worktree copy of SecB)', 'B2. worktree copy: NOBODY is still reported',
    'B3. the sibling is remapped to the worktree copy', 'B4. no trace line opens or runs a registered R\ DB', 'C1. no worktree copy of the sibling: remapped to (none)']);
  TDUnitX.RegisterTestFixture(TDLT2n1RcWorktreePeersTest);

end.
