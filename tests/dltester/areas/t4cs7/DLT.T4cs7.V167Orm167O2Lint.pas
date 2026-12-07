unit DLT.T4cs7.V167Orm167O2Lint;

/// <summary>Twin of run_v167_ORM167_O2_lint.ps1 (ORM167 ORMGEN7): the generator must produce correct code with zero linter messages. gen-orm + gen-dataservice + gen-orm-tests run over a fixture repository (every streamed type, an enumeration, TDate / TTime, no stored column, NULL / NOT NULL, a TDateTime key, WIDE with 130 columns, ENUS with an underscore enumeration column, KEYLESS without a key); the output is indexed with the stub units of tests\fieldrepo\ormgen into a scratch DB and lint-all runs with magic-literal, multiple-statements-per-line and commented-out-code switched on.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (the runner's catch-all 'no exception' check exists only on failure; a failed set-up leaves every test red as "never ran"). Spawned engine; the repository, generated code and DB live in a scratch folder. L1 no finding of the rules the emitter fixes; L2 every emitted dl:ok verifies (no stale / unused marker); L3 emitted names; P1 positive control (LintBad.pas fires magic-literal in the same run). Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_ORM167_O2_lint.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7V167Orm167O2LintTest = class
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
    procedure T4cs7Orm167O2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_GEN = 'the generators wrote the units';
  ID_L1 = 'L1 no finding of the rules the emitter fixes on a generated unit';
  ID_L2 = 'L2 every emitted dl:ok verifies (no stale / unused marker); WIDE (130 columns) marks its long routines, its SQL constants need none';
  ID_L3 = 'L3 emitted names: ReadCUSTSTATEByte / WriteCUSTSTATEByte stream CUST_STATEByte; unit uDIContainerConfig; KEYLESS key text is a plain string';
  ID_P1 = 'P1 positive control: LintBad.pas fires magic-literal in the same run';
  TABLES = 'BINALL,EN,DT,NOCOL,NUL,TKEY,WIDE,ENUS,KEYLESS';
  ENUM_TYPE = 'TOrderStatus';
  AS_STR = 'AsString';
  AS_INT = 'AsInteger';
  AS_BYTE = 'AsByte';
  TXT_FALSE = 'false';
  TXT_TRUE = 'true';
  GEN_TIMEOUT_MS = 900000;
  BIN_COLS: array[0..13] of array[0..2] of string = (('AMOUNT', 'TBcd', 'AsFMTBCD'), ('BIG', 'Int64', 'AsLargeInt'), ('BLOB', 'TBytes', 'AsBytes'),
    ('FLAG', 'Boolean', 'AsBoolean'), ('IMAGE', 'TABZMemoryStream', 'AsBlob'), ('LINES', 'TStringList', AS_STR), ('MOMENT', 'TDateTime', 'AsDateTime'),
    ('PIC', 'TPicture', 'AsBlob'), ('RATE', 'Double', 'AsFloat'), ('SMALL', 'SmallInt', 'AsSmallInt'), ('STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'),
    ('STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'), ('TINY', 'Byte', AS_BYTE), ('TITLE', 'string', AS_STR));

/// <summary>The runner's Field: the backup-text lines of one DL_FIELDS_INFO row.</summary>
procedure AddField(pLines: TStrings; const pTable, pName, pVarType, pAsType, pPk, pIsEnum, pEnumType: string; const pCalc: string = TXT_FALSE; const pNullFlag: string = '');  // dl:ok too-many-parameters@8f24 -- REVIEWED 2026-12-06 DTEST4C: one parameter per column of the runner Field helper (the backup text row of one field), transcribed 1:1
begin
  pLines.Add('[DL_FIELDS_INFO ' + pTable + '|' + pName + ']');
  pLines.Add('VISIBLE=true');
  pLines.Add('TRIGGERED=false');
  pLines.Add('BG_COLOR=false');
  pLines.Add('FG_COLOR=false');
  pLines.Add('UNIQUE_FLAG=false');
  pLines.Add('FIELD_KIND=1');
  pLines.Add('PRIMARY_KEY=' + pPk);
  pLines.Add('CUSTOM_TYPE=false');
  pLines.Add('ISCALCULATED=' + pCalc);
  pLines.Add('ISLOOKUP=false');
  pLines.Add('ISENUM=' + pIsEnum);
  pLines.Add('VAR_TYPE=' + pVarType);
  pLines.Add('FIELD_AS_TYPE=' + pAsType);
  if pEnumType <> '' then
    pLines.Add('ENUMTYPE=' + pEnumType);
  if pNullFlag <> '' then
    pLines.Add('NULL_FLAG=' + pNullFlag);
  pLines.Add('');
end;

/// <summary>The fixture repository of the runner as backup text: the empty repository's backup with the field rows added.</summary>
function FixtureText(const pBackup: TArray<string>): string;
begin
  var Rows: TStringList:= TStringList.Create;
  try
    AddField(Rows, 'BINALL', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '');
    AddField(Rows, 'BINALL', 'STATUS', ENUM_TYPE, AS_BYTE, TXT_FALSE, TXT_TRUE, ENUM_TYPE);
    for var I: Integer:= 0 to High(BIN_COLS) do
      AddField(Rows, 'BINALL', BIN_COLS[I][0], BIN_COLS[I][1], BIN_COLS[I][2], TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'EN', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '');
    AddField(Rows, 'EN', 'STATUS', ENUM_TYPE, AS_BYTE, TXT_FALSE, TXT_TRUE, ENUM_TYPE);
    AddField(Rows, 'DT', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '');
    AddField(Rows, 'DT', 'CLOCK', 'TTime', 'AsTime', TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'DT', 'DAY', 'TDate', 'AsDate', TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'NOCOL', 'ONLYCALC', 'string', AS_STR, TXT_FALSE, TXT_FALSE, '', TXT_TRUE);
    AddField(Rows, 'NUL', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '', TXT_FALSE, '1');
    AddField(Rows, 'NUL', 'SEEN', 'TDateTime', 'AsDateTime', TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'NUL', 'NAME', 'string', AS_STR, TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'NUL', 'QTY', 'Integer', AS_INT, TXT_FALSE, TXT_FALSE, '', TXT_FALSE, '1');
    AddField(Rows, 'NUL', 'STATUS', ENUM_TYPE, AS_BYTE, TXT_FALSE, TXT_TRUE, ENUM_TYPE);
    AddField(Rows, 'TKEY', 'STAMP', 'TDateTime', 'AsDateTime', TXT_TRUE, TXT_FALSE, '');
    AddField(Rows, 'TKEY', 'VAL', 'Integer', AS_INT, TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'WIDE', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '');
    for var I: Integer:= 1 to 130 do  // dl:ok large-magic-number@d885, magic-literal@d885 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      AddField(Rows, 'WIDE', Format('COLUMN_%.3d', [I]), 'Integer', AS_INT, TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'ENUS', 'ID', 'Integer', AS_INT, TXT_TRUE, TXT_FALSE, '');
    AddField(Rows, 'ENUS', 'CUST_STATE', ENUM_TYPE, AS_BYTE, TXT_FALSE, TXT_TRUE, ENUM_TYPE);
    AddField(Rows, 'KEYLESS', 'NOTE', 'string', AS_STR, TXT_FALSE, TXT_FALSE, '');
    AddField(Rows, 'KEYLESS', 'QTY', 'Integer', AS_INT, TXT_FALSE, TXT_FALSE, '');
    var Count: Integer:= 0;
    for var L: string in Rows do
      if L.StartsWith('[DL_FIELDS_INFO ') then
        Inc(Count);
    var OutL: TStringList:= TStringList.Create;
    try
      for var L: string in pBackup do
      begin
        var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$');
        if L = '#end DL_FIELDS_INFO 0' then
        begin
          OutL.AddStrings(Rows);
          OutL.Add('#end DL_FIELDS_INFO ' + IntToStr(Count));
        end
        else if M.Success then
        begin
          OutL.Add('[DL_META schema_read_at_utc]');
          OutL.Add('META_VALUE=2026-12-06T00:00:00Z');
          OutL.Add('');
          OutL.Add('#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1));
        end
        else
          OutL.Add(L);
      end;
      OutL.LineBreak:= #10;
      Result:= OutL.Text;
    finally
      OutL.Free;
    end;
  finally
    Rows.Free;
  end;
  var Sw: TMatch:= TRegEx.Match(Result, '(?s)(\[DL_META schema_version\].*?'#10#10')(\[DL_META schema_read_at_utc\].*?'#10#10')');
  if Sw.Success then
    Result:= Result.Replace(Sw.Value, Sw.Groups[2].Value + Sw.Groups[1].Value);
end;

/// <summary>Copies the .pas / .PAS files of a folder into another and appends their names to a list.</summary>
procedure CollectUnits(const pFrom, pTo: string; pNames: TList<string>);
begin
  for var F: string in TDirectory.GetFiles(pFrom) do
    if SameText(TPath.GetExtension(F), '.pas') then
    begin
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
      pNames.Add(TPath.GetFileName(F));
    end;
end;

procedure TDLT4cs7V167Orm167O2LintTest.SetupFixture;
const
  FIXED: array[0..12] of string = ('format-string-not-formatted', 'method-pascalcase', 'float-equality-comparison', 'unreadable-literal',
    'boolean-expression-complexity', 'sql-injection-concat', 'line-too-long', 'magic-literal', 'large-magic-number', 'unit-name-matches-file',
    'method-too-long', 'trailing-whitespace', 'negated-condition-with-else');
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7orm167o2');
  var Names: TList<string>:= TList<string>.Create;
  try
    var Empty: string:= Fx.P('r.empty.dlrepo');
    var Bk: string:= Fx.P('r.empty.txt');
    TT3.Go(Fx, ['repo', 'init', '--repo', Empty]);
    TT3.Go(Fx, ['repo', 'backup', '--repo', Empty, '--output', Bk]);
    var Fix: string:= Fx.P('r.txt');
    TFile.WriteAllText(Fix, FixtureText(TFile.ReadAllLines(Bk, TEncoding.UTF8)), TUTF8Encoding.Create(False));
    var Rp: string:= Fx.P('r.dlrepo');
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'restore', '--repo', Rp, '--in', Fix]);
    if R.ExitCode <> 0 then
      Exit;  // a failed set-up leaves every test red as "never ran"
    var All: string:= Fx.P('all');
    var Orm: string:= Fx.P('orm');
    var Srv: string:= Fx.P('srv');
    var Cli: string:= Fx.P('cli');
    var Td: string:= Fx.P('tests');
    for var D: string in [All, Orm, Srv, Cli, Td] do
      TDirectory.CreateDirectory(D);
    TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', Orm, '--table', TABLES, '--apply', '--no-backup', '--no-manifest'], False, GEN_TIMEOUT_MS);
    TT3.Go(Fx, ['repo', 'gen-dataservice', '--repo', Rp, '--server-dir', Srv, '--client-dir', Cli, '--code-dir', Orm, '--table', TABLES, '--apply', '--no-backup', '--no-manifest'], False, GEN_TIMEOUT_MS);
    TT3.Go(Fx, ['repo', 'gen-orm-tests', '--repo', Rp, '--tests-dir', Td, '--table', TABLES, '--apply', '--no-backup', '--no-manifest'], False, GEN_TIMEOUT_MS);
    for var D: string in [Orm, Srv, Cli, Td] do
      CollectUnits(D, All, Names);
    var Generated: TArray<string>:= Names.ToArray;
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fieldrepo\ormgen'), '*.pas') do
      if not SameText(TPath.GetFileName(F), 'uFixtureRegistry.pas') then
        TFile.Copy(F, TPath.Combine(All, TPath.GetFileName(F)), True);
    FRec.Add(ID_GEN, (Names.Count >= 40) and MatchText('Test.ServerLoad.WIDE.pas', Generated) and MatchText('uKEYLESS_CLIENT.PAS', Generated), string.Join(', ', Generated));  // dl:ok large-magic-number@0011, magic-literal@0011 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins

    var Db: string:= Fx.P('o2.sqlite');
    R:= TT3.Go(Fx, ['index', All, '--db', Db], False, GEN_TIMEOUT_MS);
    if R.ExitCode <> 0 then
      Exit;
    R:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', TDLPaths.Repo('drag-lint-lint.json'), '--enable', 'magic-literal,multiple-statements-per-line,commented-out-code', '--json'], False, GEN_TIMEOUT_MS);
    var Finds: TArray<TTwinFind>:= TTwinKit.FindsOf(R.StdOut);
    var L1: string:= '';
    var L2: string:= '';
    var P1: Integer:= 0;
    for var F: TTwinFind in Finds do
    begin
      if MatchText(F.FileName, Generated) then
      begin
        if MatchText(F.Rule, FIXED) or (SameText(F.Rule, 'unused-public-symbol') and F.FileName.StartsWith('Test.', True)) then
          L1:= L1 + (if L1 = '' then '' else ' | ') + F.Rule + ' ' + F.FileName + ':' + IntToStr(F.Line);
        if MatchText(F.Rule, ['review-marker-stale', 'review-marker-unused']) then
          L2:= L2 + (if L2 = '' then '' else ' | ') + F.Rule + ' ' + F.FileName + ':' + IntToStr(F.Line);
      end;
      if SameText(F.FileName, 'LintBad.pas') and (F.Rule = 'magic-literal') then
        Inc(P1);
    end;
    FRec.Add(ID_L1, L1 = '', L1);
    var Wide: string:= TFile.ReadAllText(TPath.Combine(Td, 'Test.ServerLoad.WIDE.pas'), TEncoding.ANSI);
    var WideObj: string:= TFile.ReadAllText(TPath.Combine(Td, 'Test.BinRoundTrip.WIDE.pas'), TEncoding.ANSI);
    FRec.Add(ID_L2, (L2 = '') and (TRegEx.Matches(WideObj, '// dl:ok method-too-long@[0-9a-f]{4} -- ').Count >= 1) and not TRegEx.IsMatch(Wide, 'dl:ok', [roIgnoreCase]), L2);
    var Ue: string:= TFile.ReadAllText(TPath.Combine(Orm, 'uENUS.PAS'), TEncoding.ANSI);
    var Di: string:= TFile.ReadAllText(TPath.Combine(Srv, 'uDIContainerConfig.PAS'), TEncoding.ANSI);
    var Kc: string:= TFile.ReadAllText(TPath.Combine(Cli, 'uKEYLESS_CLIENT.PAS'), TEncoding.ANSI);
    FRec.Add(ID_L3, Ue.Contains('procedure ReadCUSTSTATEByte(pReader: TReader);')
      and Ue.Contains('pFiler.DefineProperty(''CUST_STATEByte'', ReadCUSTSTATEByte, WriteCUSTSTATEByte, True);')
      and TRegEx.IsMatch(Di, '(?mi)^unit uDIContainerConfig;') and Kc.Contains('    ''TABLE=KEYLESS|'');')
      and not TRegEx.IsMatch(Kc, 'Format\(''[^%'']*'', \[\]\)', [roIgnoreCase]), 'emitted names differ');
    FRec.Add(ID_P1, P1 > 0, 'LintBad.pas magic-literal findings: ' + IntToStr(P1));
  finally
    Names.Free;
    Fx.Free;
  end;
end;

procedure TDLT4cs7V167Orm167O2LintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7V167Orm167O2LintTest.T4cs7Orm167O2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7Orm167O2Check', [ID_GEN, ID_L1, ID_L2, ID_L3, ID_P1]);
  TDUnitX.RegisterTestFixture(TDLT4cs7V167Orm167O2LintTest);

end.
