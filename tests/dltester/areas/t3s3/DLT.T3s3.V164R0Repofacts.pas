unit DLT.T3s3.V164R0Repofacts;

/// <summary>Twin of run_v164_R0_repofacts.ps1. 1.64 lane R0 REPO-FACTS: the read-only field repository reader of the field-repo lint rules (DRagLint.V164.RepoFacts) on tests\fixtures\repo-lint\form1, driven through the helper exe tests\V164RepoFactsTests.exe: F facts (F1-F16), K keys (K0-K15 on a real index of the fixture with the project config), P controls (P1 without the DFM table, P2 without the project config).</summary>
/// <remarks>Same 34 checks as the runner, one test per check (id = the runner's check name). The helper exe is built with the build bat through the dcc gate when it is missing or stale; a missing exe or engine fails the whole fixture (the runner exits 2). Like the runner, a failed index does not stop the later checks. The helper loads sqlite3.dll from the engine folder, so the engine folder is put on PATH for the run and restored after it. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_R0_repofacts.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3V164R0RepofactsTest = class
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
    procedure T1V164R0Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.T4e2.Common;

const
  FIXTURE = 'tests\fixtures\repo-lint\form1';
  READER_BAT = 'build\_build_v164_repofacts_tests_local.bat';
  READER_EXE = 'tests\V164RepoFactsTests.exe';
  BUILD_ERR_RX = '\[dcc\w*\] Error|Error: E\d+';
  REPO_CFG = '{ "fieldRepository": "repo.dlrepo" }';
  BAD_DS = '  object qryBad: TFDQuery'#13#10;
  BAD_TABLE = '    UpdateOptions.UpdateTableName = ''CUSTOMER'''#13#10;

type
  /// <summary>The reader exe, the scratch folder and the checks of one run.</summary>
  TR0 = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FReader: string;
  public
    constructor Create(pRec: TC4Rec; pFx: TC4Fx; const pReader: string);
    /// <summary>Runs the helper exe with merged output and splits it into lines.</summary>
    function Ask(const pArgs: array of string): TArray<string>;
    /// <summary>True when a line equals the wanted line (case-sensitive, as -ceq).</summary>
    function Has(const pLines: TArray<string>; const pWant: string): Boolean;
    /// <summary>Joins parts with a tab.</summary>
    function Line(const pParts: array of string): string;
    /// <summary>Records a check: the wanted line is among the lines.</summary>
    procedure CheckLine(const pName: string; const pLines: TArray<string>; const pParts: array of string);
    /// <summary>build-repo of a spec; the repository path.</summary>
    function NewRepo(const pName, pSpec: string): string;
    /// <summary>The runner's IndexWithRepo: copy the fixture, edit, index, optionally the project config + repo.</summary>
    function IndexWithRepo(const pName: string; pCutBadTable, pWithConfig: Boolean; out pDb, pDir: string; out pRc: Integer; out pSummary: string): Boolean;
    /// <summary>The runner's Keys: the helper's lint verb on the index.</summary>
    function Keys(const pDb, pDir: string): TArray<string>;
    procedure Facts;
    procedure KeysAndControls;
  end;

constructor TR0.Create(pRec: TC4Rec; pFx: TC4Fx; const pReader: string);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
  FReader:= pReader;
end;

function TR0.Ask(const pArgs: array of string): TArray<string>;
begin
  Result:= TT4e2.Lines(TT4e2.RunExe(FReader, pArgs, FFx.Work).StdOut);
end;

function TR0.Has(const pLines: TArray<string>; const pWant: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L = pWant then
      Exit(True);
end;

function TR0.Line(const pParts: array of string): string;
begin
  Result:= '';
  for var N: Integer:= 0 to High(pParts) do
    Result:= Result + (if N = 0 then '' else #9) + pParts[N];
end;

procedure TR0.CheckLine(const pName: string; const pLines: TArray<string>; const pParts: array of string);
begin
  var Want: string:= Line(pParts);
  var Head: string:= Line([pParts[0], pParts[1]]);
  var Got: string:= '';
  for var L: string in pLines do
    if L.StartsWith(Head + #9) or (L = Head) then
      Got:= Got + (if Got = '' then '' else ' || ') + L.Replace(#9, ' | ');
  FRec.Add(pName, Has(pLines, Want), 'want [' + Want.Replace(#9, ' | ') + '] got [' + Got + ']');
end;

function TR0.NewRepo(const pName, pSpec: string): string;
begin
  Result:= FFx.P(pName);
  Ask(['build-repo', Result, pSpec]);
end;

function TR0.IndexWithRepo(const pName: string; pCutBadTable, pWithConfig: Boolean; out pDb, pDir: string; out pRc: Integer; out pSummary: string): Boolean;
begin
  FFx.CopyFixture(FIXTURE, pName);
  pDir:= FFx.P(pName);
  if pCutBadTable then
  begin
    var Dfm: string:= TPath.Combine(pDir, 'uCust.dfm');
    TFile.WriteAllText(Dfm, TFile.ReadAllText(Dfm, TEncoding.ANSI).Replace(BAD_DS + BAD_TABLE, BAD_DS), TEncoding.ANSI);
  end;
  pDb:= FFx.P(pName + '.sqlite');
  var R: TDLProcResult:= TT3.Go(FFx, ['index', pDir, '--db', pDb]);
  pRc:= R.ExitCode;
  pSummary:= '';
  for var L: string in TT4e2.Lines(R.Both) do
    if L.StartsWith('Done. Files:') then
      pSummary:= L;
  if pWithConfig then
  begin
    TDirectory.CreateDirectory(TPath.Combine(pDir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(pDir, '_D-RAG\drag-lint-project.json'), REPO_CFG, TEncoding.ASCII);
    var Tmp: string:= NewRepo(pName + '-src-repo.dlrepo', TPath.Combine(pDir, 'repo.spec'));
    var Dest: string:= TPath.Combine(pDir, 'repo.dlrepo');
    if TFile.Exists(Tmp) then
      TFile.Move(Tmp, Dest)
    else if TDirectory.Exists(Tmp) then
      TDirectory.Move(Tmp, Dest);
  end;
  Result:= pRc = 0;
end;

function TR0.Keys(const pDb, pDir: string): TArray<string>;
begin
  Result:= Ask(['lint', pDb, '--project', TPath.Combine(pDir, 'RepoLint.dproj')]);
end;

function CountStarting(const pLines: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if StartsText(pPrefix, L) then
      Inc(Result);
end;

procedure TR0.Facts;
begin
  var R1: string:= NewRepo('f.dlrepo', TPath.Combine(TDLPaths.Repo(FIXTURE), 'repo.spec'));
  var F: TArray<string>:= Ask(['facts', R1]);
  CheckLine('F1 facts read', F, ['facts', 'ok', 'f.dlrepo']);
  CheckLine('F2 field row with label, NOT NULL, char length, kind', F, ['field', 'CUSTOMER', 'NAME', 'Customer', '1', '40', '1', '', 'True', '']);
  CheckLine('F3 VISIBLE=0 and ENUMTYPE', F, ['field', 'CUSTOMER', 'STATUS', '', '0', '0', '1', '', 'False', 'TStatus']);
  CheckLine('F4 lookup row keeps LOOKUP_DATASET', F, ['field', 'INVOICE', 'CUSTNAME', '', '0', '0', '3', 'qryCust', 'True', '']);
  CheckLine('F5 FieldsOf is case-insensitive', F, ['table', 'CUSTOMER', '4']);
  CheckLine('F6 DL_DATASETS_INFO by UPDATE_TABLE_NAME', F, ['dsinfo', 'CUSTOMER', 'ID', 'GEN_CUSTOMER_ID']);
  CheckLine('F7 DL_ENUMVALUES of the type', F, ['enum', 'TStatus', '2']);
  CheckLine('F8 LookupFieldsOf (lower-case ask)', F, ['lookupof', 'qryCity', '1']);
  FRec.Add('F9 GridColumnsOf the form: 3 rows, each found again by FindGridColumn',
    (CountStarting(F, 'column' + #9) = 3) and (CountStarting(F, 'findcolumn' + #9) = 3), IntToStr(CountStarting(F, 'column') + CountStarting(F, 'findcolumn')) + ' lines');
  CheckLine('F10 recorded caption and width', F, ['column', 'frmCust', 'cxGrid1DBTableView1', 'cxGrid1DBTableView1ORDER_NO', 'ORDERS', 'ORDER_NO', 'Order no', '64']);
  CheckLine('F11 KnowsTable case-insensitive', F, ['knows', 'customer', 'True']);
  CheckLine('F12 KnowsTable of an unknown table', F, ['knows', 'NOSUCH', 'False']);
  var E1: TArray<string>:= Ask(['excepted', R1, 'repo-caption-drift', 'uCust.qryCust', 'CUSTOMER', 'NAME']);
  CheckLine('F13 DL_EXCEPTIONS silences its finding', E1, ['excepted', 'excepted']);
  var E2: TArray<string>:= Ask(['excepted', R1, 'repo-size-drift', 'uCust.qryCust', 'CUSTOMER', 'NAME']);
  CheckLine('F14 control: another rule is kept', E2, ['excepted', 'kept']);
  var M: TArray<string>:= Ask(['facts', FFx.P('missing.dlrepo')]);
  FRec.Add('F15 a missing repository gives nil', CountStarting(M, 'facts' + #9 + 'nil' + #9) > 0, string.Join(' / ', M));
  var EmptySpec: string:= FFx.P('empty.spec');
  TFile.WriteAllText(EmptySpec, '# no rows'#13#10, TEncoding.ASCII);
  var R2: string:= NewRepo('empty.dlrepo', EmptySpec);
  var M2: TArray<string>:= Ask(['facts', R2]);
  var Nil2: Boolean:= False;
  for var L: string in M2 do
    if StartsText('facts' + #9 + 'nil' + #9, L) and ContainsText(L, 'DL_FIELDS_INFO') then
      Nil2:= True;
  FRec.Add('F16 a repository without DL_FIELDS_INFO rows gives nil', Nil2, string.Join(' / ', M2));
end;

procedure TR0.KeysAndControls;
begin
  var Db, Dir, Sum: string;
  var Rc: Integer;
  IndexWithRepo('k', False, True, Db, Dir, Rc, Sum);
  FRec.Add('K0 fixture indexed', Rc = 0, Sum);
  var K: TArray<string>:= Keys(Db, Dir);
  CheckLine('K1 located through the project config', K, ['facts', 'ok', 'repo.dlrepo']);
  CheckLine('K2 cached: the same instance on the next call', K, ['cached', 'True']);
  CheckLine('K3 the form: root object name, unit, RepoFormOf = the cached form', K, ['form', 'uCust.dfm', 'frmCust', 'uCust', 'True']);
  CheckLine('K4 field of a dataset whose lookup field matches a lookup row (and the DFM table agrees)', K, ['key', 'qryCustID', 'field', 'True', 'CUSTOMER', 'ID', '', 'False', 'qryCust', 'lookup-rows']);
  CheckLine('K5 field of a SQL-only dataset keyed by the grid rows of its view', K, ['key', 'qryOrdersORDER_NO', 'field', 'True', 'ORDERS', 'ORDER_NO', '', 'False', 'qryOrders', 'grid-rows']);
  CheckLine('K6 field of a SQL-only dataset keyed by its lookup rows', K, ['key', 'qryInvAMOUNT', 'field', 'True', 'INVOICE', 'AMOUNT', '', 'False', 'qryInv', 'lookup-rows']);
  CheckLine('K7 field of a dataset nothing names: unresolved', K, ['key', 'qryFreeX', 'field', 'False', '', 'X', '', 'False', 'qryFree', 'none']);
  CheckLine('K8 recorded column: its row table and recorded field', K, ['key', 'cxGrid1DBTableView1ORDER_NO', 'column', 'True', 'ORDERS', 'ORDER_NO', 'ORDER_NO', 'True', 'qryOrders', 'grid-rows']);
  CheckLine('K9 column the repository never read: the table of its view dataset', K, ['key', 'cxGrid1DBTableView1NEWCOL', 'column', 'True', 'ORDERS', 'NEWCOL', '', 'False', 'qryOrders', 'grid-rows']);
  CheckLine('K10 recorded column without TABLE_NAME: the table of its view dataset', K, ['key', 'cxGrid1DBTableView1NOTAB', 'column', 'True', 'ORDERS', 'NOTAB', 'NOTAB', 'True', 'qryOrders', 'grid-rows']);
  CheckLine('K11 recorded column on a conflicting dataset keeps its row table', K, ['key', 'cxGrid1DBTableView2BADCOL', 'column', 'True', 'ORDERS', 'BADCOL', 'BADCOL', 'True', 'qryBad', 'grid-rows']);
  CheckLine('K12 column bound to another module: unresolved', K, ['key', 'cxGrid1DBTableView3EXTCOL', 'column', 'False', '', 'EXTCOL', '', 'False', '', 'none']);
  CheckLine('K13 DFM table and grid rows disagree: conflict, silent', K, ['dstable', 'qryBad', 'conflict', '', 'uCust.qryBad']);
  CheckLine('K14 lookup dataset with no own facts: none', K, ['dstable', 'qryCity', 'none', '', 'uCust.qryCity']);
  CheckLine('K15 dataset key for DL_EXCEPTIONS', K, ['dstable', 'qryCust', 'lookup-rows', 'CUSTOMER', 'uCust.qryCust']);

  IndexWithRepo('p', True, True, Db, Dir, Rc, Sum);
  var KP: TArray<string>:= Keys(Db, Dir);
  CheckLine('P1 without the DFM table the conflict resolves to the grid rows', KP, ['dstable', 'qryBad', 'grid-rows', 'ORDERS', 'uCust.qryBad']);
  IndexWithRepo('n', False, False, Db, Dir, Rc, Sum);
  var KN: TArray<string>:= Keys(Db, Dir);
  CheckLine('P2 no repository configured: silent (nil)', KN, ['facts', 'nil']);
end;

procedure TDLT3s3V164R0RepofactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Reader: string:= TDLPaths.Repo(READER_EXE);
  var Bat: string:= TDLPaths.Repo(READER_BAT);
  if not TFile.Exists(Reader) or not TT4eDcc.Fresh(Reader, Bat, [TDLPaths.Repo('src')]) then
  begin
    if not TFile.Exists(Bat) then
      raise EFileNotFoundException.Create('build script missing: ' + Bat);
    var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, []);
    if not TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], BUILD_ERR_RX) then
      raise EFileNotFoundException.Create('the reader exe did not build: ' + Copy(B.Both, Length(B.Both) - 2000, 2000));
  end;
  if not TFile.Exists(Reader) then
    raise EFileNotFoundException.Create('no reader exe at ' + Reader);
  var Fx: TC4Fx:= TC4Fx.Create('t3s3v164r0');
  var OldPath: string:= GetEnvironmentVariable('PATH');
  try
    TT4e2.Env('PATH', TPath.GetDirectoryName(TT3.Exe) + ';' + OldPath);
    var R0: TR0:= TR0.Create(FRec, Fx, Reader);
    try
      R0.Facts;
      R0.KeysAndControls;
    finally
      R0.Free;
    end;
  finally
    TT4e2.Env('PATH', OldPath);
    Fx.Free;
  end;
end;

procedure TDLT3s3V164R0RepofactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3V164R0RepofactsTest.T1V164R0Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V164R0Check', ['F1 facts read', 'F2 field row with label, NOT NULL, char length, kind', 'F3 VISIBLE=0 and ENUMTYPE',
    'F4 lookup row keeps LOOKUP_DATASET', 'F5 FieldsOf is case-insensitive', 'F6 DL_DATASETS_INFO by UPDATE_TABLE_NAME', 'F7 DL_ENUMVALUES of the type',
    'F8 LookupFieldsOf (lower-case ask)', 'F9 GridColumnsOf the form: 3 rows, each found again by FindGridColumn', 'F10 recorded caption and width',
    'F11 KnowsTable case-insensitive', 'F12 KnowsTable of an unknown table', 'F13 DL_EXCEPTIONS silences its finding', 'F14 control: another rule is kept',
    'F15 a missing repository gives nil', 'F16 a repository without DL_FIELDS_INFO rows gives nil', 'K0 fixture indexed', 'K1 located through the project config',
    'K2 cached: the same instance on the next call', 'K3 the form: root object name, unit, RepoFormOf = the cached form',
    'K4 field of a dataset whose lookup field matches a lookup row (and the DFM table agrees)', 'K5 field of a SQL-only dataset keyed by the grid rows of its view',
    'K6 field of a SQL-only dataset keyed by its lookup rows', 'K7 field of a dataset nothing names: unresolved', 'K8 recorded column: its row table and recorded field',
    'K9 column the repository never read: the table of its view dataset', 'K10 recorded column without TABLE_NAME: the table of its view dataset',
    'K11 recorded column on a conflicting dataset keeps its row table', 'K12 column bound to another module: unresolved',
    'K13 DFM table and grid rows disagree: conflict, silent', 'K14 lookup dataset with no own facts: none', 'K15 dataset key for DL_EXCEPTIONS',
    'P1 without the DFM table the conflict resolves to the grid rows', 'P2 no repository configured: silent (nil)']);
  TDUnitX.RegisterTestFixture(TDLT3s3V164R0RepofactsTest);

end.
