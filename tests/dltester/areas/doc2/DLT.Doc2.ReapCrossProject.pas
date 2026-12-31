unit DLT.Doc2.ReapCrossProject;

/// <summary>DOC-REAP-FIX (1.67): `document` for one project never deletes another project's notes in a shared unit (tagged or legacy untagged), with and without conditional divergence; same-project reaping still works.</summary>
/// <remarks>Twin of tests\autotest\run_doc_reap_cross_project.ps1 (23 checks -> 23 tests; E1/E2/P4a/P4b added by 1.67 TAILS167 R2: the checker agrees with the writers). Category doc2. The sequential scenario is replayed once in SetupFixture; every old Check is its own test by key. Every engine call is a SPAWNED process (the private BDS registry fixture is an environment variable).</remarks>

interface

uses
  DLT.Doc2.Util,
  DUnitX.TestFramework;

type
  /// <summary>run_doc_reap_cross_project.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2ReapCrossProjectTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture, indexes it and replays the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>I1: library + ProjA + ProjB indexed.</summary>
    [Test] procedure I1Indexed;
    /// <summary>I2: SharedUnit.pas has inactive branches in both indexes.</summary>
    [Test] procedure I2BuildsDiffer;
    /// <summary>A1: ProjA wrote TShared.Work's callers.</summary>
    [Test] procedure A1ProjAWrote;
    /// <summary>A2: PlainHelper keeps the foreign main block (Other.dpr).</summary>
    [Test] procedure A2PlainForeignKept;
    /// <summary>P1: PlainHelper's deleted caller is reaped.</summary>
    [Test] procedure P1PlainDeletedReaped;
    /// <summary>A3: Gone keeps the foreign main block (Other.dpr).</summary>
    [Test] procedure A3CondForeignKept;
    /// <summary>P2: Gone's deleted caller is reaped in a unit with inactive branches.</summary>
    [Test] procedure P2CondDeletedReaped;
    /// <summary>B1: PlainWork keeps ProjA's main block and gains ProjB's.</summary>
    [Test] procedure B1NoDivergence;
    /// <summary>B2: TShared.Work keeps ProjA's main block.</summary>
    [Test] procedure B2MainBlockKept;
    /// <summary>B3: TShared.Work keeps XWork (compiled out in ProjB).</summary>
    [Test] procedure B3CallerCompiledOut;
    /// <summary>B4: TShared.Work keeps Mid (its call compiled out in ProjB).</summary>
    [Test] procedure B4CallCompiledOut;
    /// <summary>B5: TShared.Work gains ProjB's own callers under ProjB's tag.</summary>
    [Test] procedure B5ProjBAdds;
    /// <summary>B6: Gone keeps ProjA's and Other.dpr's main blocks.</summary>
    [Test] procedure B6GoneKept;
    /// <summary>B7: ProjB refuses Mid instead of deleting ProjA's Calls: Work.</summary>
    [Test] procedure B7OutboundRefused;
    /// <summary>C1: ProjA again: both projects' callers, each under its tag.</summary>
    [Test] procedure C1BothTagged;
    /// <summary>D1: fixed point.</summary>
    [Test] procedure D1FixedPoint;
    /// <summary>E1: ProjB's checker does not offer Mid's block as fixable (document refuses it); since O-FP1 it is silent about it.</summary>
    [Test] procedure E1RefusedNotFixable;
    /// <summary>E2: ProjB's fixable doc-engine-refresh findings are exactly the ones lint --fix plans.</summary>
    [Test] procedure E2CheckerAgreesWithFix;
    /// <summary>P3a: document ProjA ran on the edited program.</summary>
    [Test] procedure P3aRan;
    /// <summary>P3: ProjA reaps its own dropped main-block call.</summary>
    [Test] procedure P3OwnTagReaped;
    /// <summary>P4a: the checker offers a stale vouchable block in the out-of-project unit as fixable, and lint --fix plans it.</summary>
    [Test] procedure P4aCheckerFiresOutOfProject;
    /// <summary>P4b: document (dry run) rewrites that same block.</summary>
    [Test] procedure P4bWriterRewritesIt;
    /// <summary>R1: the real platform libraries are untouched.</summary>
    [Test] procedure R1RealLibsUntouched;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  ENV_REGISTRY = 'DRAGLINT_TEST_BDS_REGISTRY';
  FIXTURE      = 'tests\fixtures\doc_reap_xproj';
  REAL_LIBS    = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@2fb9 -- the REAL platform-library folder this guard proves untouched (read-only size + mtime probe, as run_doc_reap_cross_project.ps1 R1)
  TIMEOUT_MS   = 120000;  // one engine call
  RX_WORK      = '^\s*procedure Work;';
  RX_GONE      = '^\s*procedure Gone;';
  RX_MID       = '^\s*procedure Mid;';
  RX_PLAINWORK = '^procedure PlainWork;';
  RX_HELPER    = '^procedure PlainHelper;';
  CALLED_FROM  = 'Called from:';
  MB_A         = 'main block (ProjA.dpr)';
  MB_B         = 'main block (ProjB.dpr)';
  MB_OTHER     = 'main block (Other.dpr)';
  E_MID        = 'SharedUnit.TShared.Mid (SharedUnit.pas)';
  E_XWORK      = 'SharedUnit.TShared.XWork (SharedUnit.pas)';
  E_YWORK      = 'SharedUnit.TShared.YWork (SharedUnit.pas)';
  DOC_REFRESH  = 'doc-engine-refresh';
  NOT_AUTO_FIXED = 'not auto-fixed';

type
  { The replayed scenario: paths and the spawned-engine steps. }
  TReapScenario = class
  strict private
    FRec: TD2Rec;
    FFx, FExe: string;
    FLibDb, FDbA, FDbB, FProjA, FProjB, FShared, FPlain: string;
    function Eng(const pArgs: array of string): TDLProcResult;
    procedure IndexBoth;
    function DocA: TDLProcResult;
    function DocB: TDLProcResult;
    function Inactive(const pDb: string): Integer;
    function RealLibs: string;
    function Agreement(const pDb: string; out pOffered: TArray<string>; out pDetail: string): Integer;
    procedure StepsAB;
    procedure StepsCDP;
    procedure StepsE;
    procedure StepsP4;
  public
    constructor Create(pRec: TD2Rec; const pWork: string);
    procedure Run(const pWork: string);
  end;

{ The pLabel line of the doc block right above the FIRST line matching pDeclRx. }
function FactAbove(const pFile, pDeclRx: string; const pLabel: string = CALLED_FROM): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pDeclRx) then
    begin
      var J: Integer:= I - 1;
      while (J >= 0) and Lines[J].TrimLeft.StartsWith('///') do
      begin
        if Lines[J].Contains(pLabel) then Exit(Lines[J].Trim);
        Dec(J);
      end;
      Exit;
    end;
end;

{ The 1-based first line of the doc block right above the FIRST line matching pDeclRx (0 = none). }
function DocStart(const pFile, pDeclRx: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pDeclRx) then
    begin
      var J: Integer:= I - 1;
      while (J >= 0) and Lines[J].TrimLeft.StartsWith('///') do Dec(J);
      if J < I - 1 then Result:= J + 2;
      Exit;
    end;
end;

function HasAll(const pLine: string; const pEntries: array of string): Boolean;
begin
  for var E: string in pEntries do
    if not pLine.Contains(E) then Exit(False);
  Result:= True;
end;

{ A whole-run refusal (stale index) writes nothing; a per-declaration REFUSED is an answer (B7), exit code 1 since 2.16. }
function Ran(const pR: TDLProcResult): Boolean;
begin
  Result:= (pR.ExitCode = Ord(pR.Both.Contains('declaration(s) REFUSED'))) and not pR.Both.Contains('NOTHING was rendered or written');
end;

constructor TReapScenario.Create(pRec: TD2Rec; const pWork: string);
begin
  inherited Create;
  FRec  := pRec;
  FFx   := TPath.Combine(pWork, 'fx');
  FExe  := TDLPaths.EngineExe;
  FLibDb:= TPath.Combine(pWork, 'library-Win32.sqlite');
  FDbA  := TPath.Combine(pWork, 'ProjA.sqlite');
  FDbB  := TPath.Combine(pWork, 'ProjB.sqlite');
  FProjA:= TPath.Combine(FFx, 'ProjA\ProjA.dproj');
  FProjB:= TPath.Combine(FFx, 'ProjB\ProjB.dproj');
  FShared:= TPath.Combine(FFx, 'shared\SharedUnit.pas');
  FPlain := TPath.Combine(FFx, 'shared\SharedPlain.pas');
end;

function TReapScenario.Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FFx, TIMEOUT_MS);
end;

{ document refuses a stale index, and both indexes hold the shared units: reindex both after every write. }
procedure TReapScenario.IndexBoth;
begin
  Eng(['index', '--project', FProjA, '--db', FDbA, '--library-db', FLibDb]);
  Eng(['index', '--project', FProjB, '--db', FDbB, '--library-db', FLibDb]);
end;

function TReapScenario.DocA: TDLProcResult;
begin
  Result:= Eng(['document', '--project', FProjA, '--db', FDbA, '--apply', '--no-backup', '--document-third-party']);
  IndexBoth;
end;

function TReapScenario.DocB: TDLProcResult;
begin
  Result:= Eng(['document', '--project', FProjB, '--db', FDbB, '--apply', '--no-backup', '--document-third-party']);
  IndexBoth;
end;

function TReapScenario.Inactive(const pDb: string): Integer;
begin
  var Res: TDLSqlResult:= TFX.Sql(pDb, FFx, 'select count(*) as n from pp_regions r join files f on f.id = r.file_id ' +
    'where r.active = 0 and f.path like ''%\SharedUnit.pas''');
  Result:= if Res.RowCount = 1 then StrToIntDef(Res.Cell(0, 'n'), -1) else -1;
end;

function TReapScenario.RealLibs: string;
begin
  Result:= '';
  if not TDirectory.Exists(REAL_LIBS) then Exit;
  for var F: string in TDirectory.GetFiles(REAL_LIBS, 'library-*.sqlite') do
    Result:= Result + F + '|' + IntToStr(TFile.GetSize(F)) + '|' + IntToStr(Trunc(TFile.GetLastWriteTimeUtc(F) * MSecsPerDay)) + ';';
end;

{ Checker vs writer on SharedUnit.pas: the doc-engine-refresh lines the checker
  offers as fixable (no 'not auto-fixed' suffix) go to pOffered; returns the
  count `lint --fix` (dry run) plans. }
function TReapScenario.Agreement(const pDb: string; out pOffered: TArray<string>; out pDetail: string): Integer;
begin
  var Rep: TDLProcResult:= Eng(['lint', FShared, '--db', pDb, '--project-rules', '--rule', DOC_REFRESH]);
  var Fix: TDLProcResult:= Eng(['lint', FShared, '--db', pDb, '--project-rules', '--rule', DOC_REFRESH, '--fix']);
  pOffered:= nil;
  for var L: string in Rep.Both.Split([#10]) do
    if L.Contains(DOC_REFRESH + ':') and not L.Contains(NOT_AUTO_FIXED) then pOffered:= pOffered + [L.Trim];
  var M: TMatch:= TRegEx.Match(Fix.Both, 'autofix: (\d+) fixable');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else 0;
  pDetail:= Format('offered=%d planned=%d', [Length(pOffered), Result]) + sLineBreak + Rep.Both + sLineBreak + Fix.Both;
end;

procedure TReapScenario.StepsAB;
begin
  var RL: TDLProcResult:= Eng(['index', TPath.Combine(FFx, 'lib'), '--db', FLibDb]);
  var RA: TDLProcResult:= Eng(['index', '--project', FProjA, '--db', FDbA, '--library-db', FLibDb]);
  var RB: TDLProcResult:= Eng(['index', '--project', FProjB, '--db', FDbB, '--library-db', FLibDb]);
  FRec.Check('I1', (RL.ExitCode = 0) and (RA.ExitCode = 0) and (RB.ExitCode = 0), RL.Both + RA.Both + RB.Both);
  var InA: Integer:= Inactive(FDbA);
  var InB: Integer:= Inactive(FDbB);
  FRec.Check('I2', (InA > 0) and (InB > 0), Format('ProjA=%d ProjB=%d', [InA, InB]));

  var DA: TDLProcResult:= DocA;
  var Work0: string:= FactAbove(FShared, RX_WORK);
  FRec.Check('A1', Ran(DA) and HasAll(Work0, [MB_A, E_MID, E_XWORK]), Work0 + sLineBreak + DA.Both);
  var Helper: string:= FactAbove(FPlain, RX_HELPER);
  FRec.Check('A2', Helper.Contains(MB_OTHER), Helper);
  FRec.Check('P1', (not Helper.Contains('OldCaller')) and Helper.Contains('SharedPlain.PlainWork (SharedPlain.pas)'), Helper);
  var Gone: string:= FactAbove(FShared, RX_GONE);
  FRec.Check('A3', Gone.Contains(MB_OTHER), Gone);
  FRec.Check('P2', (not Gone.Contains('OldGone')) and Gone.Contains(MB_A), Gone);

  var DB: TDLProcResult:= DocB;
  var Work1: string:= FactAbove(FShared, RX_WORK);
  var Plain1: string:= FactAbove(FPlain, RX_PLAINWORK);
  FRec.Check('B1', Ran(DB) and HasAll(Plain1, [MB_A, MB_B]), Plain1 + sLineBreak + DB.Both);
  FRec.Check('B2', Work1.Contains(MB_A), Work1);
  FRec.Check('B3', Work1.Contains(E_XWORK), Work1);
  FRec.Check('B4', Work1.Contains(E_MID), Work1);
  FRec.Check('B5', Work1.Contains('[ProjB]' + E_YWORK) and Work1.Contains('[ProjB]' + MB_B), Work1);
  var Mid1: string:= FactAbove(FShared, RX_MID, 'Calls:');
  FRec.Check('B7', Mid1.Contains('SharedUnit.TShared.Work') and TRegEx.IsMatch(DB.Both, 'REFUSED SharedUnit\.TShared\.Mid'),
    Mid1 + sLineBreak + DB.Both);
  var Gone1: string:= FactAbove(FShared, RX_GONE);
  FRec.Check('B6', HasAll(Gone1, [MB_A, MB_OTHER, MB_B]), Gone1);
end;

procedure TReapScenario.StepsCDP;
const
  ALL_TAGGED: array[0..4] of string = ('[ProjA]' + MB_A, '[ProjA]' + E_MID, '[ProjA]' + E_XWORK,
    '[ProjB]' + MB_B, '[ProjB]' + E_YWORK);
begin
  var DA2: TDLProcResult:= DocA;
  var Work2: string:= FactAbove(FShared, RX_WORK);
  FRec.Check('C1', Ran(DA2) and HasAll(Work2, ALL_TAGGED), Work2 + sLineBreak + DA2.Both);

  var ShaS: string:= TD2.Md5(FShared);
  var ShaP: string:= TD2.Md5(FPlain);
  DocB;
  DocA;
  FRec.Check('D1', (TD2.Md5(FShared) = ShaS) and (TD2.Md5(FPlain) = ShaP), FactAbove(FShared, RX_WORK));
  StepsE;

  var Dpr: string:= TPath.Combine(FFx, 'ProjA\ProjA.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('    S.Work;' + #13#10, ''), TEncoding.ASCII);
  Eng(['index', '--project', FProjA, '--db', FDbA, '--library-db', FLibDb]);
  var DA3: TDLProcResult:= DocA;
  FRec.Check('P3a', Ran(DA3), DA3.Both);
  var Work3: string:= FactAbove(FShared, RX_WORK);
  FRec.Check('P3', (not Work3.Contains(MB_A)) and HasAll(Work3, ['[ProjA]' + E_MID, '[ProjA]' + E_XWORK,
    '[ProjB]' + MB_B, '[ProjB]' + E_YWORK]), Work3 + sLineBreak + DA3.Both);
end;

{ E: ProjB's checker agrees with ProjB's writers (TAILS167 R2; RED before the fix). }
procedure TReapScenario.StepsE;
begin
  var DdMid: TDLProcResult:= Eng(['doc-drift', '--qname', 'SharedUnit.TShared.Mid', '--db', FDbB]);
  { 2.4 FPFIX24-8 P1 (owner ruling O-FP1): Mid's block names ProjA facts ProjB's index cannot vouch for, so the checker
    is now SILENT about it (a limit of the index, not drift) instead of reporting it not-auto-fixed; it still never offers
    it as fixable. E2 is the positive control: the same checker does offer ProjB's vouchable blocks. }
  FRec.Check('E1', (DdMid.ExitCode = 0) and not DdMid.Both.Contains('ddFactsBlockStale')
    and not DdMid.Both.Contains('[FIXABLE]'), DdMid.Both);
  var Offered: TArray<string>;
  var Detail: string;
  var Planned: Integer:= Agreement(FDbB, Offered, Detail);
  FRec.Check('E2', (Length(Offered) = Planned) and (Planned > 0), Detail);
end;

{ P4: the checker DOES fire on an out-of-project unit (shared\ is outside ProjA\): a
  stale vouchable untagged caller is offered as fixable and the writer rewrites it. }
procedure TReapScenario.StepsP4;
begin
  TFile.WriteAllText(FShared, TFile.ReadAllText(FShared).Replace('Called from: ' + MB_OTHER + ', ',
    'Called from: ' + MB_OTHER + ', SharedUnit.TShared.OldGone (SharedUnit.pas), '), TEncoding.ASCII);
  IndexBoth;
  var GoneDoc: Integer:= DocStart(FShared, RX_GONE);
  var Offered: TArray<string>;
  var Detail: string;
  var Planned: Integer:= Agreement(FDbA, Offered, Detail);
  FRec.Check('P4a', FactAbove(FShared, RX_GONE).Contains('OldGone') and (GoneDoc > 0) and (Length(Offered) = 1)
    and TRegEx.IsMatch(Offered[0], ':' + IntToStr(GoneDoc) + ':\d+\s') and (Planned = 1),
    Format('gone doc line=%d ', [GoneDoc]) + Detail);
  var DryA: TDLProcResult:= Eng(['document', '--project', FProjA, '--db', FDbA, '--document-third-party']);
  FRec.Check('P4b', TRegEx.IsMatch(DryA.Both, 'delete lines ' + IntToStr(GoneDoc) + '\.\.'), DryA.Both);
end;

procedure TReapScenario.Run(const pWork: string);
begin
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FFx);
  var Reg: string:= TPath.Combine(pWork, 'bds-registry.json');
  var LibJ: string:= TPath.Combine(FFx, 'lib').Replace('\', '\\');
  var LibPath: string:= '{ "Search Path": "' + LibJ + '", "Browsing Path": "" }';
  TDLWorkDir.WriteAsciiCrlf(Reg, '{ "37.0": { "RootDir": "C:\\NoStudio", "Library": { "Win32": ' + LibPath +
    ', "Win64": ' + LibPath + ' }, "Environment Variables": {} } }');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FFx, '.drag-lint.json'), '{ "settings": { "conditionalCopies": "auto" } }');
  var Before: string:= RealLibs;
  Winapi.Windows.SetEnvironmentVariable(ENV_REGISTRY, PChar(Reg));
  try
    StepsAB;
    StepsCDP;
    StepsP4;
  finally
    Winapi.Windows.SetEnvironmentVariable(ENV_REGISTRY, nil);
  end;
  FRec.Check('R1', RealLibs = Before, 'real platform library changed');
end;

procedure TDLD2ReapCrossProjectTest.SetupFixture;
begin
  FRec := TD2Rec.Create;
  FWork:= TDLWorkDir.New('d2reapxproj');
  var S: TReapScenario:= TReapScenario.Create(FRec, FWork);
  try
    S.Run(FWork);
  finally
    S.Free;
  end;
end;

procedure TDLD2ReapCrossProjectTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FreeAndNil(FRec);
end;

procedure TDLD2ReapCrossProjectTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLD2ReapCrossProjectTest.I1Indexed;
begin
  Expect('I1');
end;

procedure TDLD2ReapCrossProjectTest.I2BuildsDiffer;
begin
  Expect('I2');
end;

procedure TDLD2ReapCrossProjectTest.A1ProjAWrote;
begin
  Expect('A1');
end;

procedure TDLD2ReapCrossProjectTest.A2PlainForeignKept;
begin
  Expect('A2');
end;

procedure TDLD2ReapCrossProjectTest.P1PlainDeletedReaped;
begin
  Expect('P1');
end;

procedure TDLD2ReapCrossProjectTest.A3CondForeignKept;
begin
  Expect('A3');
end;

procedure TDLD2ReapCrossProjectTest.P2CondDeletedReaped;
begin
  Expect('P2');
end;

procedure TDLD2ReapCrossProjectTest.B1NoDivergence;
begin
  Expect('B1');
end;

procedure TDLD2ReapCrossProjectTest.B2MainBlockKept;
begin
  Expect('B2');
end;

procedure TDLD2ReapCrossProjectTest.B3CallerCompiledOut;
begin
  Expect('B3');
end;

procedure TDLD2ReapCrossProjectTest.B4CallCompiledOut;
begin
  Expect('B4');
end;

procedure TDLD2ReapCrossProjectTest.B5ProjBAdds;
begin
  Expect('B5');
end;

procedure TDLD2ReapCrossProjectTest.B6GoneKept;
begin
  Expect('B6');
end;

procedure TDLD2ReapCrossProjectTest.B7OutboundRefused;
begin
  Expect('B7');
end;

procedure TDLD2ReapCrossProjectTest.C1BothTagged;
begin
  Expect('C1');
end;

procedure TDLD2ReapCrossProjectTest.D1FixedPoint;
begin
  Expect('D1');
end;

procedure TDLD2ReapCrossProjectTest.E1RefusedNotFixable;
begin
  Expect('E1');
end;

procedure TDLD2ReapCrossProjectTest.E2CheckerAgreesWithFix;
begin
  Expect('E2');
end;

procedure TDLD2ReapCrossProjectTest.P3aRan;
begin
  Expect('P3a');
end;

procedure TDLD2ReapCrossProjectTest.P3OwnTagReaped;
begin
  Expect('P3');
end;

procedure TDLD2ReapCrossProjectTest.P4aCheckerFiresOutOfProject;
begin
  Expect('P4a');
end;

procedure TDLD2ReapCrossProjectTest.P4bWriterRewritesIt;
begin
  Expect('P4b');
end;

procedure TDLD2ReapCrossProjectTest.R1RealLibsUntouched;
begin
  Expect('R1');
end;


initialization
  TDUnitX.RegisterTestFixture(TDLD2ReapCrossProjectTest);

end.