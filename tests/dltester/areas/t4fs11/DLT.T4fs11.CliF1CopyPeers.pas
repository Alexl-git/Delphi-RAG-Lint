unit DLT.T4fs11.CliF1CopyPeers;

/// <summary>Twin of run_v1511_CLI_f1_copy_skips_real_peers.ps1: `lint-all` on a COPY of a registered DB must not derive its dl:shared marker peers (nor the shared-rule sibling stores) from the manifest's REAL sibling DBs. The registered DB still runs its peer (A, positive control); a copy skips the peer pass with one note and remaps the sibling to the copy beside it (B); the optional YADF-copy arm (C) runs only when a copy is supplied.</summary>
/// <remarks>Twin of run_v1511_CLI_f1_copy_skips_real_peers.ps1. 10 checks A/B/0 as the runner (A1-A3, B1-B6, 0), evidence is the engine's own DRAGLINT_PEER_TRACE file. The runner's optional arm C (C1, C2) runs only when -YadfDb names a copy; the twin reads the same switch from the environment variable DLTESTER_YADFDB and SKIPs C1/C2 exactly as the runner does when it is unset, when a check before it failed, or when the file is absent (the supplied copy is copied to scratch, never opened in place). Hermetic: a fixture manifest SecA/SecB, scratch DBs. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_f1_copy_skips_real_peers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CliF1CopyPeersTest = class
  strict private
    FRec: TC4Rec;
    FSkipC: string;
    FFailed: Boolean;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CopySkipsPeersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdSanity = '0. sanity: both registered DBs exist';
  IdA1 = 'A1. registered --db: the peer b.sqlite is run (text note)';
  IdA2 = 'A2. registered --db: the trace records the peer run';
  IdA3 = 'A3. registered --db: no peers-skipped';
  IdB1 = 'B1. copy --db: no peer lint-all is run';
  IdB2 = 'B2. copy --db: one note says the peer DBs were skipped';
  IdB3 = 'B3. copy --db: the trace records peers-skipped';
  IdB4 = 'B4. copy --db: no trace line opens or runs a registered out\ DB';
  IdB5 = 'B5. copy --db: the sibling b.sqlite is remapped to the copy beside --db';
  IdB6 = 'B6. copy --db: --shared-db (explicit peers) still runs';
  IdC1 = 'C1. YADF copy: the peer pass was reached and skipped';
  IdC2 = 'C2. YADF copy: no trace line names C:\Projects\YADF\_D-RAG';
  TraceVar = 'DRAGLINT_PEER_TRACE';
  YadfVar = 'DLTESTER_YADFDB';
  GoneUnit = 'unit gone; // dl:shared SecA, SecB'#10#10'interface'#10#10'procedure Touchgone(var B: Integer);'#10#10'implementation'#10#10
    + 'procedure Touchgone(var B: Integer);'#10'begin'#10'  B := B + 1; // dl:ok duplicate-code@1a2b -- planted: no finding on this line under any DB'#10'end;'#10#10'end.'#10;
  ManifestText = '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10
    + '  "indexes": {'#10'    "outDir": "out",'#10'    "sections": ['#10'      { "name": "SecA", "db": "a.sqlite", "include": ["shared", "common"] },'#10
    + '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside"] }'#10'    ]'#10'  }'#10'}'#10;

function SideUnit(const pName, pProc: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure ' + pProc + ';'#10#10'implementation'#10#10'uses'#10'  gone;'#10#10'procedure ' + pProc + ';'#10
    + 'var'#10'  N: Integer;'#10'begin'#10'  gone.Touchgone(N);'#10'end;'#10#10'end.'#10;
end;

function ReadTrace(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '');
end;

function Like(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]);
end;

{ The lines of a lint-all run that mention shared-db, joined by ' | ' (the runner's Select-String detail). }
function SharedDbLines(const pText: string): string;
begin
  Result:= '';
  for var Ln: string in pText.Replace(#13, '').Split([#10]) do
    if Ln.Contains('shared-db') then
      Result:= Result + (if Result = '' then '' else ' | ') + Ln;
end;

procedure TDLT4fs11CliF1CopyPeersTest.Chk(const pId: string; pOk: Boolean; const pDetail: string);  // dl:ok boolean-flag-parameter@1b08 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner's Check($Name, $Ok, $Detail) 1:1; pOk is the check's verdict, not a mode switch
begin
  FRec.Add(pId, pOk, pDetail);
  if not pOk then
    FFailed:= True;
end;

procedure TDLT4fs11CliF1CopyPeersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkipC:= '';
  FFailed:= False;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-f1peers');
  var OldTrace: string:= GetEnvironmentVariable(TraceVar);
  try
    Fx.Put('shared\gone.pas', GoneUnit);
    Fx.Put('common\a.pas', SideUnit('a', 'RunA'));
    Fx.Put('bside\b.pas', SideUnit('b', 'RunB'));
    TDirectory.CreateDirectory(Fx.P('copy'));
    var Cfg: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', ManifestText);
    var DbA: string:= TT4fDb.Guard(Fx.P('out\a.sqlite'));
    var DbB: string:= TT4fDb.Guard(Fx.P('out\b.sqlite'));
    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1']);
    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1']);
    Chk(IdSanity, TFile.Exists(DbA) and TFile.Exists(DbB), DbA);

    // A -- positive control: the registered DB still runs its peer
    var TrA: string:= Fx.P('traceA.txt');
    SetEnvironmentVariable(TraceVar, PChar(TrA));
    var OutA: string:= TT3.Go(Fx, ['lint-all', '--db', DbA, '--config', Cfg]).Both;
    var TA: string:= ReadTrace(TrA);
    Chk(IdA1, Like(OutA, 'shared-db: running [^\r\n]*b\.sqlite'), SharedDbLines(OutA));
    Chk(IdA2, Like(TA, '^peer [^\r\n]*\\out\\b\.sqlite'), TA);
    Chk(IdA3, not Like(TA, 'peers-skipped'), TA);

    // B -- a copy beside a sibling copy
    var CpA: string:= TT4fDb.Guard(Fx.P('copy\a.sqlite'));
    var CpB: string:= TT4fDb.Guard(Fx.P('copy\b.sqlite'));
    TFile.Copy(DbA, CpA);
    TFile.Copy(DbB, CpB);
    var TrB: string:= Fx.P('traceB.txt');
    SetEnvironmentVariable(TraceVar, PChar(TrB));
    var OutB: string:= TT3.Go(Fx, ['lint-all', '--db', CpA, '--config', Cfg]).Both;
    var TB: string:= ReadTrace(TrB);
    Chk(IdB1, not Like(OutB, 'shared-db: running'), SharedDbLines(OutB));
    Chk(IdB2, Like(OutB, 'peer DBs skipped: --db [^\r\n]*not the registered project DB'), OutB);
    Chk(IdB3, Like(TB, '^peers-skipped '), TB);
    var OutDir: string:= TRegEx.Escape(Fx.P('out') + '\');
    Chk(IdB4, not Like(TB, '^(peer|sibling-open) [^\r\n]*' + OutDir), TB);
    Chk(IdB5, Like(TB, '^sibling-remap [^\r\n]*\\out\\b\.sqlite -> ' + TRegEx.Escape(CpB)), TB);
    Chk(IdB6, Like(TT3.Go(Fx, ['lint-all', '--db', CpA, '--config', Cfg, '--shared-db', CpB]).Both, 'shared-db: running [^\r\n]*copy\\b\.sqlite'),
      'explicit --shared-db peer did not run');

    // C -- the real-world shape, only on an engine that passed B and only when a copy is supplied
    var Yadf: string:= GetEnvironmentVariable(YadfVar);
    if Yadf = '' then
      FSkipC:= 'SKIP C: no -YadfDb copy supplied (environment variable ' + YadfVar + ' unset)'
    else if FFailed then
      FSkipC:= 'SKIP C: B failed -- an engine without the fix would reach the REAL YADF DBs'
    else if not TFile.Exists(Yadf) then
      FSkipC:= 'SKIP C: no copy at ' + Yadf
    else
    begin
      var CpY: string:= TT4fDb.Guard(Fx.P('yadf-copy.sqlite'));
      TFile.Copy(Yadf, CpY);
      var TrC: string:= Fx.P('traceC.txt');
      SetEnvironmentVariable(TraceVar, PChar(TrC));
      TT3.Go(Fx, ['lint-all', '--db', CpY, '--rule', 'review-marker-unused', '--json']);
      var TC: string:= ReadTrace(TrC);
      Chk(IdC1, Like(TC, '^peers-skipped '), TC);
      Chk(IdC2, not Like(TC, '^(peer|sibling-open) [^\r\n]*C:\\Projects\\YADF\\_D-RAG'), TC);
    end;
  finally
    SetEnvironmentVariable(TraceVar, (if OldTrace = '' then nil else PChar(OldTrace)));
    Fx.Free;
  end;
end;

procedure TDLT4fs11CliF1CopyPeersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CliF1CopyPeersTest.T1CopySkipsPeersCheck(const pId: string);
begin
  if (FSkipC <> '') and ((pId = IdC1) or (pId = IdC2)) then
    Assert.Pass(FSkipC);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CopySkipsPeersCheck', [IdSanity, IdA1, IdA2, IdA3, IdB1, IdB2, IdB3, IdB4, IdB5, IdB6, IdC1, IdC2]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CliF1CopyPeersTest);

end.
