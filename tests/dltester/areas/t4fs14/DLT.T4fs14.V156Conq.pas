unit DLT.T4fs14.V156Conq;

/// <summary>`query --concept` over three places (repository, project, library) on the CON-Q fixture: caption words rank a repository field first (place, tier 2, matched), a project display label finds the repository field, grid caption and prose tiers, tier order exact identifier / caption words / all words elsewhere, whole-query FIELD_NAME / TABLE_NAME = tier 1, field links, by-name-only code, by-name row cap and --links, stale / fresh / missing repository copy notes and places[].stale, no repository, the 1.55 keys and text line, --place usage error and narrowing, the library place, --kind, text detail lines, unresolved table = ?.FIELD.</summary>
/// <remarks>Twin of run_v156_CONQ.ps1: every Check of the runner has one test case with the same condition, same databases (app / norepo / manyid / missing variants hand-filled, a library copy) and same order (the stale-copy checks last: they change the stand-in repository file). fill_concept.ps1 wrote the concept_* tables through the engine's sqlite3.dll; the twin ports it to FireDAC SQLite (DLT.T4fs14.Common TT14Db, in one transaction on a scratch copy of the indexed fixture; the FTS5 index is rebuilt as the script did). `query --concept` is run through the DLT engine seam with stdout and stderr kept apart, as the runner did. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CONQ.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14V156ConqTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConqCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Classes,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

type
  /// <summary>Raised by the fill_concept port when a fixture row or marker is missing.</summary>
  EConqFill = class(Exception);

  /// <summary>One `query --concept` run: exit code, stdout lines, stderr text, parsed JSON (nil in text mode or when it did not parse).</summary>
  TConqRun = record
    Rc: Integer;
    Lines: TArray<string>;
    Err: string;
    Json: TJSONValue;
    Hits: TArray<TJSONObject>;
  end;

const
  RepoStamp = 1795000000;  // dl:ok unreadable-literal@414c -- REVIEWED 2026-12-09 DTEST4F: unix timestamp copied from fill_concept.ps1
  NoNum = -MaxInt;
  C01 = 'setup: the fixture indexes';
  C02app = 'setup: variant app filled';
  C02norepo = 'setup: variant norepo filled';
  C02manyid = 'setup: variant manyid filled';
  C02missing = 'setup: variant missing filled';
  C03 = 'Q1 "customer name": rank 1 is the repository field CUSTOMERS.NAME';
  C04 = 'Q1 it carries place = repository, tier = 2, matched has caption';
  C05 = 'Q1 the symbol hit CustomerNameChanged follows with place = project, tier 3';
  C06 = 'Q1 control: --place project,library has no repo-field hit and still has CustomerNameChanged';
  C07 = 'Q2 "client name" finds CUSTOMERS.NAME through display-label; field.caption is the repository caption';
  C08 = 'Q2 control: "supplier name" ranks SUPPLIERS.NAME first; CUSTOMERS.NAME is not a caption-tier hit';
  C09 = 'Q3 "cust name" finds CUSTOMERS.NAME in tier 2 through grid-caption';
  C10 = 'Q4 "legal name buyer" finds CUSTOMERS.NAME in tier 3 through description; allTerms true';
  C11 = 'Q5 "limit": the symbol named Limit is tier 1, the caption hit tier 2, CreditLimitChanged tier 3';
  C12 = 'Q5 tiers never go down; exact identifier < caption hit < fuzzy identifier';
  C13 = 'Q5 control: the same check with the expected order inverted is RED';
  C14 = 'Q5 a hit appears once (the tier-1 symbol is not repeated in tier 3)';
  C15 = 'Q5 count / allTermsCount agree with the hits; tier 1 and 2 have score 0';
  C16 = 'Q5 "name": tier 1 = the symbol Name (project), then the fields NAMED name (repository), by qname';
  C17 = 'Q5 tier-2 sub-order: the caption that IS the query stands before one holding the words in any order';
  C18 = 'Q5 words spread over prose only: "legal name" is tier 3 (description + hint hold both words), never tier 2';
  C19 = 'Q6 "credit_limit" (a FIELD_NAME): tier 1 repo-field, matched has name';
  C20 = 'Q6 "customers" (a TABLE_NAME): tier 1 repo-table, no links key';
  C21 = 'Q7 links of CUSTOMERS.NAME: 1 persistent field, 1 grid column, 1 edit control, 1 form';
  C22 = 'Q7 code holds the FieldByName row and the persistent-field row, both in TfrmMain.Save';
  C23 = 'Q7 the persistent-field row names form, component, dataset, caption, via';
  C24 = 'Q7 control: SUPPLIERS.NAME has code.count 0 and 1 persistent field via origin';
  C25 = 'Q8 pDs.FieldByName(NAME) is by name only under BOTH NAME fields, candidateTables 2';
  C26 = 'Q8 and it is in neither code list';
  C27 = 'Q8 texts[] lists the repository caption first, then the project texts with uses';
  C28 = 'Q9 ID is in 8 tables: by name only shows the count 4 and rows []';
  C29 = 'Q9 control: --links 3 prints 3 of the 4 rows';
  C30 = 'Q9 --links 0 = counts only';
  C31 = 'Q9 --links x is a usage error (exit 2)';
  C32 = 'Q10 control: fresh copy -- note "repository: copy from <when> of <path>", stale false, no "is stale"';
  C33 = 'Q10 the JSON on stdout carries no note line';
  C34 = 'Q10 a place narrowed out prints no note and reads state skipped';
  C35 = 'Q12 every 1.55 key of a hit is present with its type';
  C36 = 'Q12 the text line of a symbol hit ends with " place=project"';
  C37 = 'Q12 and matches the 1.55 line once that token is removed';
  C38 = 'Q12 the header line is the 1.55 one';
  C39 = 'Q16 text: the repo-field line and its caption line';
  C40 = 'Q16 text: the counts line';
  C41 = 'Q16 text: link rows (persistent-field, grid-column, code, by name only)';
  C42 = 'Q13 --place bogus: exit 2 and the usage error';
  C43 = 'Q13 control: --place repository exits 0 with only place = repository hits';
  C44 = 'Q14 with a library DB a symbol hit from it has place = library; places[] reads ok';
  C45 = 'Q14 tie-break: the project hit stands before the library hit of the same name';
  C46 = 'Q14 with none: stderr "library: not configured", state not-configured, no library hit';
  C47 = 'Q15 --kind repo-field: only repo-field hits';
  C48 = 'Q15 control: --kind method has CustomerNameChanged and no repository hit';
  C49 = 'Q11 no repository: stderr "repository: not configured", exit 0';
  C50 = 'Q11 the caption is a dfm-caption hit with place = project, tier 2, and its DFM file';
  C51 = 'Q11 control: the same query on app has no "not configured" repository line';
  C52 = 'Q18 a caption whose table is not resolved is ?.PHONE, dfm-caption, place project, with its by-name link';
  C53 = 'Q18 words no text holds give no repository hit';
  C54 = 'Q17 no repo_copy row in a directory-scan index: "repository: not copied (this index was made by a directory scan ...", state not-copied-yet, symbol hits still answer';
  C55 = 'Q17 state missing: "repository: not found at index time: <path>"';
  C56 = 'Q17 no hit anywhere: exit 1, count 0';
  C57 = 'Q10 changed file: stderr "repository: copy from ... is stale ...; refresh: drag-lint index --project C:\P\App.dproj --db <db>"';
  C58 = 'Q10 the stale copy still answers';
  C59 = 'Q10 exactly one repository note line';
  C60 = 'Q10 file gone: "repository: copy from <when>; <path> no longer exists"';

// ---- nil-safe JSON access with the PowerShell property semantics of the runner (a missing property is $null) ----

function Jv(pV: TJSONValue; const pKey: string): TJSONValue;
begin
  Result:= nil;
  if pV is TJSONObject then
  begin
    Result:= TJSONObject(pV).GetValue(pKey);
    if Result is TJSONNull then Result:= nil;
  end;
end;

function Jo(pV: TJSONValue; const pKey: string): TJSONObject;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  if V is TJSONObject then Result:= TJSONObject(V) else Result:= nil;  // dl:ok ifthen-to-if-expression@dc48 -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

function Ja(pV: TJSONValue; const pKey: string): TJSONArray;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  if V is TJSONArray then Result:= TJSONArray(V) else Result:= nil;  // dl:ok ifthen-to-if-expression@7bae -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

function Js(pV: TJSONValue; const pKey: string): string;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  if V is TJSONString then Result:= V.Value else Result:= '';  // dl:ok ifthen-to-if-expression@9b9a -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

/// <summary>An integer property; NoNum when absent or not a number (no expected value equals it, as $null -eq 2).</summary>
function Ji(pV: TJSONValue; const pKey: string): Integer;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  if V is TJSONNumber then Result:= TJSONNumber(V).AsInt else Result:= NoNum;  // dl:ok ifthen-to-if-expression@32d7 -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

/// <summary>A fractional number property (score); NaN when absent (every comparison with NaN is false).</summary>
function Jn(pV: TJSONValue; const pKey: string): Double;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  if V is TJSONNumber then Result:= TJSONNumber(V).AsDouble else Result:= NaN;  // dl:ok ifthen-to-if-expression@5990 -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

/// <summary>True when the value is 0 (NaN is not).</summary>
function IsZero(pX: Double): Boolean;
begin
  Result:= SameValue(pX, 0);
end;

function IsTrue(pV: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  Result:= (V is TJSONBool) and TJSONBool(V).AsBoolean;
end;

function IsFalse(pV: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= Jv(pV, pKey);
  Result:= (V is TJSONBool) and not TJSONBool(V).AsBoolean;
end;

function HasKey(pV: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pV is TJSONObject) and (TJSONObject(pV).GetValue(pKey) <> nil);
end;

/// <summary>PowerShell @(x).Count: a missing array is @($null) with one element.</summary>
function PsCount(pA: TJSONArray): Integer;
begin
  if pA = nil then Result:= 1 else Result:= pA.Count;  // dl:ok ifthen-to-if-expression@21ec -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

function Item(pA: TJSONArray; pIdx: Integer): TJSONValue;
begin
  if (pA <> nil) and (pIdx < pA.Count) then Result:= pA.Items[pIdx] else Result:= nil;  // dl:ok ifthen-to-if-expression@ef6b -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

function Eq(const pA, pB: string): Boolean;
begin
  Result:= SameText(pA, pB);
end;

/// <summary>PowerShell -like '*tail'.</summary>
function EndsLike(const pText, pTail: string): Boolean;
begin
  Result:= pText.EndsWith(pTail, True);
end;

function ArrHas(pA: TJSONArray; const pText: string): Boolean;
begin
  Result:= False;
  if pA <> nil then
    for var E: TJSONValue in pA do
      if (E is TJSONString) and Eq(E.Value, pText) then Exit(True);
end;

function ArrJoin(pA: TJSONArray): string;
begin
  Result:= '';
  if pA <> nil then
    for var E: TJSONValue in pA do Result:= Result + E.Value + ',';
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern, [roIgnoreCase]).Count;
end;

function LinesJoin(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

function HitOf(const pRun: TConqRun; const pQName: string): TJSONObject;
begin
  for var H: TJSONObject in pRun.Hits do
    if Eq(Js(H, 'qname'), pQName) then Exit(H);
  Result:= nil;
end;

function FirstHit(const pRun: TConqRun): TJSONObject;
begin
  if Length(pRun.Hits) > 0 then Result:= pRun.Hits[0] else Result:= nil;  // dl:ok ifthen-to-if-expression@426c -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

function FirstEndsLike(const pRun: TConqRun; const pTail: string): TJSONObject;
begin
  for var H: TJSONObject in pRun.Hits do
    if EndsLike(Js(H, 'qname'), pTail) then Exit(H);
  Result:= nil;
end;

function CountHits(const pRun: TConqRun; pPred: TFunc<TJSONObject, Boolean>): Integer;
begin
  Result:= 0;
  for var H: TJSONObject in pRun.Hits do
    if pPred(H) then Inc(Result);
end;

function QNames(const pRun: TConqRun; pPred: TFunc<TJSONObject, Boolean>): TArray<string>;
begin
  Result:= nil;
  for var H: TJSONObject in pRun.Hits do
    if pPred(H) then Result:= Result + [Js(H, 'qname')];
end;

function IndexOfOrd(const pNames: TArray<string>; const pName: string): Integer;
begin
  for var I: Integer:= 0 to High(pNames) do
    if pNames[I] = pName then Exit(I);
  Result:= -1;
end;

function InOrder(const pRun: TConqRun; const pFirst, pSecond, pThird: string): Boolean;
begin
  var Names: TArray<string>:= QNames(pRun, function(pH: TJSONObject): Boolean begin Result:= True; end);
  var A: Integer:= IndexOfOrd(Names, pFirst);
  var B: Integer:= IndexOfOrd(Names, pSecond);
  var C: Integer:= IndexOfOrd(Names, pThird);
  Result:= (A >= 0) and (B > A) and (C > B);
end;

function PlaceEntry(const pRun: TConqRun; const pPlace: string): TJSONObject;
begin
  Result:= nil;
  var Places: TJSONArray:= Ja(pRun.Json, 'places');
  if Places <> nil then
    for var E: TJSONValue in Places do
      if (E is TJSONObject) and Eq(Js(E, 'place'), pPlace) then Exit(TJSONObject(E));
end;

// ---- the twin of fill_concept.ps1 ----

function FileRow(const pDb, pName: string; out pPath: string): Integer;
begin
  var R: TArray<TArray<string>>:= TT14Db.Rows(pDb, 'SELECT id, path FROM files WHERE lower(path) LIKE ' + TT14Db.Q('%' + pName.ToLowerInvariant));
  if Length(R) = 0 then raise EConqFill.Create('no files row: ' + pName);
  pPath:= R[0][1];
  Result:= StrToInt(R[0][0]);
end;

function LineOfMarker(const pPath, pMarker: string; pNth: Integer = 1): Integer;
begin
  var Seen: Integer:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pMarker) then
    begin
      Inc(Seen);
      if Seen = pNth then Exit(I + 1);
    end;
  raise EConqFill.Create('marker not found: ' + pMarker);
end;

function SymbolId(const pDb, pQnameTail: string): string;
begin
  var R: TArray<TArray<string>>:= TT14Db.Rows(pDb, 'SELECT id FROM symbols WHERE qualified_name LIKE ' + TT14Db.Q('%' + pQnameTail) + ' ORDER BY id LIMIT 1');
  if Length(R) = 0 then raise EConqFill.Create('no symbol: ' + pQnameTail);
  Result:= R[0][0];
end;

/// <summary>Adds one concept_links INSERT (empty symbol / enclosing ids become NULL).</summary>
procedure AddLink(pSql: TList<string>; const pKind, pConf, pTable, pField: string; pFileId, pLine: Integer; const pForm, pClass, pComp, pDataset, pSymId, pEncId, pVia, pCaption: string);  // dl:ok too-many-parameters@ae92 -- REVIEWED 2026-12-09 DTEST4F: one row of the fill_concept link table per call, a record would only rename the same 15 columns
begin
  pSql.Add('INSERT INTO concept_links (link_kind, confidence, table_name, field_name, file_id, line, col, form_name, form_class, component_name, dataset_name, symbol_id, enclosing_symbol_id, via, caption) VALUES (' +
    TT14Db.Q(pKind) + ', ' + TT14Db.Q(pConf) + ', ' + TT14Db.Q(pTable) + ', ' + TT14Db.Q(pField) + ', ' + IntToStr(pFileId) + ', ' + IntToStr(pLine) + ', 1, ' + TT14Db.Q(pForm) + ', ' + TT14Db.Q(pClass) + ', ' +
    TT14Db.Q(pComp) + ', ' + TT14Db.Q(pDataset) + ', ' + (if pSymId = '' then 'NULL' else pSymId) + ', ' + (if pEncId = '' then 'NULL' else pEncId) + ', ' + TT14Db.Q(pVia) + ', ' + TT14Db.Q(pCaption) + ')');
end;

/// <summary>Hand-fills the concept_* tables of a scratch index copy (variant app | norepo | manyid | missing); True when it wrote.</summary>
function FillConcept(const pDb, pRepoFile, pVariant: string; out pWhy: string): Boolean;
begin
  Result:= False;
  pWhy:= '';
  try
    var DfmPath, PasPath, ToolsPath: string;
    var DfmId: Integer:= FileRow(pDb, 'uMain.dfm', DfmPath);
    var PasId: Integer:= FileRow(pDb, 'uMain.pas', PasPath);
    var ToolsId: Integer:= FileRow(pDb, 'uTools.pas', ToolsPath);
    var Sql: TList<string>:= TList<string>.Create;
    try
      for var Table: string in ['concept_links', 'concept_texts', 'concept_fields', 'repo_copy'] do Sql.Add('DELETE FROM ' + Table);  // dl:ok sql-injection-concat@b863 -- REVIEWED 2026-12-09 DTEST4F: fixed literal prefix plus a Q()-quoted fixture text on a scratch database, no user input
      if (pVariant = 'app') or (pVariant = 'manyid') then
      begin
        TFile.SetLastWriteTimeUtc(pRepoFile, UnixToDateTime(RepoStamp, True));
        var Size: Int64:= TFile.GetSize(pRepoFile);
        Sql.Add('INSERT INTO repo_copy (id, state, repo_path, repo_sha256, repo_size, repo_mtime_unix, repo_schema_version, copied_at_unix, checked_at_unix, copy_format, derived_format, derived_at_unix) VALUES (1, ''copied'', ' +
          TT14Db.Q(pRepoFile) + ', ''x'', ' + IntToStr(Size) + ', ' + IntToStr(RepoStamp) + ', 5, ' + IntToStr(RepoStamp) + ', ' + IntToStr(RepoStamp) + ', 1, 1, ' + IntToStr(RepoStamp) + ')');
        var Fields: TArray<TArray<string>>:= [
          ['CUSTOMERS', '', '', ''], ['CUSTOMERS', 'ID', '', 'INTEGER'], ['CUSTOMERS', 'NAME', 'Customer name', 'VARCHAR(40)'],
          ['CUSTOMERS', 'CREDIT_LIMIT', 'Credit limit', 'DECFLOAT(16)'], ['CUSTOMERS', 'NOTES', '', 'BLOB'],
          ['SUPPLIERS', '', '', ''], ['SUPPLIERS', 'ID', '', 'INTEGER'], ['SUPPLIERS', 'NAME', 'Supplier name', 'VARCHAR(40)'],
          ['ACCOUNTS', '', '', ''], ['ACCOUNTS', 'MAX_CREDIT', 'Limit of the credit', 'DECFLOAT(16)']];
        if pVariant = 'manyid' then
          for var N: Integer:= 1 to 6 do  // dl:ok magic-literal@972e -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
            Fields:= Fields + [['T' + IntToStr(N), '', '', ''], ['T' + IntToStr(N), 'ID', '', 'INTEGER']];
        for var F: TArray<string> in Fields do
          Sql.Add('INSERT INTO concept_fields (table_name, field_name, caption, type_text) VALUES (' + TT14Db.Q(F[0]) + ', ' + TT14Db.Q(F[1]) + ', ' + TT14Db.Q(F[2]) + ', ' + TT14Db.Q(F[3]) + ')');
        var Texts: TArray<TArray<string>>:= [
          ['caption', 'CUSTOMERS', 'NAME', 'Customer name'], ['description', 'CUSTOMERS', 'NAME', 'Legal name of the buyer'],
          ['caption', 'CUSTOMERS', 'CREDIT_LIMIT', 'Credit limit'], ['caption', 'SUPPLIERS', 'NAME', 'Supplier name'],
          ['caption', 'ACCOUNTS', 'MAX_CREDIT', 'Limit of the credit'], ['table-description', 'CUSTOMERS', '', 'Buyers of the shop']];
        for var T: TArray<string> in Texts do
          Sql.Add('INSERT INTO concept_texts (place, text_kind, table_name, field_name, text) VALUES (''repository'', ' + TT14Db.Q(T[0]) + ', ' + TT14Db.Q(T[1]) + ', ' + TT14Db.Q(T[2]) + ', ' + TT14Db.Q(T[3]) + ')');
      end
      else
      begin
        var State: string:= if pVariant = 'missing' then 'missing' else 'not-configured';
        var RepoPath: string:= if pVariant = 'missing' then pRepoFile else '';
        Sql.Add('INSERT INTO repo_copy (id, state, repo_path) VALUES (1, ' + TT14Db.Q(State) + ', ' + TT14Db.Q(RepoPath) + ')');
      end;
      var ProjTexts: TArray<TArray<string>>:= [
        ['display-label', 'CUSTOMERS', 'NAME', 'Client name', '2'], ['grid-caption', 'CUSTOMERS', 'NAME', 'Cust. name', '1'],
        ['hint', 'CUSTOMERS', 'NAME', 'Type the legal name here', '1'], ['display-label', '', 'PHONE', 'Phone number', '1']];
      for var T: TArray<string> in ProjTexts do
        Sql.Add('INSERT INTO concept_texts (place, text_kind, table_name, field_name, text, uses) VALUES (''project'', ' + TT14Db.Q(T[0]) + ', ' + TT14Db.Q(T[1]) + ', ' + TT14Db.Q(T[2]) + ', ' + TT14Db.Q(T[3]) + ', ' + T[4] + ')');

      var SaveId: string:= SymbolId(pDb, 'TfrmMain.Save');
      var CopyId: string:= SymbolId(pDb, 'uTools.CopyName');
      AddLink(Sql, 'persistent-field', 'resolved', 'CUSTOMERS', 'NAME', DfmId, LineOfMarker(DfmPath, 'qryCustomersNAME'), 'frmMain', 'TfrmMain', 'qryCustomersNAME', 'qryCustomers', SymbolId(pDb, 'TfrmMain.qryCustomersNAME'), '', 'sql', 'Client name');
      AddLink(Sql, 'grid-column', 'resolved', 'CUSTOMERS', 'NAME', DfmId, LineOfMarker(DfmPath, 'colName'), 'frmMain', 'TfrmMain', 'colName', 'qryCustomers', '', '', 'repo-grid', 'Cust. name');
      AddLink(Sql, 'edit-control', 'resolved', 'CUSTOMERS', 'NAME', DfmId, LineOfMarker(DfmPath, 'edName'), 'frmMain', 'TfrmMain', 'edName', 'qryCustomers', '', '', 'sql', '');
      AddLink(Sql, 'persistent-field', 'resolved', 'SUPPLIERS', 'NAME', DfmId, LineOfMarker(DfmPath, 'qrySuppliersNAME'), 'frmMain', 'TfrmMain', 'qrySuppliersNAME', 'qryCustomers', '', '', 'origin', '');
      AddLink(Sql, 'persistent-field', 'by-name-only', '', 'PHONE', DfmId, LineOfMarker(DfmPath, 'qryCustomersPHONE'), 'frmMain', 'TfrmMain', 'qryCustomersPHONE', 'qryCustomers', '', '', '', 'Phone number');
      AddLink(Sql, 'code', 'resolved', 'CUSTOMERS', 'NAME', PasId, LineOfMarker(PasPath, 'FieldByName(''NAME'')'), 'frmMain', 'TfrmMain', '', 'qryCustomers', '', SaveId, 'FieldByName', '');
      AddLink(Sql, 'code', 'by-name-only', '', 'NAME', ToolsId, LineOfMarker(ToolsPath, 'FieldByName(''NAME'')'), '', '', '', 'pDs', '', CopyId, 'FieldByName', '');
      for var Nth: Integer:= 1 to 4 do  // dl:ok magic-literal@086b -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
        AddLink(Sql, 'code', 'by-name-only', '', 'ID', ToolsId, LineOfMarker(ToolsPath, 'FieldByName(''ID'')', Nth), '', '', '', 'pDs', '', CopyId, 'FieldByName', '');
      Sql.Add('INSERT INTO concept_texts_fts(concept_texts_fts) VALUES(''rebuild'')');
      TT14Db.Exec(pDb, Sql.ToArray);
    finally
      Sql.Free;
    end;
    Result:= True;
  except
    on E: Exception do pWhy:= E.Message;
  end;
end;

type
  /// <summary>Scratch folder, parsed-JSON owner and the `query --concept` runner of one twin run.</summary>
  TConqCtx = class
  strict private
    FFx: TC4Fx;
    FKeep: TObjectList<TJSONValue>;
  public
    constructor Create;
    destructor Destroy; override;
    function Run(const pDb, pWords: string; const pMore: TArray<string>; pText: Boolean = False): TConqRun;
    property Fx: TC4Fx read FFx;
  end;

constructor TConqCtx.Create;
begin
  inherited Create;
  FFx:= TC4Fx.Create('t4fs14-conq');
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor TConqCtx.Destroy;
begin
  FKeep.Free;
  FFx.Free;
  inherited Destroy;
end;

function TConqCtx.Run(const pDb, pWords: string; const pMore: TArray<string>; pText: Boolean): TConqRun;  // dl:ok boolean-flag-parameter@3e08 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner switch (-Text / found flag)
begin
  var Argv: TArray<string>:= ['query', '--concept', pWords, '--db', TT4fDb.Guard(pDb)];
  for var I: Integer:= 0 to High(pMore) do
    Argv:= Argv + [if (I > 0) and (pMore[I - 1] = '--db') then TT4fDb.Guard(pMore[I]) else pMore[I]];
  if not pText then Argv:= Argv + ['--json'];
  var R: TDLRunResult:= TDLEngine.Run(Argv, FFx.Work);
  Result.Rc:= R.ExitCode;
  Result.Lines:= R.OutLines;
  Result.Err:= R.StdErr;
  Result.Json:= nil;
  Result.Hits:= nil;
  if not pText then
  begin
    Result.Json:= TJSONObject.ParseJSONValue(LinesJoin(Result.Lines, #10));
    if Result.Json <> nil then FKeep.Add(Result.Json);
    var HitArr: TJSONArray:= Ja(Result.Json, 'hits');
    if HitArr <> nil then
      for var E: TJSONValue in HitArr do
        if E is TJSONObject then Result.Hits:= Result.Hits + [TJSONObject(E)];
  end;
end;

function Links(pH: TJSONValue): TJSONObject;
begin
  Result:= Jo(pH, 'links');
end;

function SectionCount(pH: TJSONValue; const pSection: string): Integer;
begin
  Result:= Ji(Jo(Links(pH), pSection), 'count');
end;

function SectionRows(pH: TJSONValue; const pSection: string): TJSONArray;
begin
  Result:= Ja(Jo(Links(pH), pSection), 'rows');
end;

function IsPlace(const pPlace: string): TFunc<TJSONObject, Boolean>;
begin
  Result:= function(pH: TJSONObject): Boolean begin Result:= Eq(Js(pH, 'place'), pPlace); end;
end;

function IsKind(const pKind: string): TFunc<TJSONObject, Boolean>;
begin
  Result:= function(pH: TJSONObject): Boolean begin Result:= Eq(Js(pH, 'kind'), pKind); end;
end;

function QEnds(const pTail: string): TFunc<TJSONObject, Boolean>;
begin
  Result:= function(pH: TJSONObject): Boolean begin Result:= EndsLike(Js(pH, 'qname'), pTail); end;
end;

function IsSampleIntNumber(pV: TJSONValue): Boolean;
begin
  Result:= (pV is TJSONNumber) and (Pos('.', pV.Value) = 0) and (Pos('e', LowerCase(pV.Value)) = 0);  // dl:ok pos-for-contains@ca97 -- REVIEWED 2026-12-09 DTEST4F: integer-ness test of a JSON number text, Pos used on purpose
end;

procedure TDLT4fs14V156ConqTest.SetupFixture;  // dl:ok method-too-long@8198, cyclomatic-complexity@2e7c, cognitive-complexity@bfec -- REVIEWED 2026-12-09 DTEST4F: one ordered scenario recording a named outcome per runner Check, splitting it would scatter the runner order; REVIEWED 2026-12-09 DTEST4F: straight-line list of the runner checks
const
  TierCaption = 2;
  TierProse = 3;
  Tier1 = 1;
  ExpectedFixtureHits = 3;
  Links3 = '3';
  Re155 = '^  \d+  \d+[.,]\d\d  \S+\s+\S+   .+:\d+   \[[a-z,]+\]$';
begin
  FRec:= TC4Rec.Create;
  var Ctx: TConqCtx:= TConqCtx.Create;
  try
    var Fx: TC4Fx:= Ctx.Fx;
    var Work: string:= Fx.Work;

    // ---- build the databases
    Fx.CopyFixture('tests\fixtures\v156\CON-Q\app', 'app');
    var Base: string:= TT4fDb.Guard(Fx.P('base.sqlite'));
    var Idx: TDLRunResult:= TDLEngine.Run(['index', Fx.P('app'), '--db', Base], Work);
    FRec.Add(C01, (Idx.ExitCode = 0) and TFile.Exists(Base), '(rc ' + IntToStr(Idx.ExitCode) + ')');
    var RepoFile: string:= Fx.P('App.dlrepo');
    TFile.WriteAllText(RepoFile, 'stand-in for the repository file: a query only STATs it', TEncoding.ASCII);
    var Dbs: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var VarIds: TArray<string>:= [C02app, C02norepo, C02manyid, C02missing];
      var Variants: TArray<string>:= ['app', 'norepo', 'manyid', 'missing'];
      for var V: Integer:= 0 to High(Variants) do
      begin
        var Db: string:= TT4fDb.Guard(Fx.P(Variants[V] + '.sqlite'));
        Dbs.Add(Variants[V], Db);
        TFile.Copy(Base, Db, True);
        var Why: string;
        var Filled: Boolean:= FillConcept(Db, RepoFile, Variants[V], Why);
        FRec.Add(VarIds[V], Filled, '(' + Why + ')');
      end;
      TDirectory.CreateDirectory(Fx.P('lib'));
      var LibDb: string:= TT4fDb.Guard(Fx.P('lib\library-Win64.sqlite'));
      TFile.Copy(Base, LibDb, True);
      var A: string:= Dbs['app'];

      // ---- Q1
      var R: TConqRun:= Ctx.Run(A, 'customer name', []);
      var H: TJSONObject:= FirstHit(R);
      FRec.Add(C03, (R.Rc = 0) and (H <> nil) and Eq(Js(H, 'qname'), 'CUSTOMERS.NAME') and Eq(Js(H, 'kind'), 'repo-field'), '(rc ' + IntToStr(R.Rc) + ', first ' + Js(H, 'qname') + ')');
      FRec.Add(C04, (H <> nil) and Eq(Js(H, 'place'), 'repository') and (Ji(H, 'tier') = TierCaption) and ArrHas(Ja(H, 'matched'), 'caption'), '(place ' + Js(H, 'place') + ' matched ' + ArrJoin(Ja(H, 'matched')) + ')');
      FRec.Add(C05, CountHits(R, function(pH: TJSONObject): Boolean begin Result:= EndsLike(Js(pH, 'qname'), 'CustomerNameChanged') and Eq(Js(pH, 'place'), 'project') and (Ji(pH, 'tier') = TierProse); end) > 0, 'no project tier-3 CustomerNameChanged hit');
      var R2: TConqRun:= Ctx.Run(A, 'customer name', ['--place', 'project,library']);
      FRec.Add(C06, (CountHits(R2, IsKind('repo-field')) = 0) and (CountHits(R2, QEnds('CustomerNameChanged')) = 1), '(hits ' + IntToStr(Length(R2.Hits)) + ')');

      // ---- Q2
      R:= Ctx.Run(A, 'client name', []);
      H:= FirstHit(R);
      FRec.Add(C07, (H <> nil) and Eq(Js(H, 'qname'), 'CUSTOMERS.NAME') and ArrHas(Ja(H, 'matched'), 'display-label') and Eq(Js(Jo(H, 'field'), 'caption'), 'Customer name') and Eq(Js(H, 'place'), 'repository'), '(first ' + Js(H, 'qname') + ')');
      R:= Ctx.Run(A, 'supplier name', []);
      H:= FirstHit(R);
      var Other: TJSONObject:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C08, (H <> nil) and Eq(Js(H, 'qname'), 'SUPPLIERS.NAME') and (Ji(H, 'tier') = TierCaption) and ((Other = nil) or (Ji(Other, 'tier') > TierCaption)), '(first ' + Js(H, 'qname') + ')');

      // ---- Q3 / Q4
      R:= Ctx.Run(A, 'cust name', []);
      H:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C09, (H <> nil) and (Ji(H, 'tier') = TierCaption) and ArrHas(Ja(H, 'matched'), 'grid-caption'), '(matched ' + ArrJoin(Ja(H, 'matched')) + ')');
      R:= Ctx.Run(A, 'legal name buyer', []);
      H:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C10, (H <> nil) and (Ji(H, 'tier') = TierProse) and ArrHas(Ja(H, 'matched'), 'description') and IsTrue(H, 'allTerms'), '(matched ' + ArrJoin(Ja(H, 'matched')) + ')');

      // ---- Q5
      R:= Ctx.Run(A, 'limit', []);
      var Tiers: TArray<Integer>:= nil;
      for var Hit: TJSONObject in R.Hits do
        Tiers:= Tiers + [(if Ji(Hit, 'tier') = NoNum then 0 else Ji(Hit, 'tier'))];
      var Sorted: Boolean:= True;
      for var T: Integer:= 1 to High(Tiers) do
        if Tiers[T] < Tiers[T - 1] then Sorted:= False;
      var Exact: TJSONObject:= FirstEndsLike(R, 'TfrmMain.Limit');
      var Cap: TJSONObject:= HitOf(R, 'CUSTOMERS.CREDIT_LIMIT');
      var Fuzzy: TJSONObject:= FirstEndsLike(R, 'CreditLimitChanged');
      FRec.Add(C11, (Exact <> nil) and (Cap <> nil) and (Fuzzy <> nil) and (Ji(Exact, 'tier') = Tier1) and Eq(Js(Exact, 'place'), 'project') and (Ji(Cap, 'tier') = TierCaption) and (Ji(Fuzzy, 'tier') = TierProse), '(tiers ' + IntToStr(Ji(Exact, 'tier')) + ',' + IntToStr(Ji(Cap, 'tier')) + ',' + IntToStr(Ji(Fuzzy, 'tier')) + ')');  // dl:ok boolean-expression-complexity@e677 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
      FRec.Add(C12, Sorted and (Length(Tiers) >= ExpectedFixtureHits) and InOrder(R, 'uMain.TfrmMain.Limit', 'CUSTOMERS.CREDIT_LIMIT', 'uMain.TfrmMain.CreditLimitChanged'), '(tiers count ' + IntToStr(Length(Tiers)) + ')');
      FRec.Add(C13, not InOrder(R, 'uMain.TfrmMain.CreditLimitChanged', 'CUSTOMERS.CREDIT_LIMIT', 'uMain.TfrmMain.Limit'), 'inverted order still matched');
      FRec.Add(C14, CountHits(R, QEnds('TfrmMain.Limit')) = 1, 'Limit hit repeated or missing');
      FRec.Add(C15, (Ji(R.Json, 'count') = Length(R.Hits)) and (Ji(R.Json, 'allTermsCount') = CountHits(R, function(pH: TJSONObject): Boolean begin Result:= Ji(pH, 'tier') <= TierProse; end)) and IsZero(Jn(Exact, 'score')) and IsZero(Jn(Cap, 'score')) and (Jn(Fuzzy, 'score') > 0), 'count/allTermsCount/score mismatch');
      R:= Ctx.Run(A, 'name', []);
      var T1: TArray<string>:= QNames(R, function(pH: TJSONObject): Boolean begin Result:= Ji(pH, 'tier') = Tier1; end);
      FRec.Add(C16, (Length(T1) = ExpectedFixtureHits) and Eq(T1[0], 'uMain.TfrmMain.Name') and Eq(T1[1], 'CUSTOMERS.NAME') and Eq(T1[2], 'SUPPLIERS.NAME'), '(' + string.Join(' | ', T1) + ')');
      R:= Ctx.Run(A, 'credit limit', ['--kind', 'repo-field']);
      var T2: TArray<string>:= QNames(R, function(pH: TJSONObject): Boolean begin Result:= Ji(pH, 'tier') = TierCaption; end);
      FRec.Add(C17, (Length(T2) = 2) and Eq(T2[0], 'CUSTOMERS.CREDIT_LIMIT') and Eq(T2[1], 'ACCOUNTS.MAX_CREDIT'), '(' + string.Join(' | ', T2) + ')');
      R:= Ctx.Run(A, 'legal name', []);
      H:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C18, (H <> nil) and (Ji(H, 'tier') = TierProse), 'tier ' + IntToStr(Ji(H, 'tier')));

      // ---- Q6
      R:= Ctx.Run(A, 'credit_limit', []);
      H:= FirstHit(R);
      FRec.Add(C19, (H <> nil) and Eq(Js(H, 'qname'), 'CUSTOMERS.CREDIT_LIMIT') and (Ji(H, 'tier') = Tier1) and ArrHas(Ja(H, 'matched'), 'name') and IsZero(Jn(H, 'score')), '(first ' + Js(H, 'qname') + ')');
      R:= Ctx.Run(A, 'customers', []);
      H:= HitOf(R, 'CUSTOMERS');
      FRec.Add(C20, (H <> nil) and Eq(Js(H, 'kind'), 'repo-table') and (Ji(H, 'tier') = Tier1) and not HasKey(H, 'links'), '(kind ' + Js(H, 'kind') + ')');

      // ---- Q7 / Q8
      R:= Ctx.Run(A, 'name', ['--kind', 'repo-field']);
      var C: TJSONObject:= HitOf(R, 'CUSTOMERS.NAME');
      var S: TJSONObject:= HitOf(R, 'SUPPLIERS.NAME');
      var Cl: TJSONObject:= Links(C);
      FRec.Add(C21, (Cl <> nil) and (SectionCount(C, 'persistentFields') = 1) and (SectionCount(C, 'gridColumns') = 1) and (SectionCount(C, 'editControls') = 1) and (SectionCount(C, 'forms') = 1) and  // dl:ok boolean-expression-complexity@1926 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        Eq(Js(Item(SectionRows(C, 'forms'), 0), 'class'), 'TfrmMain'), 'links shape');
      var Vias: TArray<string>:= nil;
      var BadIn: Integer:= 0;
      var CodeRows: TJSONArray:= SectionRows(C, 'code');
      if CodeRows <> nil then
        for var Row: TJSONValue in CodeRows do
        begin
          Vias:= Vias + [Js(Row, 'via')];
          if not EndsLike(Js(Row, 'in'), 'TfrmMain.Save') then Inc(BadIn);
        end;
      FRec.Add(C22, (IndexOfOrd(Vias, 'FieldByName') >= 0) and (IndexOfOrd(Vias, 'persistent-field') >= 0) and (BadIn = 0), '(vias ' + string.Join(',', Vias) + '; count ' + IntToStr(SectionCount(C, 'code')) + ')');
      var Pf0: TJSONValue:= Item(SectionRows(C, 'persistentFields'), 0);
      FRec.Add(C23, (Cl <> nil) and Eq(Js(Pf0, 'component'), 'qryCustomersNAME') and Eq(Js(Pf0, 'form'), 'frmMain') and Eq(Js(Pf0, 'dataset'), 'qryCustomers') and Eq(Js(Pf0, 'caption'), 'Client name') and Eq(Js(Pf0, 'via'), 'sql') and (Ji(Pf0, 'line') > 0), 'persistent-field row');  // dl:ok boolean-expression-complexity@51af -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
      FRec.Add(C24, (S <> nil) and (SectionCount(S, 'code') = 0) and (SectionCount(S, 'persistentFields') = 1) and Eq(Js(Item(SectionRows(S, 'persistentFields'), 0), 'via'), 'origin'), 'SUPPLIERS.NAME links');
      var Cb: TJSONObject:= Jo(Cl, 'codeByNameOnly');
      var Sb: TJSONObject:= Jo(Links(S), 'codeByNameOnly');
      FRec.Add(C25, (Cb <> nil) and (Sb <> nil) and (Ji(Cb, 'count') = 1) and (Ji(Sb, 'count') = 1) and (Ji(Cb, 'candidateTables') = 2) and Eq(Js(Item(Ja(Cb, 'rows'), 0), 'receiver'), 'pDs') and  // dl:ok boolean-expression-complexity@99c2 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        EndsLike(Js(Item(Ja(Cb, 'rows'), 0), 'in'), 'CopyName') and EndsLike(Js(Item(Ja(Sb, 'rows'), 0), 'file'), 'uTools.pas'), '(c ' + IntToStr(Ji(Cb, 'count')) + ' s ' + IntToStr(Ji(Sb, 'count')) + ' tables ' + IntToStr(Ji(Cb, 'candidateTables')) + ')');
      var ToolsInCode: Integer:= 0;
      if CodeRows <> nil then
        for var Row: TJSONValue in CodeRows do
          if EndsLike(Js(Row, 'file'), 'uTools.pas') then Inc(ToolsInCode);
      FRec.Add(C26, (ToolsInCode = 0) and (PsCount(SectionRows(S, 'code')) = 0), 'by-name rows leaked into code lists');
      var Texts: TJSONArray:= Ja(C, 'texts');
      var Labels: Integer:= 0;
      if Texts <> nil then
        for var Tx: TJSONValue in Texts do
          if Eq(Js(Tx, 'kind'), 'display-label') and (Ji(Tx, 'uses') = 2) and Eq(Js(Tx, 'place'), 'project') then Inc(Labels);
      FRec.Add(C27, (C <> nil) and Eq(Js(Item(Texts, 0), 'kind'), 'caption') and Eq(Js(Item(Texts, 0), 'place'), 'repository') and (Labels = 1), 'texts[]');

      // ---- Q9
      var M: string:= Dbs['manyid'];
      R:= Ctx.Run(M, 'id', ['--kind', 'repo-field']);
      H:= HitOf(R, 'CUSTOMERS.ID');
      var Cbn: TJSONObject:= Jo(Links(H), 'codeByNameOnly');
      FRec.Add(C28, (H <> nil) and (Ji(Cbn, 'count') = 4) and (Ji(Cbn, 'candidateTables') = 8) and (PsCount(Ja(Cbn, 'rows')) = 0), '(count ' + IntToStr(Ji(Cbn, 'count')) + ' tables ' + IntToStr(Ji(Cbn, 'candidateTables')) + ')');  // dl:ok magic-literal@42d6 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      R:= Ctx.Run(M, 'id', ['--kind', 'repo-field', '--links', Links3]);
      H:= HitOf(R, 'CUSTOMERS.ID');
      Cbn:= Jo(Links(H), 'codeByNameOnly');
      FRec.Add(C29, (H <> nil) and (PsCount(Ja(Cbn, 'rows')) = 3) and (Ji(Cbn, 'count') = 4), 'rows capped at 3');  // dl:ok magic-literal@7ff1 -- REVIEWED 2026-12-09 DTEST4F: fixture line / count / tier number copied from the runner check
      R:= Ctx.Run(A, 'customer name', ['--links', '0']);
      H:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C30, (H <> nil) and (SectionCount(H, 'persistentFields') = 1) and (PsCount(SectionRows(H, 'persistentFields')) = 0) and (PsCount(SectionRows(H, 'code')) = 0) and (SectionCount(H, 'code') = 2), 'counts only');
      R:= Ctx.Run(A, 'customer name', ['--links', 'x']);
      FRec.Add(C31, (R.Rc = 2) and Rx(R.Err, 'ERROR: --links') and (Trim(LinesJoin(R.Lines, '')) = ''), '(rc ' + IntToStr(R.Rc) + ')');

      // ---- Q10 (control; the stale-copy checks come last: they change the stand-in repository file)
      R:= Ctx.Run(A, 'customer name', []);
      var Rp: TJSONObject:= PlaceEntry(R, 'repository');
      FRec.Add(C32, Rx(R.Err, '(?m)^repository: copy from \d{4}-\d\d-\d\d \d\d:\d\d of ') and not Rx(R.Err, 'is stale') and (Rp <> nil) and IsFalse(Rp, 'stale') and Eq(Js(Rp, 'state'), 'copied') and  // dl:ok boolean-expression-complexity@09b1 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        Eq(Js(Rp, 'path'), RepoFile) and Rx(Js(Rp, 'copiedAt'), '^\d{4}-\d\d-\d\dT'), '(err: ' + R.Err.Trim + ')');
      FRec.Add(C33, not Rx(LinesJoin(R.Lines, #10), '(?m)^repository:'), 'note line on stdout');
      var LibNote: TConqRun:= Ctx.Run(A, 'customer name', ['--place', 'project']);
      var Skipped: Integer:= 0;
      var LnPlaces: TJSONArray:= Ja(LibNote.Json, 'places');
      if LnPlaces <> nil then
        for var Pl: TJSONValue in LnPlaces do
          if Eq(Js(Pl, 'state'), 'skipped') then Inc(Skipped);
      FRec.Add(C34, not Rx(LibNote.Err, 'repository:') and not Rx(LibNote.Err, 'library:') and (Skipped = 2), '(err: ' + LibNote.Err + ')');

      // ---- Q12 (1.55 shape), on the Q10 control run
      var Keys155: TArray<string>:= ['rank', 'qname', 'kind', 'file', 'line', 'score', 'matched', 'allTerms'];
      var Sym: TJSONObject:= FirstEndsLike(R, 'CustomerNameChanged');
      var Missing: string:= '';
      for var K: string in Keys155 do
        if not HasKey(Sym, K) then Missing:= Missing + K + ',';
      FRec.Add(C35, (Sym <> nil) and (Missing = '') and IsSampleIntNumber(Jv(Sym, 'rank')) and (Jv(Sym, 'qname') is TJSONString) and (Jv(Sym, 'matched') is TJSONArray) and (Jv(Sym, 'allTerms') is TJSONBool) and  // dl:ok boolean-expression-complexity@2a8a -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        HasKey(R.Json, 'query') and HasKey(R.Json, 'count') and HasKey(R.Json, 'allTermsCount'), '(missing: ' + Missing + ')');
      var Tt: TConqRun:= Ctx.Run(A, 'customer name', [], True);
      var SymLine: string:= '';
      for var Ln: string in Tt.Lines do
        if Ln.ToLower.Contains('customernamechanged') then
        begin
          SymLine:= Ln;
          Break;
        end;
      FRec.Add(C36, Rx(SymLine, ' place=project$'), '(' + SymLine + ')');
      FRec.Add(C37, Rx(TRegEx.Replace(SymLine, ' place=project$', '', [roIgnoreCase]), Re155), '(' + SymLine + ')');
      FRec.Add(C38, (Length(Tt.Lines) > 0) and Rx(Tt.Lines[0], '^concept "customer name": \d+ hit\(s\) \(\d+ match every word\)$'), '(' + (if Length(Tt.Lines) > 0 then Tt.Lines[0] else '') + ')');

      // ---- Q16 (text detail lines)
      var All: string:= LinesJoin(Tt.Lines, #10);
      FRec.Add(C39, Rx(All, '(?m)^  1  0[.,]00  repo-field CUSTOMERS\.NAME   .+App\.dlrepo:0   \[caption,.*\] place=repository$') and
        Rx(All, '(?m)^       caption "Customer name"  VARCHAR\(40\)   also shown as: "Client name" \(2\), "Cust\. name" \(1\)$'), 'repo-field text lines');
      FRec.Add(C40, Rx(All, '(?m)^       persistent fields 1, grid columns 1, edit controls 1, forms 1, code 2, by name only 1 \(2 tables\)$'), 'counts line');
      FRec.Add(C41, Rx(All, '(?m)^         persistent-field  frmMain\.qryCustomersNAME   .+uMain\.dfm:\d+$') and Rx(All, '(?m)^         grid-column       frmMain\.colName   ') and
        Rx(All, '(?m)^         code              uMain\.TfrmMain\.Save   .+uMain\.pas:\d+   FieldByName$') and Rx(All, '(?m)^         by name only      uTools\.CopyName   .+uTools\.pas:\d+   pDs\.FieldByName$'), 'link rows');

      // ---- Q13
      R:= Ctx.Run(A, 'customer name', ['--place', 'bogus']);
      FRec.Add(C42, (R.Rc = 2) and Rx(R.Err, 'ERROR: --place accepts library, project, repository') and (Trim(LinesJoin(R.Lines, '')) = ''), '(rc ' + IntToStr(R.Rc) + ')');
      R:= Ctx.Run(A, 'name', ['--place', 'repository']);
      FRec.Add(C43, (R.Rc = 0) and (Length(R.Hits) >= 2) and (CountHits(R, function(pH: TJSONObject): Boolean begin Result:= not Eq(Js(pH, 'place'), 'repository'); end) = 0), '(hits ' + IntToStr(Length(R.Hits)) + ')');

      // ---- Q14
      R:= Ctx.Run(A, 'customer name', ['--db', LibDb]);
      var Lp: TJSONObject:= PlaceEntry(R, 'library');
      FRec.Add(C44, (CountHits(R, function(pH: TJSONObject): Boolean begin Result:= Eq(Js(pH, 'place'), 'library') and EndsLike(Js(pH, 'qname'), 'CustomerNameChanged'); end) = 1) and (Lp <> nil) and  // dl:ok boolean-expression-complexity@6469 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        Eq(Js(Lp, 'state'), 'ok') and Eq(Js(Lp, 'db'), LibDb) and not Rx(R.Err, 'library:'), '(err: ' + R.Err.Trim + ')');
      var Pi: TArray<string>:= QNames(R, function(pH: TJSONObject): Boolean begin Result:= True; end);
      for var I: Integer:= 0 to High(Pi) do Pi[I]:= Pi[I] + '@' + Js(R.Hits[I], 'place');
      var ProjAt: Integer:= IndexOfOrd(Pi, 'uMain.TfrmMain.CustomerNameChanged@project');
      var LibAt: Integer:= IndexOfOrd(Pi, 'uMain.TfrmMain.CustomerNameChanged@library');
      FRec.Add(C45, (ProjAt < LibAt) and (ProjAt >= 0), 'project at ' + IntToStr(ProjAt) + ', library at ' + IntToStr(LibAt));
      R:= Ctx.Run(A, 'customer name', []);
      Lp:= PlaceEntry(R, 'library');
      FRec.Add(C46, Rx(R.Err, '(?m)^library: not configured') and (Lp <> nil) and Eq(Js(Lp, 'state'), 'not-configured') and (CountHits(R, IsPlace('library')) = 0), 'library note');

      // ---- Q15
      R:= Ctx.Run(A, 'name', ['--kind', 'repo-field']);
      FRec.Add(C47, (Length(R.Hits) >= 2) and (CountHits(R, function(pH: TJSONObject): Boolean begin Result:= not Eq(Js(pH, 'kind'), 'repo-field'); end) = 0), '(hits ' + IntToStr(Length(R.Hits)) + ')');
      R:= Ctx.Run(A, 'customer name', ['--kind', 'method']);
      FRec.Add(C48, (CountHits(R, QEnds('CustomerNameChanged')) = 1) and (CountHits(R, IsPlace('repository')) = 0), 'kind method');

      // ---- Q11 / Q18
      R:= Ctx.Run(Dbs['norepo'], 'client name', []);
      H:= HitOf(R, 'CUSTOMERS.NAME');
      FRec.Add(C49, (R.Rc = 0) and Rx(R.Err, '(?m)^repository: not configured'), '(rc ' + IntToStr(R.Rc) + ')');
      FRec.Add(C50, (H <> nil) and Eq(Js(H, 'kind'), 'dfm-caption') and Eq(Js(H, 'place'), 'project') and (Ji(H, 'tier') = TierCaption) and EndsLike(Js(H, 'file'), 'uMain.dfm') and (Ji(H, 'line') > 0) and  // dl:ok boolean-expression-complexity@89cc -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        (SectionCount(H, 'persistentFields') = 1), '(kind ' + Js(H, 'kind') + ' place ' + Js(H, 'place') + ' file ' + Js(H, 'file') + ')');
      R:= Ctx.Run(A, 'client name', []);
      FRec.Add(C51, not Rx(R.Err, 'repository: not configured'), 'control');
      R:= Ctx.Run(A, 'phone number', []);
      H:= FirstHit(R);
      FRec.Add(C52, (H <> nil) and Eq(Js(H, 'qname'), '?.PHONE') and Eq(Js(H, 'kind'), 'dfm-caption') and Eq(Js(H, 'place'), 'project') and (SectionCount(H, 'persistentFields') = 1), '(first ' + Js(H, 'qname') + ')');
      R:= Ctx.Run(A, 'summary remarks', []);
      FRec.Add(C53, CountHits(R, IsPlace('repository')) = 0, 'repository hits for absent words');

      // ---- Q17
      R:= Ctx.Run(Base, 'customer name', []);
      Rp:= PlaceEntry(R, 'repository');
      FRec.Add(C54, (R.Rc = 0) and Rx(R.Err, '(?m)^repository: not copied \(this index was made by a directory scan and has no project file\); repository hits need a project index: drag-lint index --project ') and  // dl:ok boolean-expression-complexity@9b4d -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition ported verbatim
        not Rx(R.Err, 'made before 1\.56') and (Rp <> nil) and Eq(Js(Rp, 'state'), 'not-copied-yet') and (CountHits(R, IsPlace('project')) >= 1), '(err: ' + R.Err.Trim + ')');
      R:= Ctx.Run(Dbs['missing'], 'customer name', []);
      FRec.Add(C55, Rx(R.Err, '(?m)^repository: not found at index time: .+App\.dlrepo'), '(err: ' + R.Err.Trim + ')');
      R:= Ctx.Run(A, 'zzzqqq nothing', []);
      FRec.Add(C56, (R.Rc = 1) and (Ji(R.Json, 'count') = 0), '(rc ' + IntToStr(R.Rc) + ')');

      // ---- Q10 stale (last: it changes the stand-in repository file)
      TFile.AppendAllText(RepoFile, ' -- changed after the copy', TEncoding.ASCII);
      R:= Ctx.Run(A, 'customer name', ['--project', 'C:\P\App.dproj']);  // dl:ok hardcoded-absolute-path@6bcb -- REVIEWED 2026-12-09 DTEST4F: fixture string handed to the engine, never touches the file system
      Rp:= PlaceEntry(R, 'repository');
      FRec.Add(C57, Rx(R.Err, '(?m)^repository: copy from .+ is stale \(.+App\.dlrepo changed since\); refresh: drag-lint index --project C:\\P\\App\.dproj --db ') and (Rp <> nil) and IsTrue(Rp, 'stale') and
        Rx(Js(Rp, 'note'), '^repository: copy from[\s\S]*is stale[\s\S]*$'), '(err: ' + R.Err.Trim + ')');
      FRec.Add(C58, Eq(Js(FirstHit(R), 'qname'), 'CUSTOMERS.NAME'), 'stale copy answer');
      var NoteLines: Integer:= 0;
      for var El: string in R.Err.Split([#10]) do
        if El.StartsWith('repository:', True) then Inc(NoteLines);
      FRec.Add(C59, NoteLines = 1, 'note lines ' + IntToStr(NoteLines));
      TFile.Delete(RepoFile);
      R:= Ctx.Run(A, 'customer name', []);
      FRec.Add(C60, Rx(R.Err, '(?m)^repository: copy from .+; .+App\.dlrepo no longer exists'), '(err: ' + R.Err.Trim + ')');
    finally
      Dbs.Free;
    end;
  finally
    Ctx.Free;
  end;
end;

procedure TDLT4fs14V156ConqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14V156ConqTest.T1ConqCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConqCheck', [C01, C02app, C02norepo, C02manyid, C02missing, C03, C04, C05, C06, C07, C08, C09, C10, C11, C12, C13, C14, C15, C16, C17, C18, C19, C20, C21, C22, C23, C24, C25, C26, C27, C28, C29, C30,
    C31, C32, C33, C34, C35, C36, C37, C38, C39, C40, C41, C42, C43, C44, C45, C46, C47, C48, C49, C50, C51, C52, C53, C54, C55, C56, C57, C58, C59, C60]);
  TDUnitX.RegisterTestFixture(TDLT4fs14V156ConqTest);

end.
