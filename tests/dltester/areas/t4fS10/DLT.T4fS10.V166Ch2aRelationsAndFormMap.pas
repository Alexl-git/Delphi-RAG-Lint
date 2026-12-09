unit DLT.T4fS10.V166Ch2aRelationsAndFormMap;

/// <summary>Twin of run_v166_CH2a_relations_and_form_map.ps1 (lane CH2a, 1.66): `ask table-relations` and `ask form-data-map` over the fixture tests\fixtures\v166\CH2a (ch2a_schema.sql: 6 related tables + AUDITLOG; FDMData data module; FDMForm form). Each project copy has its index in _D-RAG, a field repository built by repo init + seed-fb + read-dfm and a drag-lint-project.json naming it. table-relations: edge sets of table_relations.csv, meta counts, dot edges, depth, form seeds, cap, unknown target, missing repository, a schema variant without the FK. form-data-map: node and edge sets of form_data_map.csv, cycle edges drawn red, external data sources resolved, a variant without the cycle, cap, unknown form.</summary>
/// <remarks>Twin of run_v166_CH2a_relations_and_form_map.ps1. 31 checks of the GREEN arm, 1:1 with the runner, plus the runner's -ExpectRed arm (two checks that the BASE engine refuses both questions as unknown) which runs only when the environment variable DLT_T4FS10_CH2A_EXPECT_RED is 1 (the runner's -ExpectRed switch; every GREEN check then passes as SKIP-ARM, as the runner never runs them in that mode). Every engine call is a spawned process (merged output, exit code); 'ask'sk needs Graphviz: when DRAGLINT_DOT is unset it is pointed at the machine's Graphviz install for the run and restored (the private engine has no manifest naming dot); artefacts are read from the newest file under each --out-root. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_CH2a_relations_and_form_map.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V166Ch2aRelationsAndFormMapTest = class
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
    procedure T1S10Ch2aCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  ExpectRedVar = 'DLT_T4FS10_CH2A_EXPECT_RED';
  DotVar = 'DRAGLINT_DOT';
  GraphvizDot = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@062c -- REVIEWED 2026-12-09 DTEST4F: the runner's own real-project list / the machine Graphviz install; read-only, never written
  IdRed1 = 'RED table-relations refused as unknown question';
  IdRed2 = 'RED form-data-map refused as unknown question';
  IdT1a = 'T1 table-relations project exits 0';
  IdT1b = 'T1 edge set equals the pinned schema relations';
  IdT1c = 'T1 meta Tables=6 ForeignKeys=4 Lookups=1 Hidden=0';
  IdT1d = 'T1 dot: AUDITLOG (no relation) is not on the page';
  IdT1e = 'T1 dot: the lookup edge is dotted and labelled with its field';
  IdT1f = 'T1 dot: an FK edge names its constraint';
  IdPcT1 = 'PC-T1 the edge comparer rejects the set with one edge turned round';
  IdT2 = 'T2 ORDERS depth 1: seed ORDERS, neighbours CUSTOMERS ORDER_LINES STATUSES';
  IdT3 = 'T3 orders (any case) --depth 2 adds PRODUCTS, not PRODGROUPS';
  IdT4a = 'T4 form TFDMForm: seed CUSTOMERS (qryPick), neighbour ORDERS';
  IdT4b = 'T4 meta FormDatasets=1 DatasetsWithoutTable=1, every row clickable';
  IdT4c = 'T4 dot: qryPick is linked to its table node';
  IdPcT2 = 'PC-T2 --cap 2: Hidden=4, the csv keeps all 5 edges';
  IdPcT4 = 'PC-T4 an unknown target is refused';
  IdPcT3 = 'PC-T3 without a configured repository the question is refused';
  IdPcT5 = 'PC-T5 schema without FK_ORD_CUST: ForeignKeys=3';
  IdF1a = 'F1 form-data-map FDMData exits 0';
  IdF1b = 'F1 node set pinned';
  IdF1c = 'F1 edge set pinned';
  IdF1d = 'F1 meta Datasets=5 DataSources=4 MasterDetail=3 Lookups=1 Cycles=1 CycleEdges=4 Controls=0';
  IdF1e = 'F1 dot: exactly 4 edges drawn red (the cycle)';
  IdF1f = 'F1 every drawn row is clickable';
  IdPcF1 = 'PC-F1 the edge comparer rejects the set with the lookup edge moved';
  IdF2a = 'F2 TFDMForm node set pinned';
  IdF2b = 'F2 TFDMForm edge set pinned';
  IdF2c = 'F2 meta Controls=4 External=2 Lookups=1 Cycles=0';
  IdF2d = 'F2 external FDMData.dsOrders resolved to qryOrders in its data module';
  IdF2e = 'F2 the grid view row counts its 2 bound columns';
  IdPcF2 = 'PC-F2 variant without qryCycleB.MasterSource: Cycles=0 CycleEdges=0 MasterDetail=2';
  IdPcF3 = 'PC-F3 --cap 1: Hidden=3, the csv keeps all 4 controls';
  IdPcF4 = 'PC-F4 an unknown form is refused';
  Unset = -1000;

type
  /// <summary>One engine call: exit code and merged output.</summary>
  TRun = record
    Code: Integer;
    Text: string;
  end;

  /// <summary>A fixture setup step failed (index, repo init, seed-fb, read-dfm or a variant edit).</summary>
  EC2Setup = class(Exception);

  /// <summary>One CSV record keyed by the header names.</summary>
  TCsvRow = TDictionary<string, string>;

var
  GEng: string;
  GFx: TC4Fx;

function Engine(const pArgs: array of string): TRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, pArgs, GFx.Work);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both;
end;

function DocText(pDoc: TJSONValue): string;
begin
  Result:= if pDoc = nil then '(no meta.json)' else pDoc.ToJSON;
end;

function Rx(const pText, pPat: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPat, [roIgnoreCase]);
end;

procedure EditFile(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  if not T.Contains(pFrom) then raise EC2Setup.CreateFmt('variant edit: ''%s'' not in %s', [pFrom, pPath]);
  TFile.WriteAllText(pPath, T.Replace(pFrom, pTo), TEncoding.ASCII);
end;

{ A copy of the fixture with its index in _D-RAG and a repository the project json names; pEdit changes the copy. Returns the DB path. }
function NewProject(const pName: string; pEditKind: Integer; pWithRepo: Boolean): string;  // dl:ok boolean-flag-parameter@caa8 -- REVIEWED 2026-12-09 DTEST4F: private helper of one twin; both callers name the switch
begin
  var D: string:= GFx.P(pName);
  TDirectory.CreateDirectory(D + '\_D-RAG');
  GFx.CopyFixture('tests\fixtures\v166\CH2a', pName);
  case pEditKind of
    1: EditFile(D + '\ch2a_schema.sql', ','#13#10'  CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUSTID) REFERENCES CUSTOMERS (CUSTID));', ');');  // dl:ok case-magic-numbers@2eba -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
    2: EditFile(D + '\FDMData.dfm', '    MasterSource = dsCycleA'#13#10, '');  // dl:ok case-magic-numbers@213e -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
  end;
  Result:= TT4fDb.Guard(D + '\_D-RAG\' + pName + '.sqlite');
  var R: TRun:= Engine(['index', D, '--db', Result]);
  if R.Code <> 0 then raise EC2Setup.Create('index failed: ' + R.Text);
  if pWithRepo then
  begin
    var Rp: string:= D + '\' + pName + '.dlrepo';
    Engine(['repo', 'init', '--repo', Rp]);
    var S: TRun:= Engine(['repo', 'seed-fb', '--ddl', D + '\ch2a_schema.sql', '--repo', Rp, '--apply']);
    if S.Code <> 0 then raise EC2Setup.Create('seed-fb failed: ' + S.Text);
    S:= Engine(['repo', 'read-dfm', '--dfm', D + '\FDMData.dfm', '--direction', 'dfm-to-repo', '--repo', Rp, '--apply']);
    if S.Code <> 0 then raise EC2Setup.Create('read-dfm failed: ' + S.Text);
    TFile.WriteAllText(D + '\_D-RAG\drag-lint-project.json', '{ "fieldRepository": "' + pName + '.dlrepo" }', TEncoding.ASCII);
  end;
end;

function Ask(const pQ, pDb, pOut, pTarget: string; const pExtra: array of string): TRun;
begin
  var A: TArray<string>:= ['ask', pQ, '--target', pTarget, '--db', pDb, '--plain', '--out-root', pOut];
  var N: Integer:= Length(A);
  SetLength(A, N + Length(pExtra));
  for var I: Integer:= 0 to High(pExtra) do A[N + I]:= pExtra[I];
  Result:= Engine(A);
end;

{ The newest file (by write time, last wins on a tie) under pOut matching pFilter; '' when none. }
function Newest(const pOut, pFilter: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pOut, pFilter, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTimeUtc(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

{ The emitter object of the newest meta.json (nil when none); the caller frees the returned document owner via pDoc. }
function MetaOf(const pOut: string; out pDoc: TJSONValue): TJSONObject;
begin
  Result:= nil;
  pDoc:= nil;
  var M: string:= Newest(pOut, 'meta.json');
  if M = '' then Exit;
  pDoc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
  if (pDoc is TJSONObject) and (TJSONObject(pDoc).GetValue('emitter') is TJSONObject) then
    Result:= TJSONObject(TJSONObject(pDoc).GetValue('emitter'));
end;

{ An integer field of an emitter object (Unset when absent). }
function IntOf(pE: TJSONObject; const pKey: string): Integer;
begin
  Result:= Unset;
  if (pE <> nil) and (pE.GetValue(pKey) <> nil) then Result:= StrToIntDef(pE.GetValue(pKey).Value, Unset);
end;

function ClickableOf(pE: TJSONObject): Boolean;
begin
  Result:= (pE <> nil) and (pE.GetValue('AllClickable') is TJSONBool) and TJSONBool(pE.GetValue('AllClickable')).AsBoolean;
end;

function DotOf(const pOut: string): string;
begin
  var F: string:= Newest(pOut, '*.dot');
  Result:= if F <> '' then TFile.ReadAllText(F) else '';
end;

{ Parses RFC 4180 CSV text into rows keyed by the header line. }
function ParseCsv(const pText: string): TObjectList<TCsvRow>;
begin
  Result:= TObjectList<TCsvRow>.Create;
  var Recs: TList<TArray<string>>:= TList<TArray<string>>.Create;
  try
    var Fields: TList<string>:= TList<string>.Create;
    var Cur: string:= '';
    var InQ: Boolean:= False;
    var I: Integer:= 1;
    try
      while I <= Length(pText) do
      begin
        var C: Char:= pText[I];
        if InQ then
        begin
          if C = '"' then
          begin
            if (I < Length(pText)) and (pText[I + 1] = '"') then
            begin
              Cur:= Cur + '"';  // dl:ok concat-in-loop@0e60 -- REVIEWED 2026-12-09 DTEST4F: short fixture strings built once per run in test code
              Inc(I);
            end
            else InQ:= False;
          end
          else Cur:= Cur + C;  // dl:ok concat-in-loop@1c86 -- REVIEWED 2026-12-09 DTEST4F: short fixture strings built once per run in test code
        end
        else if C = '"' then InQ:= True
        else if C = ',' then
        begin
          Fields.Add(Cur);
          Cur:= '';
        end
        else if C = #10 then
        begin
          Fields.Add(Cur);
          Cur:= '';
          Recs.Add(Fields.ToArray);
          Fields.Clear;
        end
        else if C <> #13 then Cur:= Cur + C;  // dl:ok concat-in-loop@d922 -- REVIEWED 2026-12-09 DTEST4F: short fixture strings built once per run in test code
        Inc(I);
      end;
      if (Cur <> '') or (Fields.Count > 0) then
      begin
        Fields.Add(Cur);
        Recs.Add(Fields.ToArray);
      end;
    finally
      Fields.Free;
    end;
    for var R: Integer:= 1 to Recs.Count - 1 do
    begin
      var Row: TCsvRow:= TCsvRow.Create;
      for var K: Integer:= 0 to High(Recs[0]) do
        if K <= High(Recs[R]) then Row.AddOrSetValue(Recs[0][K], Recs[R][K]);
      Result.Add(Row);
    end;
  finally
    Recs.Free;
  end;
end;

function Field(pRow: TCsvRow; const pKey: string): string;
begin
  if not pRow.TryGetValue(pKey, Result) then Result:= '';
end;

function SortedLines(const pItems: TArray<string>): TArray<string>;
begin
  Result:= Copy(pItems);
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

{ The sorted "kind:name" (nodes and tables) or "kind:name>target" (edges) keys of the rows of pRowKind in the newest csv. }
function ReadKeys(const pOut, pCsv, pRowKind: string): TArray<string>;
begin
  Result:= nil;
  var F: string:= Newest(pOut, pCsv);
  if F = '' then Exit;
  var Rows: TObjectList<TCsvRow>:= ParseCsv(TFile.ReadAllText(F));
  try
    for var Row: TCsvRow in Rows do
      if SameText(Field(Row, 'row'), pRowKind) then
      begin
        var Key: string:= Field(Row, 'kind') + ':' + Field(Row, 'name');
        if pRowKind = 'edge' then Key:= Key + '>' + Field(Row, 'target');
        Result:= Result + [Key];
      end;
  finally
    Rows.Free;
  end;
  Result:= SortedLines(Result);
end;

function Same(const pGot, pExp: TArray<string>): Boolean;
begin
  Result:= SameText(string.Join('|', pGot), string.Join('|', SortedLines(pExp)));
end;

function Without(const pItems: TArray<string>; const pDrop, pAdd: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pItems do
    if not SameText(S, pDrop) then Result:= Result + [S];
  Result:= Result + [pAdd];
end;

{ The csv row of kind pRowKind named pName in the newest csv (nil when none); the caller frees pRows. }
function CsvRowNamed(const pOut, pCsv, pRowKind, pName: string; out pRows: TObjectList<TCsvRow>): TCsvRow;
begin
  Result:= nil;
  pRows:= ParseCsv(TFile.ReadAllText(Newest(pOut, pCsv)));
  for var Row: TCsvRow in pRows do
    if SameText(Field(Row, 'row'), pRowKind) and SameText(Field(Row, 'name'), pName) then Exit(Row);
end;

function CountOf(const pItems: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var S: string in pItems do
    if S.StartsWith(pPrefix, True) then Inc(Result);
end;

function Dump(const pItems: TArray<string>): string;
begin
  Result:= string.Join(' ', pItems);
end;

procedure RunGreen(pRec: TC4Rec);  // dl:ok cyclomatic-complexity@f37d -- REVIEWED 2026-12-09 DTEST4F: one script transcribed check for check from the runner; each check id maps to one Rec.Add in run order
const
  WantT1: array[0..4] of string = ('fk:ORDERS>CUSTOMERS', 'fk:ORDER_LINES>ORDERS', 'fk:ORDER_LINES>PRODUCTS', 'fk:PRODUCTS>PRODGROUPS', 'lookup:ORDERS>STATUSES');
begin
  var Db: string:= NewProject('fx', 0, True);
  var Want: TArray<string>:= [];
  for var W: string in WantT1 do Want:= Want + [W];
  var Doc: TJSONValue;

  // ---- table-relations
  var O: string:= GFx.P('t1');
  var R: TRun:= Ask('table-relations', Db, O, 'project', []);
  pRec.Add(IdT1a, R.Code = 0, R.Text);
  var GotT1: TArray<string>:= ReadKeys(O, 'table_relations.csv', 'edge');
  pRec.Add(IdT1b, Same(GotT1, Want), Dump(GotT1));
  var E: TJSONObject:= MetaOf(O, Doc);
  try
    pRec.Add(IdT1c, (E <> nil) and (IntOf(E, 'Tables') = 6) and (IntOf(E, 'ForeignKeys') = 4) and (IntOf(E, 'Lookups') = 1) and (IntOf(E, 'Hidden') = 0), 'meta ' + DocText(Doc));  // dl:ok magic-literal@4a03 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  finally
    Doc.Free;
  end;
  var Dot: string:= DotOf(O);
  pRec.Add(IdT1d, (Dot <> '') and not Rx(Dot, 'AUDITLOG'));
  pRec.Add(IdT1e, Rx(Dot, '"ORDERS" -> "STATUSES" \[[^\]]*style=dotted[^\]]*STATUSNAME'));
  pRec.Add(IdT1f, Rx(Dot, '"ORDERS" -> "CUSTOMERS" \[[^\]]*FK_ORD_CUST'));
  pRec.Add(IdPcT1, not Same(GotT1, Without(Want, 'fk:ORDERS>CUSTOMERS', 'fk:CUSTOMERS>ORDERS')));

  O:= GFx.P('t2');
  R:= Ask('table-relations', Db, O, 'ORDERS', []);
  var Tt: TArray<string>:= ReadKeys(O, 'table_relations.csv', 'table');
  pRec.Add(IdT2, (R.Code = 0) and Same(Tt, ['seed:ORDERS', 'neighbour:CUSTOMERS', 'neighbour:ORDER_LINES', 'neighbour:STATUSES']), Dump(Tt) + ' ' + R.Text);
  O:= GFx.P('t3');
  R:= Ask('table-relations', Db, O, 'orders', ['--depth', '2']);
  Tt:= ReadKeys(O, 'table_relations.csv', 'table');
  pRec.Add(IdT3, (R.Code = 0) and Same(Tt, ['seed:ORDERS', 'neighbour:CUSTOMERS', 'neighbour:ORDER_LINES', 'neighbour:STATUSES', 'neighbour:PRODUCTS']), Dump(Tt) + ' ' + R.Text);

  O:= GFx.P('t4');
  R:= Ask('table-relations', Db, O, 'TFDMForm', []);
  Tt:= ReadKeys(O, 'table_relations.csv', 'table');
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdT4a, (R.Code = 0) and Same(Tt, ['seed:CUSTOMERS', 'neighbour:ORDERS']), Dump(Tt) + ' ' + R.Text);
    pRec.Add(IdT4b, (E <> nil) and (IntOf(E, 'FormDatasets') = 1) and (IntOf(E, 'DatasetsWithoutTable') = 1) and ClickableOf(E));
  finally
    Doc.Free;
  end;
  pRec.Add(IdT4c, Rx(DotOf(O), '-> "CUSTOMERS" \[[^\]]*style=dashed'));

  O:= GFx.P('t5');
  R:= Ask('table-relations', Db, O, 'project', ['--cap', '2']);
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdPcT2, (R.Code = 0) and (IntOf(E, 'Hidden') = 4) and (Length(ReadKeys(O, 'table_relations.csv', 'edge')) = 5));  // dl:ok magic-literal@bb8f -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  finally
    Doc.Free;
  end;
  R:= Ask('table-relations', Db, GFx.P('t6'), 'NOSUCHTHING', []);
  pRec.Add(IdPcT4, (R.Code <> 0) and Rx(R.Text, 'NOSUCHTHING'), R.Text);
  var DbNoRepo: string:= NewProject('norepo', 0, False);
  R:= Ask('table-relations', DbNoRepo, GFx.P('t7'), 'project', []);
  pRec.Add(IdPcT3, (R.Code <> 0) and Rx(R.Text, 'field repository'), R.Text);
  var DbV: string:= NewProject('nofk', 1, True);
  O:= GFx.P('t8');
  Ask('table-relations', DbV, O, 'project', []);
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdPcT5, (E <> nil) and (IntOf(E, 'ForeignKeys') = 3));  // dl:ok magic-literal@9128 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  finally
    Doc.Free;
  end;

  // ---- form-data-map
  var WantF1n: TArray<string>:= ['dataset:qryOrders', 'dataset:tblLines', 'dataset:tblStatuses', 'dataset:qryCycleA', 'dataset:qryCycleB',
    'datasource:dsOrders', 'datasource:dsLines', 'datasource:dsCycleA', 'datasource:dsCycleB'];
  var WantF1e: TArray<string>:= ['dataset:dsOrders>qryOrders', 'dataset:dsLines>tblLines', 'dataset:dsCycleA>qryCycleA', 'dataset:dsCycleB>qryCycleB',
    'master:tblLines>dsOrders', 'master:qryCycleA>dsCycleB', 'master:qryCycleB>dsCycleA', 'lookup:qryOrders>tblStatuses'];
  O:= GFx.P('f1');
  R:= Ask('form-data-map', Db, O, 'FDMData', []);
  pRec.Add(IdF1a, R.Code = 0, R.Text);
  var N: TArray<string>:= ReadKeys(O, 'form_data_map.csv', 'node');
  var G: TArray<string>:= ReadKeys(O, 'form_data_map.csv', 'edge');
  pRec.Add(IdF1b, Same(N, WantF1n), Dump(N));
  pRec.Add(IdF1c, Same(G, WantF1e), Dump(G));
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdF1d, (E <> nil) and (IntOf(E, 'Datasets') = 5) and (IntOf(E, 'DataSources') = 4) and (IntOf(E, 'MasterDetail') = 3) and (IntOf(E, 'Lookups') = 1) and  // dl:ok boolean-expression-complexity@bd53, magic-literal@bd53 -- REVIEWED 2026-12-09 DTEST4F: one runner Check condition transcribed 1:1; REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
      (IntOf(E, 'Cycles') = 1) and (IntOf(E, 'CycleEdges') = 4) and (IntOf(E, 'Controls') = 0), 'meta ' + DocText(Doc));  // dl:ok magic-literal@4b7d -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
    pRec.Add(IdF1f, ClickableOf(E));
  finally
    Doc.Free;
  end;
  Dot:= DotOf(O);
  pRec.Add(IdF1e, TRegEx.Matches(Dot, 'color="#B42318", penwidth=2.4', [roIgnoreCase]).Count = 4, Dot);  // dl:ok magic-literal@3564 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  pRec.Add(IdPcF1, not Same(G, Without(WantF1e, 'lookup:qryOrders>tblStatuses', 'lookup:qryOrders>tblLines')));

  var WantF2n: TArray<string>:= ['dataset:mtLocal', 'dataset:qryPick', 'datasource:dsLocal', 'datasource:dsPick', 'control:edtStatus', 'control:grdLines',
    'control:grdLocalView', 'control:cboCust', 'external:FDMData.dsOrders', 'external:FDMData.dsLines'];
  var WantF2e: TArray<string>:= ['dataset:dsLocal>mtLocal', 'dataset:dsPick>qryPick', 'bind:edtStatus>FDMData.dsOrders', 'bind:grdLines>FDMData.dsLines',
    'bind:grdLocalView>dsLocal', 'bind:cboCust>dsLocal', 'list:cboCust>dsPick'];
  O:= GFx.P('f2');
  R:= Ask('form-data-map', Db, O, 'TFDMForm', []);
  N:= ReadKeys(O, 'form_data_map.csv', 'node');
  G:= ReadKeys(O, 'form_data_map.csv', 'edge');
  pRec.Add(IdF2a, (R.Code = 0) and Same(N, WantF2n), Dump(N) + ' ' + R.Text);
  pRec.Add(IdF2b, Same(G, WantF2e), Dump(G));
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdF2c, (E <> nil) and (IntOf(E, 'Controls') = 4) and (IntOf(E, 'External') = 2) and (IntOf(E, 'Lookups') = 1) and (IntOf(E, 'Cycles') = 0), 'meta ' + DocText(Doc));  // dl:ok magic-literal@6add -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  finally
    Doc.Free;
  end;
  var Rows: TObjectList<TCsvRow>;
  var Ext: TCsvRow:= CsvRowNamed(O, 'form_data_map.csv', 'node', 'FDMData.dsOrders', Rows);
  try
    pRec.Add(IdF2d, (Ext <> nil) and Rx(Field(Ext, 'detail'), 'qryOrders'));
  finally
    Rows.Free;
  end;
  var View: TCsvRow:= CsvRowNamed(O, 'form_data_map.csv', 'node', 'grdLocalView', Rows);
  try
    pRec.Add(IdF2e, (View <> nil) and Rx(Field(View, 'detail'), '2 column'));
  finally
    Rows.Free;
  end;

  var DbC: string:= NewProject('nocycle', 2, True);
  O:= GFx.P('f3');
  Ask('form-data-map', DbC, O, 'FDMData', []);
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdPcF2, (E <> nil) and (IntOf(E, 'Cycles') = 0) and (IntOf(E, 'CycleEdges') = 0) and (IntOf(E, 'MasterDetail') = 2), 'meta ' + DocText(Doc));
  finally
    Doc.Free;
  end;
  O:= GFx.P('f4');
  R:= Ask('form-data-map', Db, O, 'FDMForm', ['--cap', '1']);
  E:= MetaOf(O, Doc);
  try
    pRec.Add(IdPcF3, (R.Code = 0) and (IntOf(E, 'Hidden') = 3) and (CountOf(ReadKeys(O, 'form_data_map.csv', 'node'), 'control:') = 4));  // dl:ok magic-literal@753f -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  finally
    Doc.Free;
  end;
  R:= Ask('form-data-map', Db, GFx.P('f5'), 'NoSuchForm', []);
  pRec.Add(IdPcF4, (R.Code <> 0) and Rx(R.Text, 'NoSuchForm'), R.Text);
end;

procedure RunExpectRed(pRec: TC4Rec);
begin
  var Db: string:= NewProject('fx', 0, True);
  var R: TRun:= Ask('table-relations', Db, GFx.P('red1'), 'project', []);
  pRec.Add(IdRed1, (R.Code <> 0) and Rx(R.Text, 'unknown question'), 'exit=' + IntToStr(R.Code) + ' ' + R.Text);
  R:= Ask('form-data-map', Db, GFx.P('red2'), 'FDMData', []);
  pRec.Add(IdRed2, (R.Code <> 0) and Rx(R.Text, 'unknown question'), 'exit=' + IntToStr(R.Code) + ' ' + R.Text);
end;

function ExpectRed: Boolean;
begin
  Result:= GetEnvironmentVariable(ExpectRedVar) = '1';
end;

procedure TDLT4fS10V166Ch2aRelationsAndFormMapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GFx:= TC4Fx.Create('t4fS10-ch2a');
  try
    GEng:= TT3.Exe;
    var SavedDot: string:= GetEnvironmentVariable(DotVar);
    if (SavedDot = '') and TFile.Exists(GraphvizDot) then SetEnvironmentVariable(DotVar, GraphvizDot);
    try
      if ExpectRed then RunExpectRed(FRec) else RunGreen(FRec);
    finally
      if SavedDot = '' then SetEnvironmentVariable(DotVar, nil);
    end;
  finally
    FreeAndNil(GFx);
  end;
end;

procedure TDLT4fS10V166Ch2aRelationsAndFormMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V166Ch2aRelationsAndFormMapTest.T1S10Ch2aCheck(const pId: string);
begin
  var IsRedId: Boolean:= (pId = IdRed1) or (pId = IdRed2);
  if IsRedId and not ExpectRed then
  begin
    Assert.Pass('SKIP-ARM ' + pId + ': the runner''s -ExpectRed arm (base engine); set ' + ExpectRedVar + '=1 to run it');
    Exit;
  end;
  if (not IsRedId) and ExpectRed then
  begin
    Assert.Pass('SKIP-ARM ' + pId + ': the runner''s -ExpectRed mode never runs the GREEN checks');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10Ch2aCheck', [IdRed1, IdRed2, IdT1a, IdT1b, IdT1c, IdT1d, IdT1e, IdT1f, IdPcT1, IdT2, IdT3, IdT4a, IdT4b, IdT4c, IdPcT2, IdPcT4, IdPcT3, IdPcT5,
    IdF1a, IdF1b, IdF1c, IdF1d, IdF1e, IdF1f, IdPcF1, IdF2a, IdF2b, IdF2c, IdF2d, IdF2e, IdPcF2, IdPcF3, IdPcF4]);
  TDUnitX.RegisterTestFixture(TDLT4fS10V166Ch2aRelationsAndFormMapTest);

end.
