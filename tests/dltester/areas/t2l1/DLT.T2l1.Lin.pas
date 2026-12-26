unit DLT.T2l1.Lin;

/// <summary>Twins of the 1.56 lineage runners run_v156_LIN2 and LIN3: `repo read-dfm --db` marks derived fields and proposes their inputs as UNCHECKED rows (dry run, apply, select, fixpoint, stale / missing index), write-dfm blocks a derived row, and the LIN-3 follow-ups (derived guard in read-dfm --json, planned relations, quiet lineage line, forward slashes).</summary>
/// <remarks>Same expectations as the runners; the runner output is stdout and stderr merged (here: stdout followed by stderr). Repositories are scratch files of the twin's own folder; nothing outside it is written. Category t2l1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_LIN2.ps1 twin: read-dfm lineage marking of derived fields, inputs, apply, fixpoint, write-dfm guard, stale and missing index.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Lin2Test = class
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
    procedure L1Lin2Check(const pId: string);
  end;

  /// <summary>run_v156_LIN3.ps1 twin: derived guard, planned relations, quiet lineage line, forward-slash --dfm.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Lin3Test = class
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
    procedure L1Lin3Check(const pId: string);
  end;

  /// <summary>run_v156_GCR3.ps1 twin: read-dfm follows a DCC_UnitSearchPath folder and an ancestor in another folder, and write-dfm leaves a derived field alone.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Gcr3Test = class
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
    procedure L1Gcr3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

type
  /// <summary>Merged output and exit code of one engine call.</summary>
  TLinRes = record
    Out: string;
    Code: Integer;
  end;

const
  Lin2DerivedIds = 4;
  Lin3RelationIds = 3;
  BackupWindow = 1600;
  BackupTail = 1200;
  LineageStaleFields = 6;

/// <summary>Runs the engine and merges stdout and stderr, like the runner's 2&gt;&amp;1.</summary>
function Run(pFx: TC4Fx; const pArgs: array of string): TLinRes;
begin
  var R: TDLRunResult:= TTwinKit.Eng(pFx, pArgs);
  Result.Out:= R.Both;
  Result.Code:= R.ExitCode;
end;

/// <summary>Whether every flag is true.</summary>
function AllOf(const pFlags: array of Boolean): Boolean;
begin
  Result:= True;
  for var F: Boolean in pFlags do
    Result:= Result and F;
end;

/// <summary>Whether the text matches the pattern.</summary>
function Has(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

/// <summary>Creates a repository and seeds it from a DDL file.</summary>
function NewRepo(pFx: TC4Fx; const pPath, pDdl: string): TLinRes;
begin
  Run(pFx, ['repo', 'init', '--repo', pPath]);
  Result:= Run(pFx, ['repo', 'seed-fb', '--ddl', pDdl, '--repo', pPath, '--apply']);
end;

/// <summary>`repo read-dfm` in the dfm-to-repo direction with extra arguments.</summary>
function ReadDfm(pFx: TC4Fx; const pRepo, pDfm: string; const pMore: array of string): TLinRes;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Run(pFx, A);
end;

/// <summary>MD5 of a file, or empty when it does not exist.</summary>
function FileHash(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then THashMD5.GetHashStringFromFile(pPath) else '');
end;

/// <summary>Name=hash of every file of a folder, sorted by name.</summary>
function TreeHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + FileHash(F) + ';';
end;

/// <summary>All the captures of group 1 of a pattern, in order.</summary>
function Ids(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, pPattern) do
    Result:= Result + [M.Groups[1].Value];
end;

/// <summary>Writes the ids one per line to a file, the --select input.</summary>
procedure WriteIds(const pPath: string; const pIds: TArray<string>);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pIds) + #13#10, TEncoding.ASCII);
end;

/// <summary>Text of a `repo backup` of a repository.</summary>
function BackupText(pFx: TC4Fx; const pRepo, pOut: string): string;
begin
  Run(pFx, ['repo', 'backup', '--repo', pRepo, '--out', pOut]);
  Result:= (if TFile.Exists(pOut) then TFile.ReadAllText(pOut) else '');
end;

/// <summary>The parsed object that starts at the first brace of a text; nil when there is none.</summary>
function ParseFromBrace(const pText: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf('{');
  Result:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pText.Substring(B)));
end;

/// <summary>The change rows of a change-set answer whose target equals the text.</summary>
function ChangesOf(pJ: TJSONValue; const pTarget: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('changeSet.changes'));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if C4Str(E, 'target') = pTarget then
        Result:= Result + [E];
end;

/// <summary>The first value of a property of that name anywhere in a JSON tree (the runner's FindProp); nil when there is none.</summary>
function FindProp(pJ: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pJ is TJSONObject then
    for var P: TJSONPair in TJSONObject(pJ) do
    begin
      if P.JsonString.Value = pName then
        Exit(P.JsonValue);
      Result:= FindProp(P.JsonValue, pName);
      if Result <> nil then
        Exit;
    end
  else if pJ is TJSONArray then
    for var E: TJSONValue in TJSONArray(pJ) do
    begin
      Result:= FindProp(E, pName);
      if Result <> nil then
        Exit;
    end;
end;

procedure TDLT2l1Lin2Test.SetupFixture;  // dl:ok cyclomatic-complexity@5c4e -- REVIEWED 2026-12-04 DTEST2l: one linear script twin of run_v156_LIN2 (27 one-line checks, no branching logic); splitting it would break the runner-to-twin line mapping
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2llin2');
  try
    Fx.CopyFixture('tests\fixtures\v156\LIN2', 'fx');
    var Ddl: string:= Fx.P('fx\lin2_schema.sql');
    var Db: string:= Fx.P('idx.sqlite');
    var Ix: TLinRes:= Run(Fx, ['index', Fx.P('fx'), '--db', Db]);
    FRec.Add('S0', (Ix.Code = 0) and TFile.Exists(Db), Ix.Out);
    var X: string:= Fx.P('x.dlrepo');
    var S: TLinRes:= NewRepo(Fx, X, Ddl);
    FRec.Add('S1', S.Code = 0, S.Out);
    var Dfm: string:= Fx.P('fx\uLin2.dfm');
    var WithDb: TArray<string>:= ['--db', Db];
    var H0: string:= FileHash(X);
    var Src0: string:= TreeHash(Fx.P('fx'));

    // N: no index
    var N: TLinRes:= ReadDfm(Fx, X, Dfm, []);
    FRec.Add('N1', (N.Code = 0) and Has(N.Out, '(?m)^warning: lineage: skipped \(no index\)\r?$') and not Has(N.Out, 'derived\('), N.Out);

    // A: dry run
    var A: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb);
    var O: string:= A.Out;
    FRec.Add('A0', A.Code = 0, 'exit=' + IntToStr(A.Code) + #10 + O);
    FRec.Add('A1', Has(O, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|TOTAL:  -> derived\(direct\); inputs \{\{QTY\}\}, \{\{PRICE\}\}, \{\{CUSTOMERS\.DISCOUNT\}\}\r?\n  \(unchecked\)'), O);
    FRec.Add('A2', Has(O, '(?m)^\[\d+\] insert DL_FIELD_INPUTS ORDERS\|TOTAL\|\|CUSTOMERS:  -> PATH=FK_ORDERS_CUST; TARGET_TABLE=CUSTOMERS \(rule single\)\r?\n  \(unchecked\)'), O);
    FRec.Add('A3', Has(O, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|NET:  -> derived\(direct\); inputs \{\{QTY\}\}, \{\{PRICE\}\}\r?\n  \(unchecked\)') and not Has(O, 'DL_FIELD_INPUTS ORDERS\|NET'), O);
    FRec.Add('A4', Has(O, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|SUMQ:  -> derived\(aggregate\); inputs -\r?\n  \(unchecked\)') and Has(O, 'warning: ORDERS\.SUMQ input qryLines\.AMOUNT: no path ORDERS -> ORDER_LINES: no DL_FIELD_INPUTS row proposed') and not Has(O, 'DL_FIELD_INPUTS ORDERS\|SUMQ'), O);
    FRec.Add('A5', Has(O, 'warning: [^\n]*uLin2\.dfm tblOrders RATE2: derived\(unknown\): result of CalcRate \(calls are not followed\): nothing proposed') and not Has(O, '(?m)^\[\d+\] \w+ \S+ ORDERS\|RATE2'), O);
    FRec.Add('A6', Has(O, 'warning: [^\n]*uLin2\.dfm tblOrders STAMP: no table: written in code, no field input') and not Has(O, '(?m)^\[\d+\] \w+ \S+ ORDERS\|(STAMP|IDLE)') and not Has(O, 'warning: [^\n]*IDLE'), O);
    FRec.Add('A7', not Has(O, '(?m)^\[\d+\] \w+ \S+ ORDERS\|(QTY|PRICE)\b'), O);
    FRec.Add('A8', Has(O, 'dry run: nothing written') and (H0 = FileHash(X)), O);
    var Jr: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb + ['--json']);
    var Jo: TJSONValue:= ParseFromBrace(Jr.Out);
    try
      var Jt: TArray<TJSONValue>:= ChangesOf(Jo, 'DL_FIELDS_INFO ORDERS|TOTAL');
      var Ji: TArray<TJSONValue>:= ChangesOf(Jo, 'DL_FIELD_INPUTS ORDERS|TOTAL||CUSTOMERS');
      FRec.Add('A9', (Length(Jt) = 1) and (C4Str(Jt[0], 'checked') = 'false') and (C4Str(Jt[0], 'op') = 'insert') and (Length(Ji) = 1) and (C4Str(Ji[0], 'checked') = 'false'), Jr.Out);
    finally
      Jo.Free;
    end;

    // B: apply
    var B: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb + ['--apply']);
    var T1: string:= BackupText(Fx, X, Fx.P('bk1.txt'));
    FRec.Add('B1', (B.Code = 0) and T1.Contains('[DL_FIELD_INPUTS ORDERS|CALCD||CUSTOMERS]') and not T1.Contains('[DL_FIELDS_INFO ORDERS|TOTAL]') and not T1.Contains('[DL_FIELD_INPUTS ORDERS|TOTAL||CUSTOMERS]') and not T1.Contains('dl:lineage'), B.Out);
    var A2: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb);
    var Sel: TArray<string>:= Ids(A2.Out, '(?m)^\[(\d+)\] insert (?:DL_FIELDS_INFO ORDERS\|(?:TOTAL|NET|SUMQ)|DL_FIELD_INPUTS ORDERS\|TOTAL\|\|CUSTOMERS):');
    WriteIds(Fx.P('sel.txt'), Sel);
    var B2: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb + ['--select', Fx.P('sel.txt')]);
    FRec.Add('B2', (Length(Sel) = Lin2DerivedIds) and (B2.Code = 0) and Has(B2.Out, '(?m)^applied: 4 changes'), 'ids=' + string.Join(',', Sel) + #10 + B2.Out);
    var T2: string:= BackupText(Fx, X, Fx.P('bk2.txt'));
    var RowAt: Integer:= T2.IndexOf('[DL_FIELDS_INFO ORDERS|TOTAL]');
    var Row: string:= '';
    if RowAt >= 0 then
    begin
      Row:= T2.Substring(RowAt, Min(BackupWindow, T2.Length - RowAt));
      var Nx: Integer:= Row.IndexOf(#10 + '[', 1);
      if Nx > 0 then
        Row:= Row.Substring(0, Nx);
    end;
    FRec.Add('B3a', Has(Row, '(?m)^FIELD_KIND=1\r?$') and Has(Row, '(?m)^DERIVED_KIND=direct\r?$') and not Has(Row, '(?m)^CALC_BODY'), Row);
    FRec.Add('B3b', AllOf([Has(Row, '\[dl:lineage 1\]'), Has(Row, 'kind: direct'), Has(Row, 'home: ORDERS by dataset fLin2\.tblOrders'), Has(Row, 'write: uLin2\.TfLin2\.tblOrdersAfterOpen:\d+ event tblOrders\.AfterOpen'), Has(Row, 'inputs: \{\{QTY\}\}, \{\{PRICE\}\}, \{\{CUSTOMERS\.DISCOUNT\}\}'), Has(Row, 'expr: \{\{TOTAL\}\}\.AsFloat := d \* \(1 - qryCust\.FieldByName\(''DISCOUNT''\)\.AsFloat\);'), Has(Row, 'via: d := \{\{QTY\}\}\.AsFloat \* \{\{PRICE\}\}\.AsFloat;'), Has(Row, '\[/dl:lineage\]')]), Row);
    FRec.Add('B3c', Has(T2, '\[DL_FIELD_INPUTS ORDERS\|TOTAL\|\|CUSTOMERS\]\r?\nPATH=FK_ORDERS_CUST\r?\nTARGET_TABLE=CUSTOMERS') and Has(T2, '(?m)^DERIVED_KIND=aggregate\r?$') and Has(T2, 'loop: while not qryLines\.Eof \(ORDER_LINES\)'), T2.Substring(Max(0, T2.Length - BackupTail)));
    var C: TLinRes:= Run(Fx, ['repo', 'check', '--repo', X]);
    FRec.Add('B4', (C.Code = 0) and C.Out.Contains('check: clean'), C.Out);
    var A3: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb);
    FRec.Add('B5', (A3.Code = 0) and Has(A3.Out, '(?m)^direction dfm-to-repo, 1 changes, 1 blocked, 0 unchecked')
      and Has(A3.Out, '(?m)^\[1\] insert DL_DATASET_EVENTS ORDERS\|AfterOpen: '), A3.Out);  // 2.9: a handler over fields without a column stays blocked
    FRec.Add('B6', Src0 = TreeHash(Fx.P('fx')), 'a source file of the fixture changed');

    // W: write-dfm
    var Dfmb: string:= Fx.P('fx\uLin2b.dfm');
    var W: TLinRes:= Run(Fx, ['repo', 'write-dfm', '--repo', X, '--dfm', Dfmb, '--direction', 'repo-to-dfm', '--dataset', 'tblOrders', '--names', 'NET']);
    FRec.Add('W1', (W.Code = 0) and Has(W.Out, '(?m)^\[\d+\] insert uLin2b\.dfm tblOrdersNET:[^\n]*\r?\n  BLOCKED: '), W.Out);

    // D: the relation of the path is not stored
    var Z: string:= Fx.P('z.dlrepo');
    NewRepo(Fx, Z, Ddl);
    var D: TLinRes:= ReadDfm(Fx, Z, Dfmb, WithDb);
    FRec.Add('D1', Has(D.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|REBATE:  -> derived\(direct\); inputs \{\{QTY\}\}, \{\{CUSTOMERS\.DISCOUNT\}\}\r?\n  \(unchecked\)') and Has(D.Out, '(?m)^\[\d+\] insert DL_RELATIONS FK_ORDERS_CUST:[^\n]*\r?\n  \(unchecked\)') and Has(D.Out, '(?m)^\[\d+\] insert DL_FIELD_INPUTS ORDERS\|REBATE\|\|CUSTOMERS:[^\n]*\r?\n  \(unchecked\)') and not Has(D.Out, 'neither stored'), D.Out);
    ReadDfm(Fx, Z, Dfm, ['--apply']);
    var D2: TLinRes:= ReadDfm(Fx, Z, Dfmb, WithDb);
    FRec.Add('D2', Has(D2.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|REBATE:  -> derived\(direct\); inputs \{\{QTY\}\}, \{\{CUSTOMERS\.DISCOUNT\}\}\r?\n  \(unchecked\)') and Has(D2.Out, '(?m)^\[\d+\] insert DL_FIELD_INPUTS ORDERS\|REBATE\|\|CUSTOMERS:  -> PATH=FK_ORDERS_CUST; TARGET_TABLE=CUSTOMERS \(rule single\)\r?\n  \(unchecked\)'), D2.Out);

    // E: an index that does not open
    var Bad: string:= Fx.P('bad.sqlite');
    TFile.WriteAllText(Bad, 'not a database', TEncoding.ASCII);
    var E: TLinRes:= ReadDfm(Fx, Z, Dfmb, ['--db', Bad]);
    FRec.Add('E1', (E.Code = 0) and Has(E.Out, '(?m)^warning: lineage: skipped \((?!no index)[^\n]+\)\r?$') and not Has(E.Out, 'derived\('), E.Out);

    // C: stale / not indexed (LAST: it edits the fixture copy)
    TTwinKit.CopyOne(Fx, 'tests\fixtures\v156\LIN2\uLin2b.pas', 'other');
    TTwinKit.CopyOne(Fx, 'tests\fixtures\v156\LIN2\uLin2b.dfm', 'other');
    var Y: string:= Fx.P('y.dlrepo');
    NewRepo(Fx, Y, Ddl);
    var C2: TLinRes:= ReadDfm(Fx, Y, Fx.P('other\uLin2b.dfm'), WithDb);
    FRec.Add('C2', (C2.Code = 0) and Has(C2.Out, 'warning: lineage: uLin2b\.pas is not in the index: its 1 fields without a table column are not looked at') and not Has(C2.Out, 'derived\('), C2.Out);
    var C0: TLinRes:= ReadDfm(Fx, Y, Dfm, WithDb);
    TFile.AppendAllText(Fx.P('fx\uLin2.pas'), '{ edited after indexing }'#13#10, TEncoding.ASCII);
    var C1: TLinRes:= ReadDfm(Fx, Y, Dfm, WithDb);
    FRec.Add('C1', Has(C0.Out, 'insert DL_FIELDS_INFO ORDERS\|TOTAL:  -> derived\(direct\)') and (C1.Code = 0) and Has(C1.Out, 'warning: lineage: index stale for uLin2[^\n]*: nothing proposed for its ' + IntToStr(LineageStaleFields) + ' fields without a table column \(reindex, then read again\)') and not Has(C1.Out, 'derived\(') and not Has(C1.Out, 'DL_FIELD_INPUTS ORDERS\|TOTAL'), C1.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1Lin2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Lin2Test.L1Lin2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2l1Lin3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2llin3');
  try
    Fx.CopyFixture('tests\fixtures\v156\LIN2', 'fx');
    Fx.CopyFixture('tests\fixtures\v156\LIN3', 'fx');  // dl:ok duplicate-code@80af -- REVIEWED 2026-12-04 DTEST2l: LIN3 repeats the LIN2 fixture setup exactly as its runner does
    var Ddl: string:= Fx.P('fx\lin2_schema.sql');
    var Db: string:= Fx.P('idx.sqlite');
    var Ix: TLinRes:= Run(Fx, ['index', Fx.P('fx'), '--db', Db]);
    FRec.Add('S0', (Ix.Code = 0) and TFile.Exists(Db), Ix.Out);
    var Dfm: string:= Fx.P('fx\uLin2.dfm');
    var Dfmb: string:= Fx.P('fx\uLin2b.dfm');
    var Plain: string:= Fx.P('fx\uPlain.dfm');
    var WithDb: TArray<string>:= ['--db', Db];

    // G: the guard
    var X: string:= Fx.P('x.dlrepo');
    NewRepo(Fx, X, Ddl);
    ReadDfm(Fx, X, Dfm, WithDb + ['--apply']);
    var A: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb);
    var Sel: TArray<string>:= Ids(A.Out, '(?m)^\[(\d+)\] insert (?:DL_FIELDS_INFO ORDERS\|(?:TOTAL|NET|SUMQ)|DL_FIELD_INPUTS ORDERS\|TOTAL\|\|CUSTOMERS):');
    WriteIds(Fx.P('sel.txt'), Sel);
    var B: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb + ['--select', Fx.P('sel.txt')]);
    FRec.Add('G-S', (Length(Sel) = Lin2DerivedIds) and Has(B.Out, '(?m)^applied: 4 changes'), B.Out);
    var J: TLinRes:= ReadDfm(Fx, X, Dfm, WithDb + ['--json', '--dataset', 'tblOrders']);
    var Jo: TJSONValue:= ParseFromBrace(J.Out);
    try
      var Tf: TArray<string>:= nil;
      var Fields: TJSONValue:= FindProp(Jo, 'tableFields');
      if Fields is TJSONArray then
        for var E: TJSONValue in TJSONArray(Fields) do
          Tf:= Tf + [C4Str(E, 'field')];
      FRec.Add('G0', TTwinKit.Has(Tf, 'QTY') and TTwinKit.Has(Tf, 'PRICE'), TTwinKit.Join(Tf));
      FRec.Add('G1', (Length(Tf) > 0) and not TTwinKit.Has(Tf, 'TOTAL') and not TTwinKit.Has(Tf, 'NET') and not TTwinKit.Has(Tf, 'SUMQ'), TTwinKit.Join(Tf));
    finally
      Jo.Free;
    end;
    var W: TLinRes:= Run(Fx, ['repo', 'write-dfm', '--repo', X, '--dfm', Dfmb, '--direction', 'repo-to-dfm', '--dataset', 'tblOrders', '--names', 'NET']);
    FRec.Add('G2', (W.Code = 0) and Has(W.Out, '(?m)^\[\d+\] insert uLin2b\.dfm tblOrdersNET:[^\n]*\r?\n  BLOCKED: [^\n]*derived'), W.Out);

    // R: planned relations
    var Z: string:= Fx.P('z.dlrepo');
    NewRepo(Fx, Z, Ddl);
    var D: TLinRes:= ReadDfm(Fx, Z, Dfmb, WithDb);
    FRec.Add('R1', Has(D.Out, '(?m)^\[\d+\] insert DL_RELATIONS FK_ORDERS_CUST:[^\n]*ORDERS > CUSTOMERS[^\n]*\r?\n  \(unchecked\)'), D.Out);
    FRec.Add('R2', Has(D.Out, '(?m)^\[\d+\] insert DL_FIELD_INPUTS ORDERS\|REBATE\|\|CUSTOMERS:[^\n]*PATH=FK_ORDERS_CUST[^\n]*\r?\n  \(unchecked\)') and not Has(D.Out, 'neither stored'), D.Out);
    var Rids: TArray<string>:= Ids(D.Out, '(?m)^\[(\d+)\] insert (?:DL_FIELDS_INFO ORDERS\|REBATE|DL_RELATIONS FK_ORDERS_CUST|DL_FIELD_INPUTS ORDERS\|REBATE\|\|CUSTOMERS):');
    WriteIds(Fx.P('sel2.txt'), Rids);
    var Ap: TLinRes:= ReadDfm(Fx, Z, Dfmb, WithDb + ['--select', Fx.P('sel2.txt')]);
    var C: TLinRes:= Run(Fx, ['repo', 'check', '--repo', Z]);
    FRec.Add('R3', (Length(Rids) = Lin3RelationIds) and Has(Ap.Out, '(?m)^applied: 3 changes') and (C.Code = 0) and C.Out.Contains('check: clean'), Ap.Out + #10 + C.Out);
    var D3: TLinRes:= ReadDfm(Fx, Z, Dfmb, WithDb);
    FRec.Add('R4', not Has(D3.Out, 'ORDERS\|REBATE'), D3.Out);

    // Q: the no-index line
    var Q1: TLinRes:= ReadDfm(Fx, X, Plain, []);
    FRec.Add('Q1', (Q1.Code = 0) and not Has(Q1.Out, 'lineage'), Q1.Out);
    var Q1j: TLinRes:= ReadDfm(Fx, X, Plain, ['--json']);
    FRec.Add('Q1j', (Q1j.Code = 0) and not Has(Q1j.Out, 'lineage'), Q1j.Out);
    var Q2: TLinRes:= ReadDfm(Fx, X, Dfmb, []);
    FRec.Add('Q2', Has(Q2.Out, '(?m)^warning: lineage: skipped \(no index\)\r?$'), Q2.Out);

    // S: forward slashes
    var S1: TLinRes:= ReadDfm(Fx, X, Dfm.Replace('\', '/'), []);
    var S2: TLinRes:= ReadDfm(Fx, X, Dfm, []);
    FRec.Add('S1', not Has(S1.Out, '/uLin2\.dfm') and not Has(S2.Out, '[\\/]uLin2\.dfm') and Has(S1.Out, 'dataset uLin2\.dfm tblOrders'), S1.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1Lin3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Lin3Test.L1Lin3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2l1Gcr3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lgcr3');
  try
    Fx.CopyFixture('tests\fixtures\v156\GCR3', 'fx');
    var Common: string:= Fx.P('fx\common');
    // the project file is written here: its search path needs an absolute folder outside the project tree
    TFile.WriteAllText(Fx.P('fx\app\App.dproj'), '<Project><PropertyGroup Condition="''$(Base)''!=''''"><DCC_UnitSearchPath>' + Common + ';$(DCC_UnitSearchPath);$(MacroRoot)\macrodir</DCC_UnitSearchPath></PropertyGroup></Project>', TEncoding.ASCII);
    var X: string:= Fx.P('x.dlrepo');
    Run(Fx, ['repo', 'init', '--repo', X]);
    var H0: string:= FileHash(X);
    var R: TLinRes:= ReadDfm(Fx, X, Fx.P('fx\app\uForm.dfm'), []);
    var O: string:= R.Out;
    FRec.Add('S0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + O);
    FRec.Add('S1', Has(O, 'dataset uForm\.dfm memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmMod\.tblOrders\): 2 data'), O);
    FRec.Add('S2', Has(O, 'LOCALS\|CUST[^\n]*DESTTABLE=CUSTOMERS') and not Has(O, 'unresolved lookup dataset dmMod\.tblCust'), O);
    FRec.Add('S3', Has(O, 'memTwo \(TFDMemTable\) -> UNRESOLVED') and Has(O, 'warning: uForm\.dfm: 2 DFMs of the used unit uTwo have the root dmTwo \(dm\\uTwo\.dfm, \.\.\\common\\uTwo\.dfm\): module not read'), O);
    FRec.Add('S4', Has(O, 'memMacro \(TFDMemTable\) -> UNRESOLVED'), O);
    R:= ReadDfm(Fx, X, Fx.P('fx\app\inh\uDerived.dfm'), []);
    O:= R.Out;
    FRec.Add('A0', R.Code = 0, 'exit=' + IntToStr(R.Code) + #10 + O);
    FRec.Add('A1', Has(O, 'dataset uDerived\.dfm tblOrders \(TFDTable\) -> ORDERS: 4 data, 1 calc'), O);
    FRec.Add('A2', Has(O, '(?m)^calc bodies: 1 read, 0 blocked, 0 none') and Has(O, 'ORDERS\|TOTAL[^\n]*\{\{QTY\}\}\.AsInteger \* \{\{PRICE\}\}\.AsFloat') and Has(O, 'ORDERS\|QTY[^\n]*pcs'), O);
    FRec.Add('L1', Has(O, 'dataset uDerived\.dfm memCopy \(TFDMemTable\) -> CUSTOMERS \(via CopyDataSet tblCust\): 1 data'), O);
    FRec.Add('D1', Has(O, 'dry run: nothing written') and (H0 = FileHash(X)), O);

    // item 4: write-dfm leaves a derived field alone
    Fx.CopyFixture('tests\fixtures\v156\LIN2', 'der');
    TTwinKit.CopyOne(Fx, 'tests\fixtures\v156\GCR3\der\uDer.pas', 'der');
    TTwinKit.CopyOne(Fx, 'tests\fixtures\v156\GCR3\der\uDer.dfm', 'der');
    var Idx: string:= Fx.P('der.sqlite');
    var Dr: string:= Fx.P('der.dlrepo');
    Run(Fx, ['index', Fx.P('der'), '--db', Idx]);
    Run(Fx, ['repo', 'init', '--repo', Dr]);
    Run(Fx, ['repo', 'seed-fb', '--ddl', Fx.P('der\lin2_schema.sql'), '--repo', Dr, '--apply']);
    var Lin: TLinRes:= ReadDfm(Fx, Dr, Fx.P('der\uLin2.dfm'), ['--db', Idx]);
    var Tid: TArray<string>:= Ids(Lin.Out, '(?m)^\[(\d+)\] insert DL_FIELDS_INFO ORDERS\|TOTAL:');
    WriteIds(Fx.P('der-sel.txt'), Tid);
    var St: TLinRes:= ReadDfm(Fx, Dr, Fx.P('der\uLin2.dfm'), ['--db', Idx, '--select', Fx.P('der-sel.txt')]);
    FRec.Add('W0', (Length(Tid) = 1) and Has(St.Out, 'applied: 1 changes'), St.Out);
    var Wr: TLinRes:= Run(Fx, ['repo', 'write-dfm', '--repo', Dr, '--dfm', Fx.P('der\uDer.dfm'), '--direction', 'repo-to-dfm', '--dataset', 'tblOrders', '--names', 'QTY']);
    FRec.Add('W1', Has(Wr.Out, '(?m)^\[\d+\] delete uDer\.dfm tblOrdersPRICE'), Wr.Out);
    FRec.Add('W2', not Has(Wr.Out, 'delete uDer\.dfm tblOrdersTOTAL'), Wr.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1Gcr3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Gcr3Test.L1Gcr3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('L1Lin2Check', ['S0', 'S1', 'N1', 'A0', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'B1', 'B2', 'B3a', 'B3b', 'B3c', 'B4', 'B5', 'B6', 'W1', 'D1', 'D2', 'E1', 'C2', 'C1']);
  TC4Registry.Add('L1Gcr3Check', ['S0', 'S1', 'S2', 'S3', 'S4', 'A0', 'A1', 'A2', 'L1', 'D1', 'W0', 'W1', 'W2']);
  TC4Registry.Add('L1Lin3Check', ['S0', 'G-S', 'G0', 'G1', 'G2', 'R1', 'R2', 'R3', 'R4', 'Q1', 'Q1j', 'Q2', 'S1']);
  TDUnitX.RegisterTestFixture(TDLT2l1Lin2Test);
  TDUnitX.RegisterTestFixture(TDLT2l1Lin3Test);
  TDUnitX.RegisterTestFixture(TDLT2l1Gcr3Test);

end.
