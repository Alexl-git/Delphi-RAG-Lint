unit DLT.D2b1.DfmNonasciiIdentifier;

/// <summary>A non-ASCII identifier in a .dfm (btn + U-umlaut + ber, btn + Cyrillic De-a) is stored whole by
/// the indexer for both a BOM-less Windows-1252 and a UTF-8+BOM .dfm (component names, qualified
/// names, event-binding refs), and `convert-apply --only` can locate such an object block.</summary>
/// <remarks>Twin of tests\autotest\run_dfm_nonascii_identifier.ps1 (10 checks -> 10 tests, same
/// expectations; fixtures stay in tests\fixtures\dfm-nonascii and tests\autotest\fixtures\unitrules).
/// Runs in-process with --output-encoding utf8, as the runner did. Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_dfm_nonascii_identifier.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@9381 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('d2b1')]
  TDLD2bDfmNonAsciiTest = class
  strict private
    FWork: string;
    FIndexed: Boolean;
    FRows: TDLSqlResult;
    FRefs: TDLSqlResult;
    FUeber: string;
    FDa: string;
    FCaseA: Boolean;
    FCaseAPlain: Boolean;
    FCaseU: Boolean;
    FCaseAOut: string;
    FCaseAPlainOut: string;
    FCaseUOut: string;
    function Names(const pPathSuffix, pKind: string): TArray<string>;
    function Count(const pRes: TDLSqlResult; const pColumn, pValue, pPathSuffix: string): Integer;
    function NewCase(const pName: string; const pEnc: TObject): string;
    function Located(const pDir, pName: string; out pOut: string): Boolean;
    function SqlUtf8(const pDb, pQuery: string): TDLSqlResult;
  public
    /// <summary>Indexes the fixture and runs the three convert-apply calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>D1 fixture index built.</summary>
    [Test] procedure D1IndexBuilt;
    /// <summary>D1a Windows-1252 .dfm: component names = btn(U)ber, btnPlain.</summary>
    [Test] procedure D1aAnsiComponentNames;
    /// <summary>D1b UTF-8+BOM .dfm: component names = btn(U)ber, btn(De)(a), btnPlain.</summary>
    [Test] procedure D1bUtf8ComponentNames;
    /// <summary>D1c no .dfm symbol is the ASCII prefix "btn" (the pre-1.2.0 truncation).</summary>
    [Test] procedure D1cNoTruncatedName;
    /// <summary>D1d qualified names carry the full identifier.</summary>
    [Test] procedure D1dQualifiedNames;
    /// <summary>D1e positive control: ASCII names unchanged.</summary>
    [Test] procedure D1ePlainNamesUnchanged;
    /// <summary>D1f event-binding refs name btn(U)berClick in both .dfm files.</summary>
    [Test] procedure D1fEventBindingRefs;
    /// <summary>D2a Windows-1252 case: --only btn(U)ber converts it.</summary>
    [Test] procedure D2aAnsiConvertOnlyUeber;
    /// <summary>D2b positive control: --only btnPlain converts btnPlain in the same case.</summary>
    [Test] procedure D2bAnsiConvertOnlyPlain;
    /// <summary>D2c UTF-8+BOM case: --only btn(U)ber converts it.</summary>
    [Test] procedure D2cUtf8ConvertOnlyUeber;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.FX,
  DLT.Paths,
  DLT.WorkDir;

const
  U_UMLAUT = $00DC;  // code point of the umlaut in the fixture identifier
  CYR_DE = $0414;  // code point of Cyrillic De in the fixture identifier
  CYR_A = $0430;  // code point of Cyrillic a in the fixture identifier
  CP_1252 = 1252;  // the Windows-1252 code page of the ANSI .dfm case

function TDLD2bDfmNonAsciiTest.SqlUtf8(const pDb, pQuery: string): TDLSqlResult;
begin
  var Raw: string:= TDLEngine.Run(['sql', '--query', pQuery, '--db', pDb, '--json', '--output-encoding', 'utf8'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('{');
  Result:= if B < 0 then Default(TDLSqlResult) else TDLJson.Sql(Raw.Substring(B));
end;

function TDLD2bDfmNonAsciiTest.Names(const pPathSuffix, pKind: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if FRows.Cell(I, 'path').EndsWith(pPathSuffix) and (FRows.Cell(I, 'kind') = pKind) then
      Result:= Result + [FRows.Cell(I, 'name')];
end;

function TDLD2bDfmNonAsciiTest.Count(const pRes: TDLSqlResult; const pColumn, pValue, pPathSuffix: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if (pRes.Cell(I, pColumn) = pValue) and ((pPathSuffix = '') or pRes.Cell(I, 'path').EndsWith(pPathSuffix)) then
      Inc(Result);
end;

function TDLD2bDfmNonAsciiTest.NewCase(const pName: string; const pEnc: TObject): string;
begin
  var Enc: TEncoding:= TEncoding(pEnc);
  Result:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Result);
  var U: string:= Char(U_UMLAUT);
  var PasText: string:= 'unit Form1;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Classes, LibA, DstLib;'#13#10#13#10'type'#13#10 +
    '  TForm1 = class(TComponent)'#13#10'    ' + FUeber + ': TSrcBtn;'#13#10'    btnPlain: TSrcBtn;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  var DfmText: string:= 'object Form1: TForm1'#13#10'  object ' + FUeber + ': TSrcBtn'#13#10'    Caption = ''' + U + 'ber'''#13#10 +
    '  end'#13#10'  object btnPlain: TSrcBtn'#13#10'    Caption = ''Plain'''#13#10'  end'#13#10'end'#13#10;
  var DstText: string:= 'unit DstLib;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Classes;'#13#10#13#10'type'#13#10 +
    '  TNewBtn = class(TPersistent)'#13#10'  private'#13#10'    FCaption: string;'#13#10'  published'#13#10 +
    '    property Caption: string read FCaption write FCaption;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  TFile.Copy(TDLPaths.Repo('tests\autotest\fixtures\unitrules\LibA.pas'), TPath.Combine(Result, 'LibA.pas'), True);
  TFile.WriteAllText(TPath.Combine(Result, 'DstLib.pas'), DstText, TEncoding.ASCII);
  TFile.WriteAllBytes(TPath.Combine(Result, 'Form1.pas'), Enc.GetPreamble + Enc.GetBytes(PasText));
  TFile.WriteAllBytes(TPath.Combine(Result, 'Form1.dfm'), Enc.GetPreamble + Enc.GetBytes(DfmText));
  TFile.WriteAllText(TPath.Combine(Result, 'book.rules'), '#convert TSrcBtn -> TNewBtn'#13#10'#link Caption <- Caption'#13#10,
    TEncoding.ASCII);
  TDLEngine.Run(['index', Result, '--db', TPath.Combine(Result, 'fx.sqlite')], FWork);
end;

function TDLD2bDfmNonAsciiTest.Located(const pDir, pName: string; out pOut: string): Boolean;
begin
  Result:= False;
  var R: TDLRunResult:= TDLEngine.Run(['convert-apply', '--unit', TPath.Combine(pDir, 'Form1.pas'), '--rules',
    TPath.Combine(pDir, 'book.rules'), '--db', TPath.Combine(pDir, 'fx.sqlite'), '--format', 'json', '--only', pName,
    '--output-encoding', 'utf8'], FWork);
  pOut:= R.StdOut + #10 + R.StdErr;
  var A: Integer:= pOut.IndexOf('{');
  var B: Integer:= pOut.LastIndexOf('}');
  if (A < 0) or (B <= A) then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(A, B - A + 1));
  try
    if J is not TJSONObject then
      Exit;
    var O: TJSONObject:= TJSONObject(J);
    var Conv: TJSONArray:= O.GetValue('converted') as TJSONArray;
    var Warn: TJSONArray:= O.GetValue('warnings') as TJSONArray;
    var Matched: TJSONArray:= O.GetValue('only_matched') as TJSONArray;
    var Unmatched: TJSONArray:= O.GetValue('only_unmatched') as TJSONArray;
    var Items: TJSONArray:= O.GetValue('items') as TJSONArray;
    var Skipped: Integer:= 0;
    if Items <> nil then
      for var It: TJSONValue in Items do
        if (It is TJSONObject) and (TJSONObject(It).GetValue('kind') <> nil) and (TJSONObject(It).GetValue('kind').Value = 'instance-skipped') then
          Inc(Skipped);
    Result:= (R.ExitCode = 0) and (O.GetValue('ok') is TJSONTrue) and (Conv <> nil) and (Conv.Count = 1)  // dl:ok boolean-expression-complexity@11bf -- REVIEWED 2026-12-03 DTEST2b: one conjunction mirrors the runner Located predicate; splitting it would hide its shape
      and Conv.Items[0].Value.StartsWith(pName + ': TSrcBtn -> TNewBtn')
      and ((Warn = nil) or (Warn.Count = 0)) and (Skipped = 0)
      and (Matched <> nil) and (Matched.Count = 1) and (Matched.Items[0].Value = pName)
      and ((Unmatched = nil) or (Unmatched.Count = 0));
  finally
    J.Free;
  end;
end;

procedure TDLD2bDfmNonAsciiTest.SetupFixture;
begin
  FUeber:= 'btn' + Char(U_UMLAUT) + 'ber';
  FDa:= 'btn' + Char(CYR_DE) + Char(CYR_A);
  var Src: string;
  FWork:= TFX.Stage('dfmnonascii', ['tests\fixtures\dfm-nonascii\FormAnsi.pas', 'tests\fixtures\dfm-nonascii\FormAnsi.dfm',
    'tests\fixtures\dfm-nonascii\FormUtf8.pas', 'tests\fixtures\dfm-nonascii\FormUtf8.dfm'], Src);
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TFX.Index(Src, Db, FWork);
  FIndexed:= TFile.Exists(Db);
  FRows:= SqlUtf8(Db, 'select s.name, s.qualified_name, s.kind, f.path from symbols s join files f on f.id=s.file_id ' +
    'where f.path like ''%.dfm'' and s.kind in (''component'',''form'') order by f.path, s.start_line');
  FRefs:= SqlUtf8(Db, 'select r.name_text, f.path from refs r join files f on f.id=r.file_id ' +
    'where f.path like ''%.dfm'' and r.kind=''event-binding'' order by f.path');
  var Ansi: TEncoding:= TEncoding.GetEncoding(CP_1252);
  var Utf8B: TEncoding:= TUTF8Encoding.Create(True);
  try
    var CA: string:= NewCase('ansi', Ansi);
    FCaseA:= Located(CA, FUeber, FCaseAOut);
    FCaseAPlain:= Located(CA, 'btnPlain', FCaseAPlainOut);
    var CU: string:= NewCase('utf8bom', Utf8B);
    FCaseU:= Located(CU, FUeber, FCaseUOut);
  finally
    Ansi.Free;
    Utf8B.Free;
  end;
end;

procedure TDLD2bDfmNonAsciiTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmNonAsciiTest.D1IndexBuilt;
begin
  Assert.IsTrue(FIndexed, 'fixture index built');
end;

procedure TDLD2bDfmNonAsciiTest.D1aAnsiComponentNames;
begin
  var N: TArray<string>:= Names('FormAnsi.dfm', 'component');
  Assert.AreEqual(2, Integer(Length(N)), 'component count in FormAnsi.dfm: ' + string.Join(',', N));
  Assert.IsTrue(((N[0] = FUeber) and (N[1] = 'btnPlain')) or ((N[1] = FUeber) and (N[0] = 'btnPlain')), 'names: ' + string.Join(',', N));
end;

procedure TDLD2bDfmNonAsciiTest.D1bUtf8ComponentNames;
begin
  var N: TArray<string>:= Names('FormUtf8.dfm', 'component');
  var Found: Integer:= 0;
  for var S: string in N do
    if (S = FUeber) or (S = FDa) or (S = 'btnPlain') then
      Inc(Found);
  Assert.IsTrue((Length(N) = 3) and (Found = 3), 'names: ' + string.Join(',', N));  // dl:ok magic-literal@9b18 -- REVIEWED 2026-12-03 DTEST2b: the expected value of the twinned runner check
end;

procedure TDLD2bDfmNonAsciiTest.D1cNoTruncatedName;
begin
  Assert.AreEqual(0, Count(FRows, 'name', 'btn', ''), 'symbols named btn');
end;

procedure TDLD2bDfmNonAsciiTest.D1dQualifiedNames;
begin
  Assert.AreEqual(1, Count(FRows, 'qualified_name', 'FormAnsi.' + FUeber, 'FormAnsi.dfm'), 'FormAnsi qualified name');
  Assert.AreEqual(1, Count(FRows, 'qualified_name', 'FormUtf8.' + FDa, 'FormUtf8.dfm'), 'FormUtf8 qualified name');
end;

procedure TDLD2bDfmNonAsciiTest.D1ePlainNamesUnchanged;
begin
  var A: Boolean:= False;
  var U: Boolean:= False;
  for var S: string in Names('FormAnsi.dfm', 'component') do
    A:= A or (S = 'btnPlain');
  for var S: string in Names('FormUtf8.dfm', 'component') do
    U:= U or (S = 'btnPlain');
  Assert.AreEqual(1, Count(FRows, 'name', 'FormAnsi', 'FormAnsi.dfm'), 'form FormAnsi');
  Assert.AreEqual(1, Count(FRows, 'name', 'FormUtf8', 'FormUtf8.dfm'), 'form FormUtf8');
  Assert.IsTrue(A and U, 'btnPlain in both');
end;

procedure TDLD2bDfmNonAsciiTest.D1fEventBindingRefs;
begin
  Assert.AreEqual(1, Count(FRefs, 'name_text', FUeber + 'Click', 'FormAnsi.dfm'), 'FormAnsi event binding');
  Assert.AreEqual(1, Count(FRefs, 'name_text', FUeber + 'Click', 'FormUtf8.dfm'), 'FormUtf8 event binding');
end;

procedure TDLD2bDfmNonAsciiTest.D2aAnsiConvertOnlyUeber;
begin
  Assert.IsTrue(FCaseA, FCaseAOut);
end;

procedure TDLD2bDfmNonAsciiTest.D2bAnsiConvertOnlyPlain;
begin
  Assert.IsTrue(FCaseAPlain, FCaseAPlainOut);
end;

procedure TDLD2bDfmNonAsciiTest.D2cUtf8ConvertOnlyUeber;
begin
  Assert.IsTrue(FCaseU, FCaseUOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmNonAsciiTest);

end.
