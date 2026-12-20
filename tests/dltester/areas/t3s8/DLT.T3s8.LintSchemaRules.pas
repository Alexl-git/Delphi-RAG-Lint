unit DLT.T3s8.LintSchemaRules;

/// <summary>Twin of run_lint_schema_rules.ps1 (1.53 lane FR-LINT): schema-maxlen-drift (rule 1) and schema-length-bound (rule 2) read the char lengths from the FIELD REPOSITORY (owner ruling FR-3), never from the index. Fixture tests\lint\schema (repo.txt = the #DLREPO 2 text backup with the schema facts + one DL_EXCEPTIONS row): T1 constants, T2 literals, T3 rule 2 (code and DFM), T7 binding not bare names, T4 silence / banner, T5 the DL_EXCEPTIONS row, T8 a configured but missing repository is said once, T9 stale positions, T6 `lint FILE`, T10 the notice channel (stderr only).</summary>
/// <remarks>46 runner checks -> 46 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout and stderr merged where the runner merges them, apart for T10). One scratch copy of the fixture per scenario (facts, norepo, nofacts, except, missing, stale), each restored from a repository backup with `repo restore`, indexed with `index --project`, its schema.sql indexed and linked with `link-orm`. The line numbers of the expectations are looked up in the ORIGINAL fixture files by needle, as the runner does. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_schema_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8LintSchemaRulesTest = class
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
    procedure T1LintSchemaRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  FIX_REL = 'tests\lint\schema';
  MSCLIST_LINKS = 3;
  TOTAL_SCHEMA_FINDINGS = 10;
  EXC_ORDERS_BOUND_LEFT = 2;
  EXC_NOTE_DRIFT_LEFT = 2;
  PER_FILE_FINDINGS = 2;
  PREVIEW_LEN = 80;
  RULE_DRIFT = 'schema-maxlen-drift';
  RULE_BOUND = 'schema-length-bound';
  // positive-control: schema-maxlen-drift
  // positive-control: schema-length-bound
  PAS_BOUNDS = 'uBounds.pas';
  PAS_MAXLEN = 'uMaxLen.pas';
  PAS_SHADOW = 'uShadow.pas';
  PAS_MAIN = 'fMain.pas';
  DFM_MAIN = 'fMain.dfm';
  BANNER_RX = 'schema facts 2026-11-22T12:00:00Z \(ddl\) from schema\.dlrepo';

type
  /// <summary>One finding of lint-all --json (the fields the runner reads).</summary>
  TFind = record
    Rule: string;
    FileLeaf: string;
    Line: Integer;
    Msg: string;
  end;

  /// <summary>A scenario: its fixture copy, project and index DB.</summary>
  TScenario = record
    Dir: string;
    Proj: string;
    Db: string;
  end;

  /// <summary>The runner's Get-SchemaFindings result.</summary>
  TSchemaRun = record
    Findings: TArray<TFind>;
    Lines: TArray<string>;
    All: Integer;
  end;

/// <summary>Parses a findings array (bare array, field start_line).</summary>
function ParseFinds(const pText: string; out pAll: Integer): TArray<TFind>;
begin
  Result:= nil;
  pAll:= 0;
  var Doc: TJSONValue:= (if Trim(pText) = '' then nil else TJSONObject.ParseJSONValue(Trim(pText)));
  try
    if Doc is TJSONArray then
    begin
      pAll:= TJSONArray(Doc).Count;
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var F: TFind:= Default(TFind);
        var Path: string;
        E.TryGetValue<string>('rule', F.Rule);
        E.TryGetValue<string>('file_path', Path);
        E.TryGetValue<Integer>('start_line', F.Line);
        E.TryGetValue<string>('message', F.Msg);
        F.FileLeaf:= TPath.GetFileName(Path);
        Result:= Result + [F];
      end;
    end;
  finally
    Doc.Free;
  end;
end;

/// <summary>Output lines of an engine call (merged text split on line breaks).</summary>
function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>How many of the lines match a regex.</summary>
function CountMatching(const pLines: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if C4Rx(L, pRx) then
      Inc(Result);
end;

/// <summary>The runner's New-Scenario: a fixture copy, optionally restored from a repository backup, indexed and linked.</summary>
/// <param name="pRepoBackup">The #DLREPO text to restore; ignored when pNoRepo.</param>
/// <param name="pNoRepo">True removes the project config (no fieldRepository), as a null backup does.</param>
function NewScenario(pFx: TC4Fx; const pName, pRepoBackup: string; pNoRepo: Boolean): TScenario;
begin
  Result.Dir:= pFx.P(pName);
  pFx.CopyFixture(FIX_REL, pName);
  var Cfg: string:= TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json');
  if pNoRepo then
    TFile.Delete(Cfg)
  else
  begin
    var Bk: string:= pFx.P(pName + '.txt');
    TFile.WriteAllText(Bk, pRepoBackup, TEncoding.ASCII);
    TT3.Go(pFx, ['repo', 'restore', '--in', Bk, '--repo', TPath.Combine(Result.Dir, 'schema.dlrepo')]);
  end;
  Result.Proj:= TPath.Combine(Result.Dir, 'SchemaLintFixture.dproj');
  Result.Db:= TPath.Combine(Result.Dir, '_D-RAG\SchemaLintFixture.sqlite');
  var SqlDb: string:= pFx.P(pName + '-sql.sqlite');
  TT3.Go(pFx, ['index', '--project', Result.Proj, '--db', Result.Db]);
  TT3.Go(pFx, ['index', TPath.Combine(Result.Dir, 'schema.sql'), '--db', SqlDb]);
  TT3.Go(pFx, ['link-orm', '--db', SqlDb, '--db', Result.Db]);   // rows land in the LAST --db
end;

/// <summary>The runner's Get-SchemaFindings: lint-all as JSON (written with --output), the schema-* findings, the merged output lines and the total finding count.</summary>
function SchemaFindings(pFx: TC4Fx; const pSc: TScenario): TSchemaRun;
begin
  var JsonFile: string:= TPath.Combine(pSc.Dir, 'lint.json');
  var R: TDLProcResult:= TT3.Go(pFx, ['lint-all', '--db', pSc.Db, '--project', pSc.Proj, '--json', '--output', JsonFile]);
  Result.Lines:= LinesOf(R.Both);
  Result.All:= 0;
  Result.Findings:= nil;
  if TFile.Exists(JsonFile) then
    for var F: TFind in ParseFinds(TFile.ReadAllText(JsonFile), Result.All) do
      if F.Rule.StartsWith('schema-') then
        Result.Findings:= Result.Findings + [F];
end;

/// <summary>The runner's Has: exactly one finding of the rule in the file at the line.</summary>
function Has(const pF: TArray<TFind>; const pRule, pFile: string; pLine: Integer): Boolean;
begin
  var N: Integer:= 0;
  for var X: TFind in pF do
    if (X.Rule = pRule) and (X.FileLeaf = pFile) and (X.Line = pLine) then
      Inc(N);
  Result:= N = 1;
end;

/// <summary>The runner's LineOf: 1-based line of the first line of an ORIGINAL fixture file that holds a needle; -1 when absent.</summary>
function LineOf(const pFile, pNeedle: string): Integer;
begin
  Result:= -1;
  var I: Integer:= 0;
  for var L: string in TFile.ReadAllLines(TDLPaths.Repo(FIX_REL + '\' + pFile)) do
  begin
    Inc(I);
    if L.Contains(pNeedle) then
      Exit(I);
  end;
end;

/// <summary>Findings of a rule whose message matches a regex.</summary>
function CountMsg(const pF: TArray<TFind>; const pRule, pRx: string): Integer;
begin
  Result:= 0;
  for var X: TFind in pF do
    if (X.Rule = pRule) and C4Rx(X.Msg, pRx) then
      Inc(Result);
end;

/// <summary>Findings of a file at a line (any rule).</summary>
function CountAt(const pF: TArray<TFind>; const pFile: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var X: TFind in pF do
    if (X.FileLeaf = pFile) and (X.Line = pLine) then
      Inc(Result);
end;

/// <summary>Part T1 / T2: constants and literals (rule 1).</summary>
procedure PartOne(pRec: TC4Rec; const pF: TArray<TFind>);
begin
  pRec.Add('T1a DIMABBR_MAXLEN 35 vs domain 10 fires', Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'MSCLIST_DIMABBR_MAXLEN = 35')), '');
  pRec.Add('T1b DIMNAME_MAXLEN 35 = 35 silent', not Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'MSCLIST_DIMNAME_MAXLEN = 35')), '');
  pRec.Add('T1c NOPE_MAXLEN silent', not Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'MSCLIST_NOPE_MAXLEN')), '');
  pRec.Add('T1d lower-case orders_note_maxlen fires', Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'orders_note_maxlen')), '');
  pRec.Add('T1e CFG_ITEM_CODE_MAXLEN -> CFG$ITEM fires', Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'CFG_ITEM_CODE_MAXLEN')), '');
  pRec.Add('T1f non-MAXLEN constant silent', not Has(pF, RULE_DRIFT, PAS_MAXLEN, LineOf(PAS_MAXLEN, 'CFG_ITEM_CODE_WIDTH')), '');
  pRec.Add('T2a 21-char literal into NOTE fires', Has(pF, RULE_DRIFT, PAS_BOUNDS, LineOf(PAS_BOUNDS, '''123456789012345678901''')), '');
  pRec.Add('T2b 20-char literal silent', not Has(pF, RULE_DRIFT, PAS_BOUNDS, LineOf(PAS_BOUNDS, '''12345678901234567890'';')), '');
end;

/// <summary>Part T3 / T7: rule 2 in code and DFM, binding not bare names.</summary>
procedure PartTwo(pRec: TC4Rec; const pF: TArray<TFind>);
begin
  pRec.Add('T3a Copy(.., DIMNAME_MAXLEN) into DIMABBR fires', Has(pF, RULE_BOUND, PAS_BOUNDS, LineOf(PAS_BOUNDS, 'pList.DIMABBR := Copy(pText, 1, MSCLIST_DIMNAME_MAXLEN)')), '');
  pRec.Add('T3b Copy(.., 10) into DIMABBR silent', not Has(pF, RULE_BOUND, PAS_BOUNDS, LineOf(PAS_BOUNDS, 'pList.DIMABBR := Copy(pText, 1, 10)')), '');
  pRec.Add('T3c Copy(.., 35) into DIMNAME silent', not Has(pF, RULE_BOUND, PAS_BOUNDS, LineOf(PAS_BOUNDS, 'pList.DIMNAME := Copy(pText, 1, MSCLIST_DIMNAME_MAXLEN)')), '');
  pRec.Add('T3d tDIMABBR local silent (FR-6)', CountAt(pF, PAS_BOUNDS, LineOf(PAS_BOUNDS, 'tDIMABBR := Copy')) = 0, '');
  pRec.Add('T3e FieldByName(NOTE).Size := 30 fires', Has(pF, RULE_BOUND, PAS_MAIN, LineOf(PAS_MAIN, '.Size := 30;')), '');
  pRec.Add('T3f FieldByName(NOTE).Size := 20 silent', not Has(pF, RULE_BOUND, PAS_MAIN, LineOf(PAS_MAIN, '.Size := 20;')), '');
  pRec.Add('T3g qryOrdersNOTE.AsString := Copy(.., 25) fires', Has(pF, RULE_BOUND, PAS_MAIN, LineOf(PAS_MAIN, 'qryOrdersNOTE.AsString')), '');
  pRec.Add('T3h qryFree (no table) silent', not Has(pF, RULE_BOUND, PAS_MAIN, LineOf(PAS_MAIN, 'qryFree.FieldByName')), '');
  pRec.Add('T3i DFM qryOrdersNOTE Size = 25 fires', Has(pF, RULE_BOUND, DFM_MAIN, LineOf(DFM_MAIN, 'Size = 25')), '');
  pRec.Add('T3j DFM qryListDIMNAME default 20 vs 35 fires', Has(pF, RULE_BOUND, DFM_MAIN, LineOf(DFM_MAIN, 'object qryListDIMNAME')), '');
  pRec.Add('T3k DFM tblOrdersNOTE default 20 silent', not Has(pF, RULE_BOUND, DFM_MAIN, LineOf(DFM_MAIN, 'object tblOrdersNOTE')), '');
  pRec.Add('T3l DFM qryFreeNOTE (no table) silent', not Has(pF, RULE_BOUND, DFM_MAIN, LineOf(DFM_MAIN, 'Size = 99')), '');
  pRec.Add('T3m exactly 10 schema findings', Length(pF) = TOTAL_SCHEMA_FINDINGS, 'count=' + IntToStr(Length(pF)));
  // T7 binding, not bare names (a default-on rule must not flood)
  pRec.Add('T7a local dataset of a known name silent', not Has(pF, RULE_BOUND, PAS_SHADOW, LineOf(PAS_SHADOW, '.Size := 77')), '');
  pRec.Add('T7b parameter named like a const silent', not Has(pF, RULE_BOUND, PAS_SHADOW, LineOf(PAS_SHADOW, 'Copy(pText, 1, NOTE_LIMIT)')), '');
  pRec.Add('T7c property with a setter silent', not Has(pF, RULE_DRIFT, PAS_SHADOW, LineOf(PAS_SHADOW, 'pOrder.NOTETRIM :=')), '');
  pRec.Add('T7d form dataset from another unit fires', Has(pF, RULE_BOUND, PAS_SHADOW, LineOf(PAS_SHADOW, '.Size := 88')), '');
end;

/// <summary>The notice-channel checks T10 (stdout and stderr apart).</summary>
procedure PartNotice(pRec: TC4Rec; pFx: TC4Fx; const pBase, pNone, pMiss: TScenario);
begin
  var Sm: TDLProcResult:= TT3.Go(pFx, ['lint', TPath.Combine(pMiss.Dir, PAS_BOUNDS), '--db', pMiss.Db, '--project', pMiss.Proj, '--json']);
  var Cnt: Integer:= CountMatching(LinesOf(Sm.StdErr), 'dlrepo');
  pRec.Add('T10a missing repository: exactly one stderr line', Cnt = 1, 'count=' + IntToStr(Cnt));
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Trim(Sm.StdOut));
  try
    pRec.Add('T10b missing repository: stdout has no notice and parses as JSON', not C4Rx(Sm.StdOut, 'dlrepo') and (Doc <> nil), 'out=' + Copy(Sm.StdOut, 1, PREVIEW_LEN));
  finally
    Doc.Free;
  end;
  var Sa: TDLProcResult:= TT3.Go(pFx, ['lint-all', '--db', pMiss.Db, '--project', pMiss.Proj, '--json']);
  pRec.Add('T10c lint-all missing repository: one stderr line, none on stdout', (CountMatching(LinesOf(Sa.StdErr), 'dlrepo') = 1) and not C4Rx(Sa.StdOut, 'dlrepo'), '');
  var Sn: TDLProcResult:= TT3.Go(pFx, ['lint', TPath.Combine(pNone.Dir, PAS_BOUNDS), '--db', pNone.Db, '--project', pNone.Proj, '--json']);
  pRec.Add('T10d no fieldRepository: no stderr notice at all (silent control)', not C4Rx(Sn.StdErr, 'dlrepo|schema facts|field repository'), 'err=' + Sn.StdErr);
  var Snp: TDLProcResult:= TT3.Go(pFx, ['lint', TPath.Combine(pBase.Dir, PAS_BOUNDS), '--db', pBase.Db, '--project', pBase.Proj, '--json']);
  pRec.Add('T10e positive control: present repository prints the banner on stderr only', C4Rx(Snp.StdErr, 'schema facts') and not C4Rx(Snp.StdOut, 'schema facts'), '');
end;

/// <summary>The T6 per-file lint: findings of `lint FILE` (merged lines, the runner's filter on drag-lint: / (loaded lines) and the banner count.</summary>
procedure PartPerFile(pRec: TC4Rec; pFx: TC4Fx; const pBase: TScenario);
begin
  var One: TArray<string>:= LinesOf(TT3.Go(pFx, ['lint', TPath.Combine(pBase.Dir, PAS_BOUNDS), '--db', pBase.Db, '--project', pBase.Proj, '--json']).Both);
  var Kept: string:= '';
  for var L: string in One do
    if not L.StartsWith('drag-lint:') and not L.StartsWith('(loaded') then
      Kept:= Kept + L + #10;
  var All: Integer;
  var Schema: Integer:= 0;
  for var F: TFind in ParseFinds(Kept, All) do
    if F.Rule.StartsWith('schema-') then
      Inc(Schema);
  pRec.Add('T6a lint uBounds.pas reports its 2 schema findings', Schema = PER_FILE_FINDINGS, 'count=' + IntToStr(Schema));
  pRec.Add('T6b lint <file> prints the banner once', CountMatching(One, 'schema facts') = 1, '');
end;

procedure TDLT3s8LintSchemaRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s8schema');
  try
    var RepoText: string:= TFile.ReadAllText(TDLPaths.Repo(FIX_REL + '\repo.txt'));
    var NoExc: string:= TRegEx.Replace(RepoText, '\[DL_EXCEPTIONS [^\r\n]*\r\nREASON=[^\r\n]*\r\n\r\n#end DL_EXCEPTIONS 1', '#end DL_EXCEPTIONS 0', [roSingleLine]);
    var NoFacts: string:= TRegEx.Replace(NoExc, '\[DL_META schema_database\].*?(\[DL_META schema_version\])', '$1', [roSingleLine]).Replace('#end DL_META 4', '#end DL_META 1');
    FRec.Add('K0 fixture variants differ from the backup', (NoExc <> RepoText) and (NoFacts <> NoExc) and NoFacts.Contains('#end DL_META 1'), '');

    var Base: TScenario:= NewScenario(Fx, 'facts', NoExc, False);
    FRec.Add('K1 repository restored', TFile.Exists(TPath.Combine(Base.Dir, 'schema.dlrepo')), '');
    var Links: string:= TT3.Go(Fx, ['sql', '--db', Base.Db, '--query', 'SELECT count(*) FROM orm_links WHERE link_kind = ''field_to_column''', '--json']).Both.Replace(#13, '').Replace(#10, '');
    FRec.Add('K2 link-orm linked the ORM fields', TRegEx.IsMatch(Links, '"rows"\s*:\s*\[\s*\[\s*' + IntToStr(MSCLIST_LINKS) + '\s*\]'), Links);

    var R: TSchemaRun:= SchemaFindings(Fx, Base);
    PartOne(FRec, R.Findings);
    PartTwo(FRec, R.Findings);
    // T4 banner
    var Banner: Integer:= CountMatching(R.Lines, BANNER_RX);
    FRec.Add('T4a banner printed exactly once', Banner = 1, 'count=' + IntToStr(Banner));

    var None: TScenario:= NewScenario(Fx, 'norepo', '', True);
    var Rn: TSchemaRun:= SchemaFindings(Fx, None);
    FRec.Add('T4b no fieldRepository -> 0 schema findings', Length(Rn.Findings) = 0, 'count=' + IntToStr(Length(Rn.Findings)));
    FRec.Add('T4c no fieldRepository -> no banner', CountMatching(Rn.Lines, 'schema facts') = 0, '');
    FRec.Add('T4d no fieldRepository -> lint-all still ran', Rn.All > 0, 'all=' + IntToStr(Rn.All));

    var Nf: TScenario:= NewScenario(Fx, 'nofacts', NoFacts, False);
    var Rf: TSchemaRun:= SchemaFindings(Fx, Nf);
    FRec.Add('T4e repository without schema facts -> 0 schema findings', Length(Rf.Findings) = 0, 'count=' + IntToStr(Length(Rf.Findings)));
    FRec.Add('T4f repository without schema facts -> no banner', CountMatching(Rf.Lines, 'schema facts') = 0, '');

    // T5 exceptions
    var Ex: TScenario:= NewScenario(Fx, 'except', RepoText, False);
    var Re: TSchemaRun:= SchemaFindings(Fx, Ex);
    var NoteBound: Integer:= CountMsg(Re.Findings, RULE_BOUND, 'ORDERS\.NOTE');
    FRec.Add('T5a exception removes the ORDERS.NOTE length-bound findings', NoteBound = 0, 'count=' + IntToStr(NoteBound));
    FRec.Add('T5b DIMABBR / DIMNAME length-bound findings stay', CountMsg(Re.Findings, RULE_BOUND, 'MSCLIST\.') = EXC_ORDERS_BOUND_LEFT, '');
    FRec.Add('T5c NOTE maxlen-drift findings stay (other rule)', CountMsg(Re.Findings, RULE_DRIFT, 'ORDERS\.NOTE') = EXC_NOTE_DRIFT_LEFT, '');

    // T8 a configured repository that is missing is SAID once, never silent; T9 stale positions
    var Miss: TScenario:= NewScenario(Fx, 'missing', NoExc, False);
    TFile.Delete(TPath.Combine(Miss.Dir, 'schema.dlrepo'));
    var Rm: TSchemaRun:= SchemaFindings(Fx, Miss);
    FRec.Add('T8 configured but missing repository is named once', (Length(Rm.Findings) = 0) and (CountMatching(Rm.Lines, 'schema\.dlrepo not found') = 1), '');
    var Stale: TScenario:= NewScenario(Fx, 'stale', NoExc, False);
    var Sf: string:= TPath.Combine(Stale.Dir, PAS_BOUNDS);
    TFile.WriteAllText(Sf, TFile.ReadAllText(Sf).Replace('pOrder.NOTE := ''123456789012345678901''', 'pOrder.FREE := ''123456789012345678901'''), TEncoding.ASCII);
    var Rs: TSchemaRun:= SchemaFindings(Fx, Stale);
    FRec.Add('T9 a line edited since the index is not judged by its old position', (CountMsg(Rs.Findings, RULE_DRIFT, '21-character literal') + CountMsg(Rs.Findings, RULE_BOUND, '21-character literal') = 0) and (Length(Rs.Findings) > 0), 'count=' + IntToStr(Length(Rs.Findings)));

    // T6 lint <file>
    PartPerFile(FRec, Fx, Base);
    PartNotice(FRec, Fx, Base, None, Miss);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s8LintSchemaRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8LintSchemaRulesTest.T1LintSchemaRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: schema-length-bound
// positive-control: schema-maxlen-drift

initialization
  TC4Registry.Add('T1LintSchemaRulesCheck', [
    'K0 fixture variants differ from the backup', 'K1 repository restored', 'K2 link-orm linked the ORM fields',
    'T1a DIMABBR_MAXLEN 35 vs domain 10 fires', 'T1b DIMNAME_MAXLEN 35 = 35 silent', 'T1c NOPE_MAXLEN silent', 'T1d lower-case orders_note_maxlen fires',
    'T1e CFG_ITEM_CODE_MAXLEN -> CFG$ITEM fires', 'T1f non-MAXLEN constant silent', 'T2a 21-char literal into NOTE fires', 'T2b 20-char literal silent',
    'T3a Copy(.., DIMNAME_MAXLEN) into DIMABBR fires', 'T3b Copy(.., 10) into DIMABBR silent', 'T3c Copy(.., 35) into DIMNAME silent', 'T3d tDIMABBR local silent (FR-6)',
    'T3e FieldByName(NOTE).Size := 30 fires', 'T3f FieldByName(NOTE).Size := 20 silent', 'T3g qryOrdersNOTE.AsString := Copy(.., 25) fires', 'T3h qryFree (no table) silent',
    'T3i DFM qryOrdersNOTE Size = 25 fires', 'T3j DFM qryListDIMNAME default 20 vs 35 fires', 'T3k DFM tblOrdersNOTE default 20 silent', 'T3l DFM qryFreeNOTE (no table) silent',
    'T3m exactly 10 schema findings', 'T7a local dataset of a known name silent', 'T7b parameter named like a const silent', 'T7c property with a setter silent',
    'T7d form dataset from another unit fires', 'T4a banner printed exactly once', 'T4b no fieldRepository -> 0 schema findings', 'T4c no fieldRepository -> no banner',
    'T4d no fieldRepository -> lint-all still ran', 'T4e repository without schema facts -> 0 schema findings', 'T4f repository without schema facts -> no banner',
    'T5a exception removes the ORDERS.NOTE length-bound findings', 'T5b DIMABBR / DIMNAME length-bound findings stay', 'T5c NOTE maxlen-drift findings stay (other rule)',
    'T8 configured but missing repository is named once', 'T9 a line edited since the index is not judged by its old position',
    'T6a lint uBounds.pas reports its 2 schema findings', 'T6b lint <file> prints the banner once', 'T10a missing repository: exactly one stderr line',
    'T10b missing repository: stdout has no notice and parses as JSON', 'T10c lint-all missing repository: one stderr line, none on stdout',
    'T10d no fieldRepository: no stderr notice at all (silent control)', 'T10e positive control: present repository prints the banner on stderr only']);
  TDUnitX.RegisterTestFixture(TDLT3s8LintSchemaRulesTest);

end.
