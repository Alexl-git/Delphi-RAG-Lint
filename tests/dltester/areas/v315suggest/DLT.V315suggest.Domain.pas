unit DLT.V315suggest.Domain;

/// <summary>2.18: `repo suggest-by-domain`: a display format, an edit format and an alignment taken from the other fields of the same
/// database domain: when they are offered, when only shown, and what is written and taken back.</summary>
/// <remarks>Spec: docs\wiki\repo-suggest-by-domain.md. Category v315suggest.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.NameSuggest,
  DLT.Engine;

type
  /// <summary>DRagLint.FieldRepo.NameSuggest.DomainSuggestions, in process.</summary>
  [TestFixture]
  [Category('v315suggest')]
  TDLV318DomainRuleTest = class
  strict private
    FColumns: TArray<TNsColumn>;
    procedure Add(const pTable, pFormat: string; const pDomain: string = 'D_DURATION'; pCount: Integer = 1);
    function Rows: string;
  public
    /// <summary>The column NEWTAB.V of D_DURATION without a format.</summary>
    [Setup] procedure Setup;
    /// <summary>At least two values, at least 80 % the same, half of the domain's fields: one offered row.</summary>
    [Test] procedure R1_Agree;
    /// <summary>Less than 80 % agree: every value is shown, none is offered.</summary>
    [Test] procedure R2_DoNotAgree;
    /// <summary>One value only: shown, not offered.</summary>
    [Test] procedure R3_SingleValue;
    /// <summary>Agreeing values in less than half of the domain's fields are only shown.</summary>
    [Test] procedure R4_FewStateOne;
    /// <summary>A field with a value or with a decided property gets no row; a view is no evidence; a column without a domain or with a
    /// system domain is left alone.</summary>
    [Test] procedure R5_NoRow;
    /// <summary>Edit format and alignment follow the same rule; the note names the domain and the counts.</summary>
    [Test] procedure R6_AllThree;
  end;

  /// <summary>The command.</summary>
  [TestFixture]
  [Category('v315suggest')]
  TDLV318DomainCommandTest = class
  strict private
    FDir: string;
    FRepo: string;
    function Run(const pMore: array of string): TDLRunResult;
    function Select(const pLines: string): TDLRunResult;
    function Value(const pSql: string): string;
    procedure Exec(const pSql: string);
    function Dump: string;
  public
    /// <summary>Three tables agree on the format and the alignment of D_DURATION; NEWTAB has none.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The plan offers and writes nothing; --apply alone is refused.</summary>
    [Test] procedure P1_Plan;
    /// <summary>--select writes the chosen values with their source; a typed value stays.</summary>
    [Test] procedure A1_Select;
    /// <summary>--undo gives the run back; suggest-by-name --undo does not take it.</summary>
    [Test] procedure U1_Undo;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.TextBackup,
  DLT.WorkDir;

const
  NL = #13#10;
  HOUR = 'hh:nn';
  NEW_ROW = ' FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''NEWTAB'' AND "FIELD_NAME" = ''V''';

procedure TDLV318DomainRuleTest.Setup;
begin
  FColumns := nil;
  Add('NEWTAB', '');
end;

procedure TDLV318DomainRuleTest.Add(const pTable, pFormat, pDomain: string; pCount: Integer);
var
  VColumn: TNsColumn;
  VI: Integer;
begin
  for VI := 1 to pCount do
  begin
    VColumn := Default(TNsColumn);
    VColumn.TableName := pTable;
    VColumn.FieldName := if pCount = 1 then 'V' else 'V' + VI.ToString;
    VColumn.DomainName := pDomain;
    VColumn.DisplayFormat := pFormat;
    FColumns := FColumns + [VColumn];
  end;
end;

{ The rows for NEWTAB: `value:tables`, a star for an offer. }
function TDLV318DomainRuleTest.Rows: string;
var
  VRow: TNsRow;
  VFilter: TNsFilter;
begin
  VFilter := Default(TNsFilter);
  VFilter.Tables := ['NEWTAB'];
  Result := '';
  for VRow in DomainSuggestions(FColumns, VFilter) do
    Result := Result + (if Result = '' then '' else ' ') + (if VRow.Offer then '*' else '') + VRow.Value + ':' +
      string.Join(',', VRow.Tables);
end;

procedure TDLV318DomainRuleTest.R1_Agree;
begin
  Add('A', HOUR, 'D_DURATION', 4);
  Add('B', '0.##');
  Assert.AreEqual('*hh:nn:A', Rows, '4 of 5 = 80 %, 5 of 6 fields state one');
end;

procedure TDLV318DomainRuleTest.R2_DoNotAgree;
begin
  Add('A', HOUR, 'D_DURATION', 3);
  Add('B', '0.##');
  Assert.AreEqual('hh:nn:A 0.##:B', Rows, '3 of 4 = 75 %');
end;

procedure TDLV318DomainRuleTest.R3_SingleValue;
begin
  Add('A', HOUR);
  Assert.AreEqual('hh:nn:A', Rows);
end;

procedure TDLV318DomainRuleTest.R4_FewStateOne;
begin
  Add('A', '#', 'D_DURATION', 4);
  Add('B', '', 'D_DURATION', 5);
  Assert.Contains(Rows, '#:A');
  Assert.DoesNotContain(Rows, '*', '4 of 10 fields');
end;

procedure TDLV318DomainRuleTest.R5_NoRow;
begin
  Add('A', HOUR, 'D_DURATION', 3);
  FColumns[0].DisplayFormat := '0.##';
  Assert.AreEqual('', Rows, 'typed');
  FColumns[0].DisplayFormat := '';
  FColumns[0].Decided := [nspDisplayFormat];
  Assert.AreEqual('', Rows, 'decided to be empty');
  FColumns := nil;
  Add('NEWTAB', '');
  Add('W', HOUR, 'D_DURATION', 3);
  for var VI := 1 to High(FColumns) do
    FColumns[VI].IsView := True;
  Assert.AreEqual('', Rows, 'a view is no evidence');
  FColumns := nil;
  Add('NEWTAB', '', '');
  Add('A', HOUR, '', 3);
  Add('NEWTAB', '', 'RDB$12');
  Add('B', HOUR, 'RDB$12', 3);
  Assert.AreEqual('', Rows, 'no domain of its own');
end;

procedure TDLV318DomainRuleTest.R6_AllThree;
var
  VRows: TArray<TNsRow>;
  VFilter: TNsFilter;
begin
  Add('A', '', 'D_DURATION', 2);
  FColumns[1].EditFormat := '!90:00;1';
  FColumns[2].EditFormat := '!90:00;1';
  FColumns[1].Alignment := '1';
  FColumns[2].Alignment := '1';
  VFilter := Default(TNsFilter);
  VFilter.Tables := ['NEWTAB'];
  VRows := DomainSuggestions(FColumns, VFilter);
  Assert.AreEqual<Integer>(2, Length(VRows));
  Assert.AreEqual('EDIT_FORMAT', VRows[0].PropName);
  Assert.AreEqual('ALIGNMENT', VRows[1].PropName);
  Assert.AreEqual('1', VRows[1].Value);
  Assert.AreEqual('offered: 2 of 2 values in domain D_DURATION agree, 2 of 3 fields have one: A', VRows[0].Note);
  Assert.AreEqual<Integer>(0, Length(NameSuggestions(FColumns, VFilter)), 'suggest-by-name still suggests no format');
end;

procedure TDLV318DomainCommandTest.Setup;

  procedure Column(const pTable, pFormat, pAlign: string);
  begin
    Exec(Format('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_TYPE", "DOMAIN_NAME", "DISPLAY_FORMAT", ' +
      '"ALIGNMENT") VALUES (''%s'', ''V'', 8, ''D_DURATION'', %s, %s)', [pTable, pFormat, pAlign]));
  end;

begin
  FDir := TDLWorkDir.New('v318domain');
  FRepo := TPath.Combine(FDir, 'x.dlrepo');
  CreateRepository(FRepo, REPO_SCHEMA_VERSION);
  Column('A', '''hh:nn''', '1');
  Column('B', '''hh:nn''', '1');
  Column('C', '''hh:nn''', 'NULL');
  Column('NEWTAB', '''''', 'NULL');
end;

procedure TDLV318DomainCommandTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV318DomainCommandTest.Exec(const pSql: string);
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL(pSql);
  finally
    VConn.Free;
  end;
end;

function TDLV318DomainCommandTest.Value(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := VarToStr(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

function TDLV318DomainCommandTest.Dump: string;
var
  VConn: TFDConnection;
  VFile, VLine: string;
begin
  VFile := TPath.Combine(FDir, 'dump.txt');
  VConn := OpenRepository(FRepo, True);
  try
    BackupRepository(VConn, VFile);
  finally
    VConn.Free;
  end;
  Result := '';
  for VLine in TFile.ReadAllLines(VFile) do
    if not VLine.StartsWith('#') then // the header has the time
      Result := Result + VLine + NL;
  TFile.Delete(VFile);
end;

function TDLV318DomainCommandTest.Run(const pMore: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  if (Length(pMore) = 0) or pMore[0].StartsWith('--') then
    VArgs := VArgs + ['suggest-by-domain'];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs + ['--repo', FRepo], FDir);
end;

function TDLV318DomainCommandTest.Select(const pLines: string): TDLRunResult;
var
  VFile, VLine, VPlan: string;
begin
  VPlan := '';
  for VLine in Run([]).StdOut.Split([NL]) do
    if VLine.StartsWith('# plan ') then
      VPlan := VLine;
  VFile := TPath.Combine(FDir, 'chosen.txt');
  TFile.WriteAllText(VFile, VPlan + NL + pLines);
  Result := Run(['--select', VFile]);
end;

procedure TDLV318DomainCommandTest.P1_Plan;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  VBefore := Dump;
  VR := Run([]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, '3 values offered, 0 only shown');
  Assert.Contains(VR.StdOut, '[2] update DL_FIELDS_INFO NEWTAB|V DISPLAY_FORMAT:  -> hh:nn' + NL +
    '  offered: 3 of 3 values in domain D_DURATION agree, 3 of 4 fields have one: A, B, C');
  Assert.Contains(VR.StdOut, 'NEWTAB|V ALIGNMENT:  -> 1');
  Assert.Contains(VR.StdOut, 'dry run: nothing written');
  VR := Run(['--apply']);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.AreEqual(VBefore, Dump);
end;

procedure TDLV318DomainCommandTest.A1_Select;
var
  VR: TDLRunResult;
begin
  VR := Select('all');
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(HOUR, Value('SELECT "DISPLAY_FORMAT"' + NEW_ROW));
  Assert.AreEqual('integer|1', Value('SELECT typeof("ALIGNMENT") || ''|'' || "ALIGNMENT"' + NEW_ROW));
  Assert.AreEqual('domain|domain D_DURATION: A, B, C|3', Value('SELECT "ORIGIN_KIND" || ''|'' || "ORIGIN" || ''|'' || "VOTES" FROM ' +
    '"DL_FIELD_PROVENANCE" WHERE "PROPERTY" = ''DISPLAY_FORMAT'''));
  Exec('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_FORMAT" = ''0.##'' WHERE "TABLE_NAME" = ''NEWTAB''');
  Assert.DoesNotContain(Run([]).StdOut, 'NEWTAB', 'a typed value gets no row');
end;

procedure TDLV318DomainCommandTest.U1_Undo;
var
  VStart: string;
  VR: TDLRunResult;
begin
  VStart := Dump;
  Assert.AreEqual<Integer>(0, Select('all').ExitCode);
  VR := Run(['suggest-by-name', '--undo']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  VR := Run(['--undo']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, 'taken back: NEWTAB|V|DISPLAY_FORMAT "hh:nn"');
  Assert.AreEqual(VStart, Dump);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318DomainRuleTest);
  TDUnitX.RegisterTestFixture(TDLV318DomainCommandTest);

end.
