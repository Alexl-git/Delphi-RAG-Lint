unit DLT.T5as3.ProjectTags;

/// <summary>Project tags on the shared-unit facts block: two projects document one shared unit, each owns its tagged entries, legacy entries survive, runs converge; doc-forget; Covered by; project-name sources (run_doc_project_tags.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_project_tags.ps1: one test per runner Check. Every engine call is in-process, one at a time. The runner's DlSqlite Exec/Scalar (project_tag row) become FireDAC (TT53.DbExec / DbScalar). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>Shared unit uShared documented through ProjA and ProjB (run_doc_project_tags.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3ProjectTagsTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ProjectTagCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Doc1.Util,
  DLT.T5as3.Common;

const
  PING_PAT = '^\[ProjB\]Test\.Shared\.TSharedTests\.Ping_works( \(unverified\))?$';
  GONE_TEST = 'Test.Gone.TGoneTests.Old_works';

function IdA(pN: Integer): string; begin Result:= 'A: uA.A' + pN.ToString + ' is present and tagged [ProjA]'; end;
function IdB(pN: Integer): string; begin Result:= 'B: [ProjA]uA.A' + pN.ToString + ' is left as it stands'; end;

/// <summary>Every check id in runner order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['setup: ProjA index does NOT hold uB', 'setup: ProjB index does NOT hold uA', 'setup: the legacy block is in place',
    'setup: the unit is NOT marked dl:shared (participation is derived)', 'A: document --apply ran',
    'A: ProjB caller SURVIVES (the ENG-4 loss)', 'A: an entry in a unit no index holds survives, untagged', 'A: the list is WHOLE -- no (+N more) window'];
  for var N: Integer:= 1 to 6 do  // dl:ok magic-literal@972e -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Result:= Result + [IdA(N)];
  Result:= Result + ['A: exactly eight entries', 'A: a PRIVATE unit carries no tag', 'A: the checker agrees -- no drift after A write',
    'B: its own legacy entry is now tagged [ProjB]'];
  for var N: Integer:= 1 to 6 do  // dl:ok magic-literal@972e -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Result:= Result + [IdB(N)];
  Result:= Result + ['B: the unclaimed legacy entry survives',
    'CONVERGED: no drift under ProjA', 'CONVERGED: a second ProjA run is byte-identical', 'CONVERGED: no drift under ProjB', 'CONVERGED: a second ProjB run is byte-identical',
    'setup: uB has left ProjB index', 'REAP: B tagged entry for a unit it no longer holds is gone', 'REAP: B new caller is recorded', 'REAP: A entries untouched',
    'REAP CONTROL: the UNTAGGED unseen entry is still preserved', 'REAP: A next run does not touch B entries',
    'FORGET --list-tags counts ProjA x6', 'FORGET --list-tags counts ProjB x1', 'FORGET --list-tags counts the untagged leftover',
    'FORGET dry run reports six removals', 'FORGET dry run writes nothing', 'FORGET --rename renames in place', 'FORGET --untagged drops the unclaimed leftover',
    'FORGET --project removes the tag case-insensitively; emptied entries go', 'FORGET the fence is the scope -- prose is untouched', 'FORGET with no operation is a usage error',
    'COVERED setup: the legacy Covered-by line is in place', 'COVERED 1: B renders its test tagged [ProjB]', 'COVERED 1: the untagged legacy test entry survives B render',
    'COVERED 2: A (which cannot see the test) keeps B entry', 'COVERED 2: A keeps the legacy entry',
    'COVERED CONVERGED: no drift under ProjA', 'COVERED CONVERGED: a second ProjA run is byte-identical', 'COVERED CONVERGED: no drift under ProjB', 'COVERED CONVERGED: a second ProjB run is byte-identical',
    'COVERED 3: B reaps its own entry for the deleted test', 'COVERED 3 CONTROL: the untagged legacy entry is still preserved',
    'NAME setup: A six callers carry [ProjA] again', 'NAME setup: ProjA indexed into a DB NOT named after it', 'NAME: doc-drift through that DB sees no drift on [ProjA] entries',
    'NAME: lint --rule doc-drift through that DB reports 0 drift', 'NAME: document --apply through that DB leaves the block byte-identical', 'NAME: no entry is ever tagged with the DB file name',
    'FALLBACK setup: the copy has no project_tag row', 'FALLBACK: with no stored tag the DB base name tags the entries'];
end;

/// <summary>Runs an engine verb and returns merged output and exit code (the runner Run).</summary>
function Run(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TD1.Spawn(pArgs, pWork);
  Result.StdOut:= Result.StdOut + Result.StdErr;
end;

/// <summary>The /// block above the first line of a file matching a declaration pattern, joined with LF; '' when none.</summary>
function BlockAbove(const pPath, pDecl: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
  var D: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TD1.M(Ls[I], pDecl) then
    begin
      D:= I;
      Break;
    end;
  if D < 0 then Exit;
  for var I: Integer:= D - 1 downto 0 do
  begin
    if not TRegEx.IsMatch(Ls[I], '^\s*///') then Break;
    Result:= Ls[I] + (if Result = '' then '' else #10 + Result);
  end;
end;

/// <summary>The text of a labelled fact paragraph, '' when absent.</summary>
function Fact(const pBlock, pLabel: string): string;
begin
  var M: TMatch:= TRegEx.Match(pBlock, pLabel + ': ([^<]*)</para>', [roIgnoreCase]);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

/// <summary>Splits a fact list on commas that are outside square brackets.</summary>
function Entries(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var Cur: string:= '';
  for var Ch: Char in pLine do
  begin
    if Ch = '[' then Inc(Depth) else if Ch = ']' then Dec(Depth);
    if (Ch = ',') and (Depth = 0) then
    begin
      Result:= Result + [Cur.Trim];
      Cur:= '';
    end
    else Cur:= Cur + Ch;  // dl:ok concat-in-loop@d4b4 -- REVIEWED 2026-12-07 DTEST5A: tiny fixture strings, bounded
  end;
  if Cur.Trim <> '' then Result:= Result + [Cur.Trim];
end;

/// <summary>PowerShell -contains: case-insensitive exact element match.</summary>
function Has(const pEs: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var E: string in pEs do
    if SameText(E, pItem) then Exit(True);
end;

/// <summary>Number of entries that start with a prefix (PowerShell -like prefix*), case-insensitive.</summary>
function CountStarting(const pEs: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var E: string in pEs do
    if E.StartsWith(pPrefix, True) then Inc(Result);
end;

/// <summary>Number of entries matching a pattern.</summary>
function CountMatching(const pEs: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var E: string in pEs do
    if TD1.M(E, pPattern) then Inc(Result);
end;

/// <summary>Writes a unit as 7-bit ASCII with CRLF.</summary>
procedure PutUnit(const pPath: string; const pLines: array of string);
begin
  TD1.Put(pPath, string.Join(#10, pLines) + #10);
end;

procedure TDLT5as3ProjectTagsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('t5projtags');
  var ShrDir: string:= FWork + '\shared';
  var AppA: string:= FWork + '\appA';
  var AppB: string:= FWork + '\appB';
  for var D: string in [ShrDir, AppA, AppB] do
    TDirectory.CreateDirectory(D);
  var DbA: string:= FWork + '\ProjA.sqlite';
  var DbB: string:= FWork + '\ProjB.sqlite';
  var UShared: string:= ShrDir + '\uShared.pas';
  var IndexA: TProc:= procedure begin Run(['index', '--project', AppA + '\ProjA.dpr', '--db', DbA], FWork); end;
  var IndexB: TProc:= procedure begin Run(['index', '--project', AppB + '\ProjB.dpr', '--db', DbB], FWork); end;
  var Shared: TFunc<string>:= function: string begin Result:= BlockAbove(UShared, '^procedure SharedProc;'); end;
  var Md5: TFunc<string>:= function: string begin Result:= TD1.Md5(UShared); end;
  PutUnit(UShared, ['unit uShared;', '', 'interface', '', 'procedure SharedProc;', '', 'implementation', '', 'procedure SharedProc;', 'begin', 'end;', '', 'end.']);
  PutUnit(AppA + '\uA.pas', ['unit uA;', 'interface', 'procedure A1;', 'procedure A2;', 'procedure A3;', 'procedure A4;', 'procedure A5;', 'procedure A6;', 'procedure APrivate;',
    'implementation', 'uses uShared;', 'procedure A1; begin SharedProc; end;', 'procedure A2; begin SharedProc; end;', 'procedure A3; begin SharedProc; end;',
    'procedure A4; begin SharedProc; end;', 'procedure A5; begin SharedProc; end;', 'procedure A6; begin SharedProc; APrivate; end;', 'procedure APrivate; begin end;', 'end.']);
  PutUnit(AppA + '\ProjA.dpr', ['program ProjA;', 'uses uShared in ''..\shared\uShared.pas'', uA in ''uA.pas'';', 'begin', 'end.']);
  PutUnit(AppB + '\uB.pas', ['unit uB;', 'interface', 'procedure BCaller;', 'implementation', 'uses uShared;', 'procedure BCaller; begin SharedProc; end;', 'end.']);
  PutUnit(AppB + '\uB2.pas', ['unit uB2;', 'interface', 'procedure BCaller2;', 'implementation', 'uses uShared;', 'procedure BCaller2; begin SharedProc; end;', 'end.']);
  PutUnit(AppB + '\ProjB.dpr', ['program ProjB;', 'uses uShared in ''..\shared\uShared.pas'', uB in ''uB.pas'';', 'begin', 'end.']);
  IndexA();
  IndexB();
  FRec.Add('setup: ProjA index does NOT hold uB', not TD1.M(Run(['query', '--name', 'BCaller', '--db', DbA], FWork).StdOut, 'uB\.BCaller'));
  FRec.Add('setup: ProjB index does NOT hold uA', not TD1.M(Run(['query', '--name', 'A1', '--db', DbB], FWork).StdOut, 'uA\.A1'));
  var T: string:= TD1.Get(UShared);
  T:= T.Replace('interface'#13#10#13#10'procedure SharedProc;',
    'interface'#13#10#13#10'/// <remarks>'#13#10'/// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '/// <para>Called from: uA.A1 (uA.pas), uA.A2 (uA.pas), uB.BCaller (uB.pas), uGone.Old (uGone.pas), uA.A3 (uA.pas) (+3 more)</para>'#13#10 +
    '/// <!-- drag-lint:auto END -->'#13#10'/// </remarks>'#13#10'procedure SharedProc;');
  TFile.WriteAllText(UShared, T, TEncoding.ASCII);
  FRec.Add('setup: the legacy block is in place', TD1.M(Shared(), 'uB\.BCaller.*\(\+3 more\)'));
  FRec.Add('setup: the unit is NOT marked dl:shared (participation is derived)', not TD1.M(T, 'dl:shared'));
  IndexA();
  IndexB();
  var R: TDLProcResult:= Run(['document', '--unit', UShared, '--db', DbA, '--apply', '--no-backup'], FWork);
  FRec.Add('A: document --apply ran', R.ExitCode = 0, R.StdOut.Trim);
  var Cf: string:= Fact(Shared(), 'Called from');
  var Es: TArray<string>:= Entries(Cf);
  FRec.Add('A: ProjB caller SURVIVES (the ENG-4 loss)', Has(Es, 'uB.BCaller (uB.pas)'), Cf);
  FRec.Add('A: an entry in a unit no index holds survives, untagged', Has(Es, 'uGone.Old (uGone.pas)'), Cf);
  FRec.Add('A: the list is WHOLE -- no (+N more) window', not TD1.M(Cf, '\(\+\d+ more\)'), Cf);
  for var N: Integer:= 1 to 6 do  // dl:ok magic-literal@972e -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    FRec.Add(IdA(N), Has(Es, '[ProjA]uA.A' + N.ToString + ' (uA.pas)'));
  FRec.Add('A: exactly eight entries', Length(Es) = 8, Length(Es).ToString + ': ' + Cf);  // dl:ok magic-literal@9dc2 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  Run(['document', '--unit', AppA + '\uA.pas', '--db', DbA, '--apply', '--no-backup'], FWork);
  FRec.Add('A: a PRIVATE unit carries no tag', not TD1.M(TD1.Get(AppA + '\uA.pas'), '\[ProjA\]'));
  IndexA();
  IndexB();
  var Drift: string:= Run(['doc-drift', '--qname', 'uShared.SharedProc', '--db', DbA], FWork).StdOut;
  FRec.Add('A: the checker agrees -- no drift after A write', not TD1.M(Drift, 'ddFactsBlockStale'), Drift.Trim);
  Run(['document', '--unit', UShared, '--db', DbB, '--apply', '--no-backup'], FWork);
  Cf:= Fact(Shared(), 'Called from');
  Es:= Entries(Cf);
  FRec.Add('B: its own legacy entry is now tagged [ProjB]', Has(Es, '[ProjB]uB.BCaller (uB.pas)'), Cf);
  for var N: Integer:= 1 to 6 do  // dl:ok magic-literal@972e -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    FRec.Add(IdB(N), Has(Es, '[ProjA]uA.A' + N.ToString + ' (uA.pas)'));
  FRec.Add('B: the unclaimed legacy entry survives', Has(Es, 'uGone.Old (uGone.pas)'), Cf);
  IndexA();
  IndexB();
  for var P: Integer:= 0 to 1 do
  begin
    var Tag: string:= if P = 0 then 'A' else 'B';
    var Db: string:= if P = 0 then DbA else DbB;
    var D2: string:= Run(['doc-drift', '--qname', 'uShared.SharedProc', '--db', Db], FWork).StdOut;
    FRec.Add('CONVERGED: no drift under Proj' + Tag, not TD1.M(D2, 'ddFactsBlockStale'), D2.Trim);
    var H: string:= Md5();
    Run(['document', '--unit', UShared, '--db', Db, '--apply', '--no-backup'], FWork);
    FRec.Add('CONVERGED: a second Proj' + Tag + ' run is byte-identical', Md5() = H);
  end;
  PutUnit(AppB + '\ProjB.dpr', ['program ProjB;', 'uses uShared in ''..\shared\uShared.pas'', uB2 in ''uB2.pas'';', 'begin', 'end.']);
  IndexB();
  FRec.Add('setup: uB has left ProjB index', not TD1.M(Run(['query', '--name', 'BCaller', '--db', DbB, '--exact'], FWork).StdOut, 'uB\.BCaller \(|uB\.pas'));
  Run(['document', '--unit', UShared, '--db', DbB, '--apply', '--no-backup'], FWork);
  Cf:= Fact(Shared(), 'Called from');
  Es:= Entries(Cf);
  FRec.Add('REAP: B tagged entry for a unit it no longer holds is gone', not Has(Es, '[ProjB]uB.BCaller (uB.pas)') and not TD1.M(Cf, 'uB\.BCaller'), Cf);
  FRec.Add('REAP: B new caller is recorded', Has(Es, '[ProjB]uB2.BCaller2 (uB2.pas)'), Cf);
  FRec.Add('REAP: A entries untouched', CountStarting(Es, '[ProjA]') = 6, Cf);  // dl:ok magic-literal@808c -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('REAP CONTROL: the UNTAGGED unseen entry is still preserved', Has(Es, 'uGone.Old (uGone.pas)'), Cf);
  IndexA();
  var H1: string:= Md5();
  Run(['document', '--unit', UShared, '--db', DbA, '--apply', '--no-backup'], FWork);
  FRec.Add('REAP: A next run does not touch B entries', Md5() = H1);
  var Lt: string:= Run(['doc-forget', '--scope', ShrDir, '--list-tags'], FWork).StdOut;
  FRec.Add('FORGET --list-tags counts ProjA x6', TD1.M(Lt, '(?m)^\s*6\s+ProjA\s*$'), Lt.Trim);
  FRec.Add('FORGET --list-tags counts ProjB x1', TD1.M(Lt, '(?m)^\s*1\s+ProjB\s*$'));
  FRec.Add('FORGET --list-tags counts the untagged leftover', TD1.M(Lt, '(?m)^\s*1\s+\(untagged'));
  var H2: string:= Md5();
  R:= Run(['doc-forget', '--scope', ShrDir, '--project', 'ProjA'], FWork);
  FRec.Add('FORGET dry run reports six removals', TD1.M(R.StdOut, '6 tag\(s\) removed'), R.StdOut.Trim);
  FRec.Add('FORGET dry run writes nothing', Md5() = H2);
  Run(['doc-forget', '--scope', ShrDir, '--rename', 'ProjB=Bee', '--apply', '--no-backup'], FWork);
  FRec.Add('FORGET --rename renames in place', Has(Entries(Fact(Shared(), 'Called from')), '[Bee]uB2.BCaller2 (uB2.pas)'), Fact(Shared(), 'Called from'));
  Run(['doc-forget', '--scope', UShared, '--untagged', '--apply', '--no-backup'], FWork);
  FRec.Add('FORGET --untagged drops the unclaimed leftover', not TD1.M(Fact(Shared(), 'Called from'), 'uGone'), Fact(Shared(), 'Called from'));
  Run(['doc-forget', '--scope', ShrDir, '--project', 'proja', '--apply', '--no-backup'], FWork);
  Es:= Entries(Fact(Shared(), 'Called from'));
  FRec.Add('FORGET --project removes the tag case-insensitively; emptied entries go', (Length(Es) = 1) and (Es[0] = '[Bee]uB2.BCaller2 (uB2.pas)'), string.Join(' | ', Es));
  var Prose: string:= FWork + '\prose.pas';
  PutUnit(Prose, ['unit prose;', 'interface', '/// Mentions Called from: [ProjA]uA.A1 (uA.pas) in prose.', 'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  var H3: string:= TD1.Md5(Prose);
  Run(['doc-forget', '--scope', Prose, '--project', 'ProjA', '--apply', '--no-backup'], FWork);
  FRec.Add('FORGET the fence is the scope -- prose is untouched', TD1.Md5(Prose) = H3);
  R:= Run(['doc-forget', '--scope', Prose], FWork);
  FRec.Add('FORGET with no operation is a usage error', R.ExitCode = 2, 'exit ' + R.ExitCode.ToString);
  var Ls: TArray<string>:= TD1.Lines(TD1.Get(UShared));
  var Cov: string:= '';
  if (Length(Ls) > 0) and (Ls[High(Ls)] = '') then SetLength(Ls, Length(Ls) - 1);
  for var L: string in Ls do
  begin
    Cov:= Cov + L + #13#10;
    if TD1.M(L, '^\s*/// <para>Called from: ') then Cov:= Cov + '/// <para>Covered by: ' + GONE_TEST + '</para>'#13#10;
  end;
  TFile.WriteAllText(UShared, Cov, TEncoding.ASCII);
  FRec.Add('COVERED setup: the legacy Covered-by line is in place', Fact(Shared(), 'Covered by') = GONE_TEST, Fact(Shared(), 'Covered by'));
  PutUnit(AppB + '\Test.Shared.pas', ['unit Test.Shared;', 'interface', 'type', '  TSharedTests = class', '  public', '    procedure Ping_works;', '  end;',
    'implementation', 'uses uShared;', 'procedure TSharedTests.Ping_works;', 'begin', '  SharedProc;', 'end;', 'end.']);
  PutUnit(AppB + '\ProjB.dpr', ['program ProjB;', 'uses uShared in ''..\shared\uShared.pas'', uB2 in ''uB2.pas'', Test.Shared in ''Test.Shared.pas'';', 'begin', 'end.']);
  IndexA();
  IndexB();
  Run(['document', '--unit', UShared, '--db', DbB, '--apply', '--no-backup'], FWork);
  var Cb: string:= Fact(Shared(), 'Covered by');
  var Ce: TArray<string>:= Entries(Cb);
  FRec.Add('COVERED 1: B renders its test tagged [ProjB]', CountMatching(Ce, PING_PAT) = 1, Cb);
  FRec.Add('COVERED 1: the untagged legacy test entry survives B render', Has(Ce, GONE_TEST), Cb);
  Run(['document', '--unit', UShared, '--db', DbA, '--apply', '--no-backup'], FWork);
  Cb:= Fact(Shared(), 'Covered by');
  Ce:= Entries(Cb);
  FRec.Add('COVERED 2: A (which cannot see the test) keeps B entry', CountMatching(Ce, PING_PAT) = 1, Cb);
  FRec.Add('COVERED 2: A keeps the legacy entry', Has(Ce, GONE_TEST), Cb);  // dl:ok duplicate-code@c7dc -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  IndexA();
  IndexB();
  for var P: Integer:= 0 to 1 do
  begin
    var Tag: string:= if P = 0 then 'A' else 'B';
    var Db: string:= if P = 0 then DbA else DbB;
    var D3: string:= Run(['doc-drift', '--qname', 'uShared.SharedProc', '--db', Db], FWork).StdOut;
    FRec.Add('COVERED CONVERGED: no drift under Proj' + Tag, not TD1.M(D3, 'ddFactsBlockStale'), D3.Trim);
    var H: string:= Md5();
    Run(['document', '--unit', UShared, '--db', Db, '--apply', '--no-backup'], FWork);
    FRec.Add('COVERED CONVERGED: a second Proj' + Tag + ' run is byte-identical', Md5() = H);
  end;
  PutUnit(AppB + '\ProjB.dpr', ['program ProjB;', 'uses uShared in ''..\shared\uShared.pas'', uB2 in ''uB2.pas'';', 'begin', 'end.']);
  TFile.Move(AppB + '\Test.Shared.pas', FWork + '\Test.Shared.pas.gone');
  IndexB();
  Run(['document', '--unit', UShared, '--db', DbB, '--apply', '--no-backup'], FWork);
  Cb:= Fact(Shared(), 'Covered by');
  Ce:= Entries(Cb);
  FRec.Add('COVERED 3: B reaps its own entry for the deleted test', CountMatching(Ce, 'Ping_works') = 0, Cb);
  FRec.Add('COVERED 3 CONTROL: the untagged legacy entry is still preserved', Has(Ce, GONE_TEST), Cb);
  IndexA();
  Run(['document', '--unit', UShared, '--db', DbA, '--apply', '--no-backup'], FWork);
  Cf:= Fact(Shared(), 'Called from');
  FRec.Add('NAME setup: A six callers carry [ProjA] again', CountStarting(Entries(Cf), '[ProjA]') = 6, Cf);  // dl:ok magic-literal@40d1 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  var DbX: string:= FWork + '\not-the-project-name.sqlite';
  R:= Run(['index', '--project', AppA + '\ProjA.dpr', '--db', DbX], FWork);
  FRec.Add('NAME setup: ProjA indexed into a DB NOT named after it', R.ExitCode = 0);
  var D4: string:= Run(['doc-drift', '--qname', 'uShared.SharedProc', '--db', DbX], FWork).StdOut;
  FRec.Add('NAME: doc-drift through that DB sees no drift on [ProjA] entries', not TD1.M(D4, 'ddFactsBlockStale'), D4.Trim);
  var Lint: string:= Run(['lint', UShared, '--db', DbX, '--rule', 'doc-engine-refresh', '--project-rules'], FWork).StdOut;
  FRec.Add('NAME: lint --rule doc-drift through that DB reports 0 drift', not TD1.M(Lint, '\] doc-(drift|engine-refresh)'), Lint.Trim);
  var H4: string:= Md5();
  Run(['document', '--unit', UShared, '--db', DbX, '--apply', '--no-backup'], FWork);
  FRec.Add('NAME: document --apply through that DB leaves the block byte-identical', Md5() = H4, Fact(Shared(), 'Called from'));
  FRec.Add('NAME: no entry is ever tagged with the DB file name', not TD1.M(TD1.Get(UShared), 'not-the-project-name'), Fact(Shared(), 'Called from'));
  var DbL: string:= FWork + '\LegacyName.sqlite';
  TFile.Copy(DbX, DbL);
  TT53.DbExec(DbL, ['DELETE FROM schema_meta WHERE key=''project_tag''']);
  var Left: string:= TT53.DbScalar(DbL, 'SELECT COUNT(*) FROM schema_meta WHERE key=''project_tag''');
  FRec.Add('FALLBACK setup: the copy has no project_tag row', Left.Trim = '0', 'rows=' + Left);
  Run(['document', '--unit', UShared, '--db', DbL, '--apply', '--no-backup'], FWork);
  Cf:= Fact(Shared(), 'Called from');
  FRec.Add('FALLBACK: with no stored tag the DB base name tags the entries', CountStarting(Entries(Cf), '[LegacyName,ProjA]') = 6, Cf);  // dl:ok magic-literal@1094 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
end;

procedure TDLT5as3ProjectTagsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3ProjectTagsTest.ProjectTagCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ProjectTagCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as3ProjectTagsTest);

end.
