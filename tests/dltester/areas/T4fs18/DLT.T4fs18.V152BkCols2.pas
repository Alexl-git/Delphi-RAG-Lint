unit DLT.T4fs18.V152BkCols2;

/// <summary>Twin of run_v152_BK-COLS2.ps1: 1.52 BK-COLS2 (backlog B40, B41, B45) -- lint findings, the DFM index and check-init report CHARACTER (UTF-16) columns, never tree-sitter's UTF-8 BYTE columns. Every fixture line under test carries {eee} (three e-acute: three characters, six UTF-8 bytes) BEFORE the construct, so a byte column lands 3 to the right of the character column; each such line has an ASCII twin (the positive control). C: lint columns of AST rules and .scm query rules, the file written BOM-less Windows-1252 and BOM-less UTF-8; F: the fixers (deprecated-rtl-function, multiple-statements-per-line) edit at the character column; D: the DFM index string_literals dfm-type / dfm-prop columns; H: check-init sites and the address-of writer in a UTF-8 .dpr.</summary>
/// <remarks>Twin of run_v152_BK-COLS2.ps1, check for check: C0 x2, the 14 lint cases x2 encodings, F 2 checks x2 fixers, D 3, H 2. The fixture is written verbatim from the runner with '~' standing for the e-acute (code point 0E9, written as that byte in Windows-1252 or as its UTF-8 sequence), so this unit stays 7-bit ASCII. Every engine call is a spawned private-engine process on a scratch folder. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-COLS2.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18BkCols2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the runner's script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18BkCols2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Json,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One lint case of the runner: line, rule, expected start column, expected end column (0 = not asserted).</summary>
  TColCase = record
    L: Integer;
    R: string;
    S: Integer;
    E: Integer;
  end;

  /// <summary>One DFM index case of the runner: line, kind, expected start and end column, why.</summary>
  TDfmCase = record
    L: Integer;
    K: string;
    S: Integer;
    E: Integer;
    W: string;
  end;

const
  E_ACUTE = #$E9;
  UNIT_LINES: array[0..43] of string = (
    'unit uBk;', '', 'interface', '', 'procedure P1;', 'procedure P2(const S: string);', '', 'implementation', '', 'uses SysUtils, Windows;', '',
    'var', '  GCount: Integer;', '  GTotal: Integer;', '', 'procedure P1;', 'var', '  {~~~} Unused1: Integer;', '  Unused2: Integer;', '  L, M: TStringList;',
    'begin', '  try', '  finally', '    {~~~} raise Exception.Create(''x'');', '  end;', '  try', '  finally', '    raise Exception.Create(''y'');', '  end;',
    '  {~~~} with L do Clear;', '  with M do Clear;', '  {~~~} L.Free; L.Clear;', '  L.Free; L.Clear;', '  try {~~~} except end;', '  try except end;', 'end;', '',
    'procedure P2(const S: string);', 'begin', '  {~~~} if S = '''' then Exit; Writeln(StrPas(PChar(S)));', '  if S = '''' then Exit; Writeln(StrPas(PChar(S)));',
    'end;', '', 'end.');  CASES: array[0..13] of TColCase = (
    (L: 18; R: 'unused-local'; S: 9; E: 16), (L: 19; R: 'unused-local'; S: 3; E: 10),
    (L: 24; R: 'raise-in-finally'; S: 11; E: 16), (L: 28; R: 'raise-in-finally'; S: 5; E: 10),
    (L: 30; R: 'with-statement'; S: 9; E: 25), (L: 31; R: 'with-statement'; S: 3; E: 19),
    (L: 30; R: 'used-before-assignment'; S: 14; E: 0), (L: 31; R: 'used-before-assignment'; S: 8; E: 0),
    (L: 32; R: 'multiple-statements-per-line'; S: 17; E: 25), (L: 33; R: 'multiple-statements-per-line'; S: 11; E: 19),
    (L: 34; R: 'empty-except'; S: 13; E: 19), (L: 35; R: 'empty-except'; S: 7; E: 13),
    (L: 40; R: 'deprecated-rtl-function'; S: 38; E: 54), (L: 41; R: 'deprecated-rtl-function'; S: 32; E: 48));
  DFM_CASES: array[0..2] of TDfmCase = (
    (L: 3; K: 'dfm-type'; S: 20; E: 26; W: 'TLabel after the non-ASCII object name'),
    (L: 4; K: 'dfm-prop'; S: 15; E: 20; W: 'non-ASCII string value ends at its character column'),
    (L: 6; K: 'dfm-type'; S: 16; E: 23; W: 'control: TButton on an ASCII line'));
  MIN_FINDINGS = 10;

/// <summary>The unit text of the runner (the here-string: lines joined by LF, no trailing line end).</summary>
function UnitText: string;
begin
  Result:= '';
  for var I: Integer:= 0 to 42 do  // dl:ok large-magic-number@d68b, magic-literal@d68b -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    Result:= Result + (if I = 0 then '' else #10) + UNIT_LINES[I];
end;

/// <summary>The runner's WriteText: CRLF line ends, '~' become e-acute, bytes of the given encoding (no BOM).</summary>
procedure WriteText(const pPath, pText: string; pEnc: TEncoding);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllBytes(pPath, pEnc.GetBytes(pText.Replace(#13#10, #10).Replace(#10, #13#10).Replace('~', E_ACUTE)));
end;

/// <summary>The runner's ReadLines: the file decoded as Windows-1252 and split on CRLF.</summary>
function ReadLines(const pPath: string): TArray<string>;
begin
  Result:= TEncoding.GetEncoding(1252).GetString(TFile.ReadAllBytes(pPath)).Split([#13#10], TStringSplitOptions.None);  // dl:ok large-magic-number@195b, magic-literal@195b -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
end;

/// <summary>A JSON integer member (0 when absent), the runner's [int] cast.</summary>
function JInt(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  if pO is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
    if V <> nil then
      Result:= StrToIntDef(V.Value, 0);
  end;
end;

/// <summary>A JSON string member ('' when absent).</summary>
function JStr(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
    if V <> nil then
      Result:= V.Value;
  end;
end;

/// <summary>The elements of a JSON array member of an object.</summary>
function JArr(pO: TJSONValue; const pKey: string): TArray<TJSONValue>;
begin
  Result:= nil;
  if pO is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        Result:= Result + [E];
  end;
end;

/// <summary>The lines of the list that match a regex (case-insensitive as PowerShell -match), counted.</summary>
function CountMatch(const pLines: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pRx, [roIgnoreCase]) then
      Inc(Result);
end;

procedure TDLT4fs18BkCols2Test.SetupFixture;  // dl:ok cyclomatic-complexity@83d6 -- REVIEWED 2026-12-09 DTEST4F: sequential port of the runner's whole fixed script, one branch per runner check
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-bkcols2');
  var Cp1252: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@b502, magic-literal@b502 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
  var Utf8: TEncoding:= TUTF8Encoding.Create(False);
  try
    // ---- C: lint columns
    for var EncName: string in ['cp1252', 'utf8'] do
    begin
      var D: string:= Fx.P('c-' + EncName);
      var F: string:= TPath.Combine(D, 'uBk.pas');
      WriteText(F, UnitText, (if EncName = 'cp1252' then Cp1252 else Utf8));
      var Db: string:= TPath.Combine(D, 'c.sqlite');
      TT3.Go(Fx, ['index', D, '--db', Db]);
      var Raw: TDLProcResult:= TT3.Go(Fx, ['lint', F, '--db', Db, '--enable', 'magic-literal,multiple-statements-per-line,commented-out-code', '--json']);
      var All: TArray<TJSONValue>:= nil;
      var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(Raw.StdOut);
      try
        if Parsed is TJSONArray then
          for var E: TJSONValue in TJSONArray(Parsed) do
            All:= All + [E];
        FRec.Add('C0 (' + EncName + '): lint --json answered', Length(All) >= MIN_FINDINGS, 'count=' + IntToStr(Length(All)));
        for var C: TColCase in CASES do
        begin
          var Hit: TJSONValue:= nil;
          for var E: TJSONValue in All do
            if (Hit = nil) and (JInt(E, 'start_line') = C.L) and SameText(JStr(E, 'rule'), C.R) then
              Hit:= E;
          var Got: string:= (if Hit <> nil then IntToStr(JInt(Hit, 'start_col')) + '-' + IntToStr(JInt(Hit, 'end_col')) else 'none');
          var Ok: Boolean:= (Hit <> nil) and (JInt(Hit, 'start_col') = C.S) and ((C.E = 0) or (JInt(Hit, 'end_col') = C.E));
          var Want: string:= (if C.E = 0 then IntToStr(C.S) else IntToStr(C.S) + '-' + IntToStr(C.E));
          FRec.Add('C (' + EncName + ') ' + C.R + ' line ' + IntToStr(C.L) + ' at ' + Want, Ok, 'got ' + Got);
        end;
      finally
        Parsed.Free;
      end;
    end;

    // ---- F: fixers
    for var Rule: string in ['deprecated-rtl-function', 'multiple-statements-per-line'] do
    begin
      var D: string:= Fx.P('f-' + Rule);
      var F: string:= TPath.Combine(D, 'uBk.pas');
      WriteText(F, UnitText, Cp1252);
      var Db: string:= TPath.Combine(D, 'f.sqlite');
      TT3.Go(Fx, ['index', D, '--db', Db]);
      var O: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rule', Rule, '--enable', Rule, '--fix', '--apply', '--no-compile-gate', '--quiet']);
      var Ls: TArray<string>:= ReadLines(F);
      var Fixed: Boolean;
      if Rule = 'deprecated-rtl-function' then  // dl:ok ifthen-to-if-expression@c1f1 -- REVIEWED 2026-12-09 DTEST4F: IfThen kept for the runner-parallel readability of the ported expression
        Fixed:= (Length(Ls) > 40) and Ls[39].ToLower.EndsWith('writeln(string(pchar(s)));') and Ls[40].ToLower.EndsWith('writeln(string(pchar(s)));')  // dl:ok large-magic-number@ebd1, magic-literal@ebd1 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
      else
        Fixed:= (CountMatch(Ls, '^\s*L\.Clear;$') = 2) and (CountMatch(Ls, '^\s*Writeln\(StrPas') = 2);
      FRec.Add('F ' + Rule + ': the non-ASCII line and its ASCII twin are both fixed', Fixed, O.Both.Trim);
      var Marker: string:= '{' + E_ACUTE + E_ACUTE + E_ACUTE + '}';
      var Surv: Integer:= 0;
      for var L: string in Ls do
        if L.Contains(Marker) then
          Inc(Surv);
      FRec.Add('F ' + Rule + ': the non-ASCII text survives', Surv = 6, 'lines with the marker: ' + IntToStr(Surv));  // dl:ok magic-literal@f519 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    end;

    // ---- D: DFM index columns
    var DD: string:= Fx.P('dfm');
    WriteText(TPath.Combine(DD, 'uFrm.pas'), 'unit uFrm;'#10#10'interface'#10#10'uses Classes, Controls, StdCtrls, Forms;'#10#10'type'#10'  TFrm = class(TForm)'#10 +
      '    L~~~bel1: TLabel;'#10'    Btn1: TButton;'#10'    procedure Btn1Click(Sender: TObject);'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10 +
      'procedure TFrm.Btn1Click(Sender: TObject);'#10'begin'#10'end;'#10#10'end.', Cp1252);
    WriteText(TPath.Combine(DD, 'uFrm.dfm'), 'object Frm: TFrm'#10'  Caption = ''x'''#10'  object L~~~bel1: TLabel'#10'    Caption = ''~~~'''#10'  end'#10'  object Btn1: TButton'#10 +
      '    Caption = ''B'''#10'    OnClick = Btn1Click'#10'  end'#10'end', Cp1252);
    var DbD: string:= TPath.Combine(DD, 'd.sqlite');
    TT3.Go(Fx, ['index', DD, '--db', DbD]);
    var Q: string:= 'SELECT l.kind, l.text, l.start_line, l.start_col, l.end_col FROM string_literals l JOIN files f ON f.id = l.file_id WHERE f.path LIKE ''%.dfm'' ORDER BY l.start_line';
    var RowsD: TDLSqlResult:= TDLJson.Sql(TT3.Go(Fx, ['sql', '--db', DbD, '--query', Q, '--json']).StdOut);
    for var C: TDfmCase in DFM_CASES do
    begin
      var Row: Integer:= -1;
      for var I: Integer:= 0 to RowsD.RowCount - 1 do
        if (Row < 0) and (StrToIntDef(RowsD.Rows[I][2], 0) = C.L) and SameText(RowsD.Rows[I][0], C.K) then
          Row:= I;
      var Got: string:= (if Row >= 0 then RowsD.Rows[Row][3] + '-' + RowsD.Rows[Row][4] else 'none (rows=' + IntToStr(RowsD.RowCount) + ')');
      FRec.Add('D line ' + IntToStr(C.L) + ' ' + C.K + ' at ' + IntToStr(C.S) + '-' + IntToStr(C.E) + ': ' + C.W,
        (Row >= 0) and (StrToIntDef(RowsD.Rows[Row][3], 0) = C.S) and (StrToIntDef(RowsD.Rows[Row][4], 0) = C.E), 'got ' + Got);
    end;

    // ---- H: check-init
    var DH: string:= Fx.P('hb');
    Fx.CopyFixture('tests\fixtures\happens-before\handlers-order', 'hb');
    var Dpr: string:= TPath.Combine(DH, 'HandlersOrder.dpr');
    var T: string:= TFile.ReadAllText(Dpr).Replace('begin'#13#10'  Application.Initialize;',
      'var'#13#10'  PCfg: Pointer;'#13#10#13#10'begin'#13#10'  {~~~} PCfg:= @GCfg;'#13#10'  Application.Initialize;');
    WriteText(Dpr, T, Utf8);
    var Main: string:= TPath.Combine(DH, 'hoMain.pas');
    var Mt: string:= Cp1252.GetString(TFile.ReadAllBytes(Main)).Replace('  Tag:= GCfg;  // USE-CLICK', '  {~~~} Tag:= GCfg;  // USE-CLICK');
    WriteText(Main, Mt, Cp1252);
    var DbH: string:= TPath.Combine(DH, 'h.sqlite');
    TT3.Go(Fx, ['index', DH, '--db', DbH]);
    var JH: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['check-init', 'hoData.GCfg', '--db', DbH, '--json']).StdOut);
    try
      var UseLine: Integer:= 0;
      var MainLines: TArray<string>:= ReadLines(Main);
      for var I: Integer:= 0 to High(MainLines) do
        if (UseLine = 0) and (MainLines[I] = '  {' + E_ACUTE + E_ACUTE + E_ACUTE + '} Tag:= GCfg;  // USE-CLICK') then
          UseLine:= I + 1;
      var UseRefs: TArray<TJSONValue>:= nil;
      for var U: TJSONValue in JArr(JH, 'uses') do
        if SameText(ExtractFileName(JStr(U, 'file')), 'hoMain.pas') and (JInt(U, 'line') = UseLine) then
          UseRefs:= UseRefs + [U];
      FRec.Add('H1 the read after non-ASCII text (hoMain.pas:*) is at character column 15', (Length(UseRefs) = 1) and (JInt(UseRefs[0], 'col') = 15),  // dl:ok magic-literal@6ec0 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
        'line ' + IntToStr(UseLine) + ' got ' + (if Length(UseRefs) > 0 then IntToStr(JInt(UseRefs[0], 'col')) else 'none'));
      var Writers: TArray<TJSONValue>:= nil;
      for var W: TJSONValue in JArr(JH, 'writers') do
        if SameText(ExtractFileName(JStr(W, 'file')), 'HandlersOrder.dpr') and SameText(JStr(W, 'how'), 'address-of') then
          Writers:= Writers + [W];
      FRec.Add('H2 @GCfg after non-ASCII text in a UTF-8 .dpr is an address-of writer at character column 17', (Length(Writers) = 1) and (JInt(Writers[0], 'col') = 17),  // dl:ok large-magic-number@18c9, magic-literal@18c9 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
        'got ' + (if Length(Writers) > 0 then IntToStr(JInt(Writers[0], 'line')) + ':' + IntToStr(JInt(Writers[0], 'col')) else 'none'));
    finally
      JH.Free;
    end;
  finally
    Utf8.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs18BkCols2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18BkCols2Test.T1S18BkCols2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>All check ids of the runner in order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var Enc: string in ['cp1252', 'utf8'] do
  begin
    Result:= Result + ['C0 (' + Enc + '): lint --json answered'];
    for var C: TColCase in CASES do
      Result:= Result + ['C (' + Enc + ') ' + C.R + ' line ' + IntToStr(C.L) + ' at ' + (if C.E = 0 then IntToStr(C.S) else IntToStr(C.S) + '-' + IntToStr(C.E))];
  end;
  for var Rule: string in ['deprecated-rtl-function', 'multiple-statements-per-line'] do
    Result:= Result + ['F ' + Rule + ': the non-ASCII line and its ASCII twin are both fixed', 'F ' + Rule + ': the non-ASCII text survives'];
  for var C: TDfmCase in DFM_CASES do
    Result:= Result + ['D line ' + IntToStr(C.L) + ' ' + C.K + ' at ' + IntToStr(C.S) + '-' + IntToStr(C.E) + ': ' + C.W];
  Result:= Result + ['H1 the read after non-ASCII text (hoMain.pas:*) is at character column 15',
    'H2 @GCfg after non-ASCII text in a UTF-8 .dpr is an address-of writer at character column 17'];
end;

initialization
  TC4Registry.Add('T1S18BkCols2Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs18BkCols2Test);

end.
