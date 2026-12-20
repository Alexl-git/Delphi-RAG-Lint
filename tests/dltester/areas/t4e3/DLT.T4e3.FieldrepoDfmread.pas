unit DLT.T4e3.FieldrepoDfmread;

/// <summary>Twin of run_fieldrepo_dfmread.ps1 : DfmReadTests.exe (built gated) plus repo read-dfm on the dfmread fixture forms (D1..D20: dry run, calc bodies, lookups, events, alternatives, binary DFM, usage, apply, select, schema facts, a second folder, transactions, JSON, grid column order, schema 2 refusal, ALIGNMENT); 71 checks -> 71 tests.</summary>
/// <remarks>Port of run_fieldrepo_dfmread.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner never stops on a red check; the twin mirrors that (only a missing engine aborts it, F0). Engine output is normalised to LF lines (the runner joins PowerShell lines with LF). D6 uses the RAD Studio convert.exe (not a compiler, not gated) and compares the engine output on the binary DFM with the one on its text form. An exception inside a step is recorded red (ABORT) and ends the sequence. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_dfmread.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoDfmreadTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3FieldrepoDfmreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
 System.Generics.Collections,
  DLT.T4e3.Common;

const
  CHECKS: array[0..70] of string = (
    'F0 engine exe present',
    'U0 the unit tests build',
    'U1 unit tests (Summary pass>=1 fail=0, exit 0)',
    'D1a kinds and table of a TTable',
    'D1b one-table SELECT; the computed column has no table column',
    'D1c a join is read per field (1.54.1 ORIGIN); a TFDMemTable with no table is a dataset HOME since 1.67 TT-1',
    'D1d totals, header, dry run, no byte written',
    'D1e inherited dataset and fields are reported, not guessed',
    'D2a calc body with macros',
    'D2b internal-calc body holds only its own statement',
    'D2c IsNull travels with the insert',
    'D2d a calc field nobody assigns is reported',
    'D2e aggregate expression',
    'D3a lookup wiring, dataset of the form',
    'D3b lookup dataset of a data module in the folder',
    'D3c unresolved dataset and multi-field key BLOCKED',
    'D4a OnGetText stored in its column',
    'D4b an empty handler is reported',
    'D4c too long for its column BLOCKED',
    'D5 disagreeing datasets: OQ3 tie-break checks one caption, the other unchecked',
    'D6 a binary DFM gives the same output as its text form',
    'D7a --dataset reads one dataset',
    'D7b an unknown dataset exits 1',
    'D8 usage errors exit 2, --dry-run wins, nothing written',
    'D9a --apply writes the 18 checked changes, one log line each',
    'D9b repo check: kinds and macros consistent (only the blocked lookup is incomplete)',
    'D9c a second read: nothing checked is left',
    'D10a both alternatives refused, one applied',
    'D10b an update without its row is refused, nothing written',
    'D11a a real column is not turned into a calc field',
    'D11a2 its body is not a checked change',
    'D11b a data field the schema does not have is blocked',
    'D11c the DFM wins on a hand-kept value, schema columns are not touched',
    'D11d a lookup key that is not the primary key is a warning',
    'D13a the data module of the second folder',
    'D13b unreadable DFMs of the folder are warnings',
    'D13c an unreadable DFM asked for exits 1 with its name',
    'D14a continued SQL and label',
    'D14e lookup keys are columns, not the names the SQL gives them; a computed result is blocked',
    'D14b two components of one field: unchecked alternatives',
    'D14c an inline dataset is reported, its new field gives no change',
    'D14d a dataset without fields',
    'D15a a failing change rolls the good one back',
    'D15b --select with --dry-run writes nothing',
    'D15c0 the fixture was edited',
    'D15c a hand-kept column the DFM does not state survives apply',
    'D15d a hand-kept value the DFM contradicts is replaced and logged',
    'D12 --json: one object, same counts',
    'D16a the four TField events',
    'D16b OnChange with the component itself',
    'D16c the DBTable column events, parameters renamed',
    'D16d a Clear branch',
    'D16e the event of an unbound column is reported, not stored; 1.71: a banded column''s event goes to DL_LAYOUT_EVENTS (DBBanded) when its field has a row, else a warning',
    'D16f an event of a column whose field has no row is reported, no row is made for it',
    'D17a order, a field bound twice, an unbound column',
    'D17b banded view, data source of a data module',
    'D17c a join: the column the SQL names, a computed one without table',
    'D17d an unknown data source: stored without table, reported',
    'D17e a card view and an inherited view are reported, not stored',
    'D17f --dataset limits the views too',
    'D18a apply; check has no macro or cycle finding, and warns of grid columns without a field row',
    'D18b a second read has no change',
    'D18c0 the fixture blocks were found',
    'D18c two swapped columns: two updates of COLUMN_INDEX; a vanished column: an unchecked delete',
    'D18d apply leaves only the delete',
    'D18e the delete by its id',
    'D18g a stated Index moves the column, the others close up',
    'D18h an Index behind the columns read so far moves nothing',
    'D18f --dataset proposes no delete for other views',
    'D19 a schema-2 repository: run repo migrate first (exit 1)',
    'D20 ALIGNMENT: taCenter = 2, not stated = NULL');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  CONVERT_EXE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\convert.exe'; // dl:ok hardcoded-absolute-path@05e0 -- REVIEWED 2026-12-08 DTEST4E-LINT: the RAD Studio 37.0 DFM converter the runner calls by this path
  TWO_LINES: array[0..53] of string = (
    'object frmTwo: TfrmTwo',
    '  object qryLong: TFDQuery',
    '    SQL.Strings = (',
    '      ''SELECT T.ID, ''#39''end''#39'' AS MARK, T.CAPTION AS '' +',
    '        ''CAP''',
    '      ''FROM LONGTAB T -- end'')',
    '    object qryLongID: TIntegerField',
    '      FieldName = ''ID''',
    '    end',
    '    object qryLongCAP: TStringField',
    '      DisplayLabel = ''It''#39''s'' +',
    '        '' "end"''',
    '      FieldName = ''CAP''',
    '      Size = 10',
    '    end',
    '    object qryLongCAP2: TStringField',
    '      DisplayLabel = ''Other''',
    '      FieldName = ''cap''',
    '      Size = 10',
    '    end',
    '    object qryLongREASON: TStringField',
    '      FieldKind = fkLookup',
    '      FieldName = ''REASON''',
    '      LookupDataSet = dmOther.tblReason',
    '      LookupKeyFields = ''Code''',
    '      LookupResultField = ''Text''',
    '      KeyFields = ''ID''',
    '      Lookup = True',
    '    end',
    '    object qryLongDEST: TStringField',
    '      FieldKind = fkLookup',
    '      FieldName = ''DESTNAME''',
    '      LookupDataSet = qryDest',
    '      LookupKeyFields = ''DNO''',
    '      LookupResultField = ''FULLNAME''',
    '      KeyFields = ''CAP''',
    '      Lookup = True',
    '    end',
    '  end',
    '  object qryDest: TFDQuery',
    '    SQL.Strings = (',
    '      ''SELECT D.NO AS DNO, D.A || D.B AS FULLNAME FROM DEST D'')',
    '  end',
    '  object tblNone: TTable',
    '    TableName = ''NONE.DB''',
    '  end',
    '  inline Frame1: TFrame1',
    '    inherited tblIn: TTable',
    '      object tblInNEW: TIntegerField',
    '        FieldName = ''NEWONE''',
    '      end',
    '    end',
    '  end',
    'end');

var
  GWork: string;
  GDfm: string;
  GX: string;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
  Result.StdOut:= Result.StdOut.Replace(#13#10, #10);
end;

function Dfm(const pMore: array of string; const pDfm, pRepo: string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function NewRepo(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  Eng(['repo', 'init', '--repo', Result]);
end;

function Has(const pR: TDLProcResult; const pText: string): Boolean;
begin
  Result:= pR.StdOut.Contains(pText);
end;

function InfoZero(const pRepo: string): Boolean;
begin
  Result:= TT4e3.Rx(Eng(['repo', 'info', '--json', '--repo', pRepo]).StdOut, '"DL_FIELDS_INFO":0');
end;

function CodesOf(const pA: array of TDLProcResult): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pA) do
    Result:= Result + (if I > 0 then ',' else '') + IntToStr(pA[I].ExitCode);
end;

function ReplaceGroup1(const pText, pPattern, pSuffix: string): string;
begin
  Result:= pText;
  var Ms: TMatchCollection:= TRegEx.Matches(pText, pPattern);
  for var I: Integer:= Ms.Count - 1 downto 0 do
    Result:= Copy(Result, 1, Ms[I].Index - 1) + Ms[I].Groups[1].Value + pSuffix + Copy(Result, Ms[I].Index + Ms[I].Length, MaxInt);
end;
procedure SectionD1(pSeq: TT4e3Seq; const pFix: string; out pR: TDLProcResult);
begin
  var H0: string:= TT4e3.HashOf(GX);
  var R: TDLProcResult:= Dfm([], GDfm, GX);
  pSeq.Add(Has(R, 'tblOrders (TTable) -> ORDERS: 5 data, 3 calc, 3 lookup, 1 internal-calc, 1 aggregate'), R.StdOut);
  pSeq.Add(Has(R, 'qryTools2 (TFDQuery) -> TOOLS: 3 data') and Has(R, #10'  no table column: Cnt'#10), R.StdOut);
  pSeq.Add(Has(R, 'qryJoin (TQuery) -> JOIN ORDERS TOOLS') and Has(R, 'memX (TFDMemTable) -> HOME @frmOrders.memX: 1 data') and not Has(R, 'memX (TFDMemTable) -> UNRESOLVED'), R.StdOut);
  pSeq.Add((R.ExitCode = 0) and Has(R, 'total 6 datasets, 0 unresolved; 13 data, 4 calc, 3 lookup, 1 internal-calc, 1 aggregate; 2 without a table column') and Has(R, 'dataset homes: 1 datasets with no table, 1 fields')  // dl:ok boolean-expression-complexity@252a -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and Has(R, 'direction dfm-to-repo, 23 changes, 4 blocked, 1 unchecked') and Has(R, 'dry run: nothing written') and (H0 = TT4e3.HashOf(GX)),
    'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut);
  var Ri: TDLProcResult:= Dfm([], TPath.Combine(pFix, 'uChild.dfm'), GX);
  pSeq.Add(Has(Ri, 'tblOrders (TTable) -> UNRESOLVED (no TableName and no SQL in the DFM (inherited: its own properties are in the ancestor''s DFM))')
    and Has(Ri, '1 inherited fields not read (FieldName is in the ancestor''s DFM): tblOrdersQTY'), Ri.StdOut);
  pSeq.Add(Has(R, 'ORDERS|TOTAL:  -> FIELD_KIND=2; FIELD_AS_TYPE=AsFloat; VAR_TYPE=double; CALC_BODY={{TOTAL}}.Value := {{QTY}}.Value * {{PRICE}}.Value;'), R.StdOut);
  pSeq.Add(Has(R, 'CALC_BODY=if {{TOTAL}}.Value > 100 then\r\n  {{BIG}}.AsString := ''yes''\r\nelse\r\n  {{BIG}}.AsString := ''no'';'#10), R.StdOut);
  pSeq.Add(Has(R, 'CALC_BODY={{LATE}}.Value := not {{PRICE}}.IsNull;'), R.StdOut);
  pSeq.Add(Has(R, 'tblOrdersORPHAN: no CALC_BODY: tblOrdersCalcFields does not assign it'), R.StdOut);
  pSeq.Add(Has(R, 'ORDERS|SUMQ:  -> FIELD_KIND=5; CALC_BODY=SUM(Qty)'), R.StdOut);
  pSeq.Add(Has(R, 'SOURCEKEY=TOOLID; DESTKEY=ID; DESTVALUE=NAME; DESTTABLE=TOOLS'), R.StdOut);
  pSeq.Add(Has(R, 'DESTKEY=CODE; DESTVALUE=TEXT; DESTTABLE=REASONS'), R.StdOut);
  pSeq.Add(Has(R, 'ORDERS|GONE SOURCEKEY:  -> A;B'#10'  BLOCKED: multi-field lookup key')
    and Has(R, 'ORDERS|GONE DESTTABLE:  -> dmNowhere.tblX'#10'  BLOCKED: unresolved lookup dataset dmNowhere.tblX'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'insert DL_FIELDS_INFO ORDERS\|QTY: [^\n]*ONGETTEXT_BODY=if \{\{LATE\}\}\.Value then\\r\\n  Text := ''!'' \+ Sender\.AsString;')
    and not Has(R, 'DL_LAYOUT_EVENTS'), R.StdOut);
  pSeq.Add(Has(R, 'tblOrdersQTY.OnValidate: not read: the handler is empty'), R.StdOut);
  pSeq.Add(Has(R, 'ORDERS|NOTE DISPLAY_FORMAT:  -> a display format that is too long'#10'  BLOCKED: longer than DISPLAY_FORMAT(20)'), R.StdOut);
  pSeq.Add(Has(R, 'TOOLS|NAME DISPLAY_LABEL:  -> Tool name'#10'  (unchecked)') and Has(R, 'TOOLS|NAME DISPLAY_LABEL:  -> Other name'#10)
    and not Has(R, 'TOOLS|NAME DISPLAY_LABEL:  -> Other name'#10'  (unchecked)'), R.StdOut);
  pR:= R;
end;

procedure SectionD6toD11(pSeq: TT4e3Seq; const pFix: string; const pFirst: TDLProcResult; out pY: string; out pUpd: string);
begin
  var Bin: string:= TPath.Combine(GWork, 'bin');
  TDirectory.CreateDirectory(Bin);
  for var F: string in TDirectory.GetFiles(pFix) do
    TFile.Copy(F, TPath.Combine(Bin, TPath.GetFileName(F)));
  var BinDfm: string:= TPath.Combine(Bin, 'uOrders.dfm');
  var First: Integer:= -1;
  if TFile.Exists(CONVERT_EXE) then
  begin
    TDLProcess.Run(CONVERT_EXE, ['-b', '-i', BinDfm], GWork);
    First:= TFile.ReadAllBytes(BinDfm)[0];
  end;
  var Rb: TDLProcResult:= Dfm([], BinDfm, GX);
  pSeq.Add(((First = $FF) or (First = $54)) and (Rb.ExitCode = 0) and (Rb.StdOut.Replace('DFM_PATH=bin\\', 'DFM_PATH=forms\\') = pFirst.StdOut), 'first byte ' + IntToStr(First) + #10 + Rb.StdOut);  // dl:ok magic-literal@ee3c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Rd: TDLProcResult:= Dfm(['--dataset', 'TBLTOOLS'], GDfm, GX);
  pSeq.Add(Has(Rd, 'total 1 datasets, 0 unresolved; 2 data') and not Has(Rd, 'ORDERS|'), Rd.StdOut);
  Rd:= Dfm(['--dataset', 'nope'], GDfm, GX);
  pSeq.Add((Rd.ExitCode = 1) and Has(Rd, 'no dataset nope'), Rd.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'sel.txt');
  TT4e3.WriteUtf8(Sel, '999'#10);
  var H0: string:= TT4e3.HashOf(GX);
  var A: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', GX, '--dfm', GDfm, '--apply']);
  var B: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', GX, '--dfm', GDfm, '--direction', 'repo-to-dfm', '--apply']);
  var C: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', GX, '--direction', 'dfm-to-repo', '--apply']);
  var D: TDLProcResult:= Dfm(['--select', Sel], GDfm, GX);
  var E: TDLProcResult:= Dfm(['--apply', '--dry-run'], GDfm, GX);
  pSeq.Add((CodesOf([A, B, C, D, E]) = '2,2,2,2,0') and Has(D, 'unknown change id 999') and (H0 = TT4e3.HashOf(GX)), CodesOf([A, B, C, D, E]));
  var R: TDLProcResult:= Dfm(['--apply'], GDfm, GX);
  pSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 18 changes') and (TT4e3.CountLines(R.StdOut, '^replacing ') = 18), R.StdOut);  // dl:ok magic-literal@7841, large-magic-number@7841 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var K: TDLProcResult:= Eng(['repo', 'check', '--repo', GX]);
  pSeq.Add(not Has(K, 'kind-flag-mismatch') and not Has(K, 'calc-') and not Has(K, 'layout-event') and Has(K, 'lookup-incomplete ORDERS.GONE'), K.StdOut);
  var R2: TDLProcResult:= Dfm([], GDfm, GX);
  pSeq.Add(Has(R2, 'direction dfm-to-repo, 5 changes, 4 blocked, 1 unchecked'), R2.StdOut);
  var W: string:= NewRepo('w.dlrepo');
  var Rw: string:= Dfm([], GDfm, W).StdOut;
  var Ins: string:= TRegEx.Match(Rw, '(?m)^\[(\d+)\] insert DL_FIELDS_INFO TOOLS\|NAME:').Groups[1].Value;
  var Ids: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(Rw, '(?m)^\[(\d+)\] update DL_FIELDS_INFO TOOLS\|NAME DISPLAY_LABEL') do
    Ids:= Ids + [M.Groups[1].Value];
  var Joined: string:= Ins;
  for var Id: string in Ids do
    Joined:= Joined + #10 + Id;
  TT4e3.WriteUtf8(Sel, Joined);
  var S1: TDLProcResult:= Dfm(['--select', Sel], GDfm, W);
  TT4e3.WriteUtf8(Sel, Ins + #10 + (if Length(Ids) > 0 then Ids[0] else ''));
  var S2: TDLProcResult:= Dfm(['--select', Sel], GDfm, W);
  pSeq.Add((S1.ExitCode = 1) and Has(S1, 'set the same value') and (S2.ExitCode = 0) and Has(S2, 'applied: 2 changes'), S1.StdOut + #10 + S2.StdOut);
  pY:= NewRepo('y.dlrepo');
  pUpd:= TRegEx.Match(Dfm([], GDfm, pY).StdOut, '(?m)^\[(\d+)\] update DL_FIELDS_INFO TOOLS\|NAME DISPLAY_LABEL').Groups[1].Value;
  TT4e3.WriteUtf8(Sel, pUpd);
  var S3: TDLProcResult:= Dfm(['--select', Sel], GDfm, pY);
  pSeq.Add((S3.ExitCode = 1) and Has(S3, 'does not exist (select its insert too)') and InfoZero(pY), S3.StdOut);
  var Z: string:= NewRepo('z.dlrepo');
  var Ddl: string:= TPath.Combine(GWork, 's.sql');
  TT4e3.WriteUtf8(Ddl, 'CREATE TABLE ORDERS (ID INTEGER NOT NULL, QTY INTEGER, TOTAL DOUBLE PRECISION, CONSTRAINT PK_O PRIMARY KEY (ID));'#10 +
    'CREATE TABLE TOOLS (TOOLNO INTEGER NOT NULL, ID INTEGER, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (TOOLNO));'#10);
  Eng(['repo', 'seed-fb', '--ddl', Ddl, '--repo', Z, '--apply']);
  R:= Dfm([], GDfm, Z);
  pSeq.Add(Has(R, 'ORDERS|TOTAL FIELD_KIND: 1 -> 2'#10'  BLOCKED: TOTAL is a real column of ORDERS'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'ORDERS\|TOTAL CALC_BODY: [^\n]*\n  \(unchecked\)'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'insert DL_FIELDS_INFO ORDERS\|PRICE: [^\n]*\n  BLOCKED: not a column of ORDERS in the repository schema facts'), R.StdOut);
  pSeq.Add(Has(R, 'update DL_FIELDS_INFO ORDERS|QTY DISPLAY_FORMAT:  -> #,##0') and not TT4e3.Rx(R.StdOut, '\] update [^\n]* (FIELD_AS_TYPE|VAR_TYPE|STRING_SIZE)'), R.StdOut);
  pSeq.Add(Has(R, 'lookup key ID is not the primary key of TOOLS (TOOLNO)'), R.StdOut);
end;

procedure SectionD13(pSeq: TT4e3Seq);
begin
  var Fix2: string:= TPath.Combine(GWork, 'forms2');
  TDirectory.CreateDirectory(Fix2);
  TT4e3.WriteUtf8(TPath.Combine(Fix2, 'uOther2.dfm'), 'object dmOther: TdmOther'#13#10'  object tblReason: TTable'#13#10'    TableName = ''Reasons2.db'''#13#10'  end'#13#10'end'#13#10);
  TFile.WriteAllBytes(TPath.Combine(Fix2, 'uJunk.dfm'), [$FF, $0A, $00, $41, $42]);  // dl:ok magic-literal@e31a -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  TFile.WriteAllBytes(TPath.Combine(Fix2, 'uJunk2.dfm'), [$54, $50, $46, $30, $05, $54]);  // dl:ok magic-literal@74de -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the path comes from the area scratch folder or the repo tree the twin is testing, never from outside input
  var Two: string:= '';
  for var L: string in TWO_LINES do
    Two:= Two + L + #13#10;
  TT4e3.WriteUtf8(TPath.Combine(Fix2, 'uTwo.dfm'), Two);
  var W: string:= NewRepo('w2.dlrepo');
  var R: TDLProcResult:= Dfm([], GDfm + '; ' + TPath.Combine(Fix2, 'uTwo.dfm'), W);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'LONGTAB\|REASON: [^\n]*DESTTABLE=REASONS2\n') and TT4e3.Rx(R.StdOut, 'ORDERS\|REASON: [^\n]*DESTTABLE=REASONS\n'),
    'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'warning: lookup datasets: [^\n]*uJunk\.dfm') and TT4e3.Rx(R.StdOut, 'warning: lookup datasets: [^\n]*uJunk2\.dfm'), R.StdOut);
  var Rj: TDLProcResult:= Dfm([], TPath.Combine(Fix2, 'uJunk2.dfm'), W);
  pSeq.Add((Rj.ExitCode = 1) and Has(Rj, 'unreadable binary DFM'), Rj.StdOut);
  pSeq.Add(Has(R, 'LONGTAB|CAPTION DISPLAY_LABEL:  -> It''s "end"') and Has(R, 'qryLong (TFDQuery) -> LONGTAB: 3 data, 0 calc, 2 lookup'), R.StdOut);
  pSeq.Add(Has(R, 'SOURCEKEY=CAPTION; DESTKEY=NO; DESTTABLE=DEST')
    and Has(R, 'LONGTAB|DESTNAME DESTVALUE:  -> FULLNAME'#10'  BLOCKED: FULLNAME is not a column of DEST (computed by the SQL)'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'LONGTAB\|CAPTION DISPLAY_LABEL:  -> Other\n  \(unchecked\)')
    and (TT4e3.CountLines(R.StdOut, '^\[\d+\] insert DL_FIELDS_INFO LONGTAB\|CAPTION') = 1), R.StdOut);
  pSeq.Add(Has(R, 'tblIn (TTable) -> UNRESOLVED (no TableName and no SQL in the DFM (inherited') and not Has(R, '|NEWONE'), R.StdOut);
  pSeq.Add(Has(R, 'tblNone (TTable) -> NONE: 0 data'), R.StdOut);
end;

procedure SectionD15D12(pSeq: TT4e3Seq; const pY, pUpd: string);
begin
  var Sel: string:= TPath.Combine(GWork, 'sel.txt');
  TT4e3.WriteUtf8(Sel, '1'#10 + pUpd);
  var S4: TDLProcResult:= Dfm(['--select', Sel], GDfm, pY);
  pSeq.Add((S4.ExitCode = 1) and InfoZero(pY), S4.StdOut);
  var S5: TDLProcResult:= Dfm(['--select', Sel, '--dry-run'], GDfm, pY);
  pSeq.Add((S5.ExitCode = 0) and Has(S5, 'dry run: nothing written'), S5.StdOut);
  var Bk: string:= TPath.Combine(GWork, 'x.txt');
  Eng(['repo', 'backup', '--repo', GX, '--out', Bk]);
  var Bt: string:= TFile.ReadAllText(Bk, TEncoding.UTF8);
  var Hand: string:= ReplaceGroup1(Bt, '(\[DL_FIELDS_INFO ORDERS\|PRICE\]\r?\n(?:[^\[]*?\n)?DISPLAY_WIDTH=)0', '77');
  Hand:= ReplaceGroup1(Hand, '(\[DL_FIELDS_INFO ORDERS\|QTY\][^\[]*?DISPLAY_FORMAT=)[^\r\n]*', 'HAND');
  pSeq.Add((Hand <> Bt) and Hand.Contains('HAND') and Hand.Contains('=77'));
  TT4e3.WriteUtf8(Bk, Hand);
  var V: string:= TPath.Combine(GWork, 'v.dlrepo');
  Eng(['repo', 'restore', '--repo', V, '--in', Bk]);
  var R: TDLProcResult:= Dfm(['--apply'], GDfm, V);
  Eng(['repo', 'backup', '--repo', V, '--out', TPath.Combine(GWork, 'v.txt')]);
  var Vt: string:= TFile.ReadAllText(TPath.Combine(GWork, 'v.txt'), TEncoding.UTF8);
  pSeq.Add((R.ExitCode = 0) and Vt.Contains('DISPLAY_WIDTH=77'), R.StdOut);
  pSeq.Add(Has(R, 'replacing HAND with #,##0') and Has(R, 'applied: 1 changes') and not Vt.Contains('HAND'), R.StdOut);
  var O: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', pY, '--dfm', GDfm, '--direction', 'dfm-to-repo', '--json']);
  var J: TJSONObject:= TJSONObject.ParseJSONValue(O.StdOut.Trim) as TJSONObject;
  try
    var Ds: TJSONValue:= nil;
    if J <> nil then
      Ds:= J.FindValue('datasets');
    pSeq.Add((J <> nil) and (TT4e3.JsonStr(J, 'totals.datasets') = '6') and (TT4e3.JsonStr(J, 'totals.unresolved') = '0') and (TT4e3.JsonStr(J, 'totals.homes') = '1')  // dl:ok boolean-expression-complexity@41f2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'totals.fields.calc') = '4') and (TT4e3.JsonStr(J, 'changeSet.count') = '23') and (TT4e3.JsonStr(J, 'changeSet.blocked') = '4')
      and (TT4e3.JsonStr(J, 'applied') = '0') and (Ds is TJSONArray) and (TJSONArray(Ds).Count = 6), O.StdOut);  // dl:ok magic-literal@bb50 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  finally
    J.Free;
  end;
end;

procedure SectionGrid(pSeq: TT4e3Seq; const pFix: string);  // dl:ok cyclomatic-complexity@09b8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var G: string:= TPath.Combine(pFix, 'uGrid.dfm');
  var Q: string:= NewRepo('q.dlrepo');
  var R: TDLProcResult:= Dfm([], G, Q);
  pSeq.Add(Has(R, 'ONGETTEXT_BODY=Text := Sender.AsString;; ONSETTEXT_BODY=Sender.AsString := Trim(Text);; ONVALIDATE_BODY=if Sender.AsInteger < 0 then\r\n  Abort;; ONCHANGE_BODY='), R.StdOut);
  pSeq.Add(Has(R, 'ONCHANGE_BODY={{NOTE}}.AsString := ''q'' + DataSetOf(Sender, {{QTY}});'), R.StdOut);
  pSeq.Add(Has(R, 'GRID_DISPLAYTEXT_BODY=if {{QTY}}.IsNull then\r\n  AText := ''-'';') and Has(R, 'GRID_DRAWCELL_BODY=ACanvas.Font.Color := clRed;'), R.StdOut);
  pSeq.Add(Has(R, 'CALC_BODY=if {{QTY}}.IsNull then\r\n  {{TOTAL}}.Clear\r\nelse\r\n  {{TOTAL}}.AsFloat := {{QTY}}.AsInteger * 2;'), R.StdOut);
  pSeq.Add(Has(R, 'uGrid.dfm colDraw.OnCustomDrawCell = colDrawCustomDrawCell: not stored (the column has no field)')
    and Has(R, 'REASONS.CODE OnCustomDrawCell: not stored: the repository has no row for the field (band1.bandCode)')
    and not Has(R, 'a column event is stored for a TcxGridDBTableView only'), R.StdOut);
  pSeq.Add(Has(R, 'ORDERS.GHOST GRID_DISPLAYTEXT_BODY: not stored: the repository has no row for the field (uGrid.dfm colGhost.OnGetDisplayText)')
    and not Has(R, 'DL_FIELDS_INFO ORDERS|GHOST'), R.StdOut);
  pSeq.Add(Has(R, '] insert DL_GRID_COLUMNS frmGrid|view1|colTotal:  -> TABLE_NAME=ORDERS; FIELD_NAME=TOTAL; COLUMN_INDEX=0'#10)
    and Has(R, '] insert DL_GRID_COLUMNS frmGrid|view1|colQty:  -> TABLE_NAME=ORDERS; FIELD_NAME=QTY; COLUMN_INDEX=1'#10)
    and Has(R, '] insert DL_GRID_COLUMNS frmGrid|view1|colDraw:  -> COLUMN_INDEX=2'#10)
    and Has(R, '] insert DL_GRID_COLUMNS frmGrid|view1|colQty2:  -> TABLE_NAME=ORDERS; FIELD_NAME=QTY; COLUMN_INDEX=3'#10), R.StdOut);
  pSeq.Add(Has(R, '] insert DL_GRID_COLUMNS frmGrid|band1|bandCode:  -> TABLE_NAME=REASONS; FIELD_NAME=CODE; COLUMN_INDEX=0'#10), R.StdOut);
  pSeq.Add(Has(R, '] insert DL_GRID_COLUMNS frmGrid|viewJ|jName:  -> TABLE_NAME=TOOLS; FIELD_NAME=NAME; COLUMN_INDEX=0'#10)
    and Has(R, '] insert DL_GRID_COLUMNS frmGrid|viewJ|jDbl:  -> FIELD_NAME=DBL; COLUMN_INDEX=1'#10), R.StdOut);
  pSeq.Add(Has(R, '] insert DL_GRID_COLUMNS frmGrid|viewNone|nOne:  -> FIELD_NAME=ONE; COLUMN_INDEX=0'#10)
    and Has(R, 'uGrid.dfm viewNone: the dataset of its data source dsGone is not found: no table for its columns'), R.StdOut);
  pSeq.Add(Has(R, 'uGrid.dfm card1 (TcxGridDBCardView): column order not read')
    and Has(R, 'uGrid.dfm viewIn: inherited grid view not read (its own properties are in the ancestor''s DFM)')
    and not Has(R, '|card1|') and not Has(R, '|viewIn|'), R.StdOut);
  var Rd: TDLProcResult:= Dfm(['--dataset', 'qryJoin'], G, Q);
  pSeq.Add(Has(Rd, '|viewJ|jName') and not Has(Rd, '|view1|') and not Has(Rd, '|viewNone|'), Rd.StdOut);
  R:= Dfm(['--apply'], G, Q);
  var K: TDLProcResult:= Eng(['repo', 'check', '--repo', Q]);
  pSeq.Add((R.ExitCode = 0) and Has(R, 'applied: ') and not TT4e3.Cs(K.StdOut, 'calc-|event-|ERROR') and Has(K, 'grid-column-unknown-field grid frmGrid.view1.colGhost'),
    R.StdOut + #10 + K.StdOut);
  R:= Dfm([], G, Q);
  pSeq.Add(Has(R, 'direction dfm-to-repo, 0 changes, 0 blocked, 0 unchecked'), R.StdOut);
  var Gt: string:= TFile.ReadAllText(G, TEncoding.UTF8);
  var Blk: string:= TRegEx.Match(Gt, '(?s)      object colTotal: .*?\r\n      end\r\n').Value;
  var BlkJ: string:= TRegEx.Match(Gt, '(?s)      object jDbl: .*?\r\n      end\r\n').Value;
  pSeq.Add((Blk.Length > 0) and (BlkJ.Length > 0));
  var Swapped: string:= Gt.Replace(Blk, '').Replace('      object colDraw: ', Blk + '      object colDraw: ').Replace(BlkJ, '');
  TT4e3.WriteUtf8(G, Swapped);
  R:= Dfm([], G, Q);
  pSeq.Add(Has(R, 'direction dfm-to-repo, 3 changes, 0 blocked, 1 unchecked') and Has(R, '] update DL_GRID_COLUMNS frmGrid|view1|colQty COLUMN_INDEX: 1 -> 0'#10)
    and Has(R, '] update DL_GRID_COLUMNS frmGrid|view1|colTotal COLUMN_INDEX: 0 -> 1'#10)
    and Has(R, '] delete DL_GRID_COLUMNS frmGrid|viewJ|jDbl: FIELD_NAME=DBL; COLUMN_INDEX=1 -> '#10'  (unchecked)'), R.StdOut);
  R:= Dfm(['--apply'], G, Q);
  var R2: TDLProcResult:= Dfm([], G, Q);
  pSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 2 changes') and Has(R2, 'direction dfm-to-repo, 1 changes, 0 blocked, 1 unchecked'), R.StdOut + #10 + R2.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'sel.txt');
  TT4e3.WriteUtf8(Sel, '1');
  R:= Dfm(['--select', Sel], G, Q);
  pSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 1 changes') and Has(Dfm([], G, Q), 'direction dfm-to-repo, 0 changes'), R.StdOut);
  TT4e3.WriteUtf8(G, TFile.ReadAllText(G, TEncoding.UTF8).Replace('object colQty2: TcxGridDBColumn'#13#10,
    'object colQty2: TcxGridDBColumn'#13#10'        Index = 0'#13#10));
  R:= Dfm([], G, Q);
  pSeq.Add(Has(R, 'direction dfm-to-repo, 4 changes, 0 blocked') and Has(R, 'view1|colQty2 COLUMN_INDEX: 3 -> 0'#10) and Has(R, 'view1|colQty COLUMN_INDEX: 0 -> 1'#10)
    and Has(R, 'view1|colTotal COLUMN_INDEX: 1 -> 2'#10) and Has(R, 'view1|colDraw COLUMN_INDEX: 2 -> 3'#10), R.StdOut);
  TT4e3.WriteUtf8(G, TFile.ReadAllText(G, TEncoding.UTF8).Replace('Index = 0', 'Index = 99'));
  R:= Dfm([], G, Q);
  pSeq.Add(Has(R, 'direction dfm-to-repo, 0 changes'), R.StdOut);
  TT4e3.WriteUtf8(G, Swapped);
  Rd:= Dfm(['--dataset', 'tblO'], G, Q);
  pSeq.Add(Has(Rd, 'direction dfm-to-repo, 0 changes'), Rd.StdOut);
  var V2: string:= TPath.Combine(GWork, 'v2.dlrepo');
  Eng(['repo', 'restore', '--repo', V2, '--in', TDLPaths.Repo('tests\fixtures\fieldrepo\golden_v2.txt')]);
  R:= Dfm([], G, V2);
  pSeq.Add((R.ExitCode = 1) and Has(R, 'the repository is schema 2: run repo migrate first'), R.StdOut);
  Eng(['repo', 'backup', '--repo', GX, '--output', TPath.Combine(GWork, 'x2.txt')]);
  var Xt: string:= TFile.ReadAllText(TPath.Combine(GWork, 'x2.txt'), TEncoding.UTF8);
  pSeq.Add((TT4e3.CountLines(Xt, '^ALIGNMENT=') = 1) and TT4e3.Rx(Xt, '(?s)ORDERS\|QTY\][^\[]*ALIGNMENT=2'), Xt);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  try
    if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine exe not found', True) then
      Exit;
    TT4e3.BuildSoft(pSeq, 'build\_build_fieldrepo_dfmread_tests_local.bat', [pWork], 'Error: E\d+');  // dl:ok duplicate-code@d161 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
    var UExe: string:= TPath.Combine(pWork, 'DfmReadTests.exe');
    var Sum: string:= '';
    var Code: Integer:= -1;
    if TFile.Exists(UExe) then
    begin
      var U: TDLProcResult:= TT4e3.RunExe(UExe, [], pWork);
      Code:= U.ExitCode;
      Sum:= TT4e3.LastLine(U.StdOut, '^Summary: ');
    end;
    pSeq.Add((Code = 0) and TT4e3.Rx(Sum, 'pass=[1-9]\d* fail=0$'), 'exit=' + IntToStr(Code) + ' ' + Sum);
    var Fix: string:= TPath.Combine(pWork, 'forms');
    TDirectory.CreateDirectory(Fix);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\fieldrepo\dfmread')) do
      TFile.Copy(F, TPath.Combine(Fix, TPath.GetFileName(F)));
    GDfm:= TPath.Combine(Fix, 'uOrders.dfm');
    GX:= NewRepo('x.dlrepo');
    var First: TDLProcResult;
    SectionD1(pSeq, Fix, First);
    var Y: string;
    var Upd: string;
    SectionD6toD11(pSeq, Fix, First, Y, Upd);
    SectionD13(pSeq);
    SectionD15D12(pSeq, Y, Upd);
    SectionGrid(pSeq, Fix);
  except
    on E: Exception do
      pSeq.Add(False, 'ABORT: ' + E.Message, True);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3fieldrepodfmread');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoDfmreadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoDfmreadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoDfmreadTest.T4e3FieldrepoDfmreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoDfmreadCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoDfmreadTest);

end.