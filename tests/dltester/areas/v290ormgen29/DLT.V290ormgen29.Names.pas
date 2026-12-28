unit DLT.V290ormgen29.Names;

/// <summary>2.9: tables and columns whose names are no Delphi names, or hide a name the generated code uses.</summary>
/// <remarks>fixture\names.sql: HIDES has the names of the run-time library the generated classes use, PAIR a column X beside FX,
/// "order line" small letters, blanks and other characters, ONE_BYTE one byte in every kind of OCTETS column. Category v290ormgen29.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.T2c4.Common, DLT.Process;

type
  /// <summary>Generated units for such names.</summary>
  [TestFixture]
  [Category('v290ormgen29')]
  TDLV290OrmNames = class
  strict private
    FFx: TC4Fx;
    FSetupError: string;
    procedure Good(const pArgs: TArray<string>);
    procedure Seed(const pRepo, pScript: string);
    procedure TypeAsByte(const pRepo: string);
    procedure Units(const pDir: string; const pExtra: TArray<string>; const pRepo: string);
    procedure MakeModified;
    function Refused(const pName, pScript, pTable: string): string;
    function TextOutput(const pArgs: TArray<string>): string;
  public
    /// <summary>Generates the units of names.sql in both stream forms, and the tests.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The units compile for Win64, and a program saves, loads, copies and streams a value in every column.</summary>
    [Test] procedure ProgramSavesAndLoads;
    /// <summary>The same program compiles for Win32.</summary>
    [Test] procedure CompilesForWin32;
    /// <summary>The units with both stream forms, the client and server units and the generated tests compile.</summary>
    [Test] procedure BothFormsAndTestsCompile;
    /// <summary>update-orm changes nothing in the units it has just written.</summary>
    [Test] procedure UpdateChangesNothing;
    /// <summary>A sequence of a table with such a name is taken from the repository, in quotes.</summary>
    [Test] procedure SequenceIsTheOneOfTheRepository;
    /// <summary>A repository that never read a schema was filled by hand: its small letters say nothing about the database, and the
    /// SQL has the name as before 2.9.</summary>
    [Test] procedure SmallLettersOfAHandWrittenRepositoryStayBare;
    /// <summary>A name no class can be written for is refused with the name of the column or table, and no unit is written.</summary>
    [Test] procedure ImpossibleNamesAreRefused;
    /// <summary>The property of a column MODIFIED or FMODIFIED has the name MODIFIED_2 or FMODIFIED_2, whatever its type: the names without
    /// the number belong to the change flag of the base class. The row, server and client units compile in both stream forms.</summary>
    [Test] procedure ModifiedColumnsCompile;
    /// <summary>On Firebird: a column MODIFIED or FMODIFIED keeps the value it was given, False and True, through the setter of another
    /// column, Save, Load and Assign, and the change flag is set by a setter and cleared by Save and Load.</summary>
    [Test] procedure ModifiedColumnIsSavedAsGiven;
    /// <summary>update-orm gives the units of 2.8.0 (fixture\?LATER-2.8.0.txt) the new names; a second run changes nothing, and read-orm
    /// offers nothing.</summary>
    [Test] procedure OldModifiedUnitsAreUpdated;
    /// <summary>A binding that only the unit of a keyword column has (OR: Obj.&amp;OR, &amp;fOR) is not taken away by update-orm.</summary>
    /// <param name="pBinding">What the domain of the column is bound with.</param>
    [Test]
    [TestCase('save', 'save=uMine.SaveDay')]
    [TestCase('reset', 'reset=uMine.NoDay')]
    procedure KeywordColumnKeepsItsBinding(const pBinding: string);
    /// <summary>CodeOnly blanks comments, directives and literals and keeps the length, also when one has no end.</summary>
    [Test]
    [TestCase('line', 'a // b|a ####', '|')]
    [TestCase('line and more', 'a // b' + #10 + 'c|a ####' + #10 + 'c', '|')]
    [TestCase('brace', 'a{b}c|a###c', '|')]
    [TestCase('brace without end', 'a{bc|a###', '|')]
    [TestCase('star', 'a(*b*)c|a#####c', '|')]
    [TestCase('star without end', 'a(*bc|a####', '|')]
    [TestCase('star and bracket', 'a(*)b*)c|a######c', '|')]
    [TestCase('literal', 'a''//''c|a####c', '|')]
    procedure CodeOnlyKeepsTheLength(const pText, pExpected: string);
    /// <summary>The generated units have no finding of nil-comparison or inline-declaration-explicit-type.</summary>
    [Test] procedure UnitsAreLintClean;
    /// <summary>Regions without a hash that hold the lines of the templates before 2.9 are brought up to date; a line changed by hand
    /// keeps its region.</summary>
    [Test] procedure OldTemplateLinesAreUpdated;
  end;

implementation

uses
  System.IOUtils, System.RegularExpressions, System.SysUtils, DRagLint.FieldRepo.OrmUses, DLT.Paths, DLT.T3s1.Common, DLT.V270ormbin27.Common;

const
  FIXTURE = 'tests\dltester\areas\v290ormgen29\fixture\';
  SCHEMA = 'names.sql';
  REPO = 'names.dlrepo';
  BINARY_DIR = 'orm';
  BOTH_DIR = 'both';
  MSG_LEN = 2500;
  TABLES = 'HIDES,HIDES2,LENGTHS,PAIR,Order_line,Zone_log,ONE_BYTE';

procedure TDLV290OrmNames.Good(const pArgs: TArray<string>);
begin
  var All: TArray<string>:= ['repo'];
  var R: TDLProcResult:= TT3.Go(FFx, All + pArgs);
  Assert.AreEqual(0, Integer(R.ExitCode), string.Join(' ', pArgs) + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV290OrmNames.Seed(const pRepo, pScript: string);
begin
  Good(['init', '--repo', FFx.P(pRepo)]);
  Good(['seed-fb', '--repo', FFx.P(pRepo), '--ddl', FFx.P(pScript), '--apply']);
end;

{ the columns of ONE_BYTE as Byte, whatever the import made of them }
procedure TDLV290OrmNames.TypeAsByte(const pRepo: string);
begin
  Good(['backup', '--repo', FFx.P(pRepo), '--output', FFx.P('names.txt')]);
  var Text: string:= FFx.Text('names.txt');
  var VarType: TRegEx:= TRegEx.Create('(?m)^VAR_TYPE=[^\r\n]*');
  var AsType: TRegEx:= TRegEx.Create('(?m)^FIELD_AS_TYPE=[^\r\n]*');
  for var Column: string in ['K', 'VB', 'VC', 'FB'] do
  begin
    var Row: TMatch:= TRegEx.Match(Text, '(?s)\[DL_FIELDS_INFO ONE_BYTE\|' + Column + '\].*?\n\r?\n');
    Assert.IsTrue(Row.Success, 'ONE_BYTE.' + Column + ' is not in the backup');
    var Typed: string:= AsType.Replace(VarType.Replace(Row.Value, 'VAR_TYPE=Byte'), 'FIELD_AS_TYPE=AsByte');
    Text:= Text.Replace(Row.Value, Typed);
  end;
  TFile.WriteAllText(FFx.P('names.txt'), Text);
  TFile.Delete(FFx.P(pRepo));
  Good(['restore', '--repo', FFx.P(pRepo), '--in', FFx.P('names.txt')]);
end;

procedure TDLV290OrmNames.Units(const pDir: string; const pExtra: TArray<string>; const pRepo: string);
begin
  TDirectory.CreateDirectory(FFx.P(pDir));
  Good(['gen-orm', '--repo', FFx.P(pRepo), '--code-dir', FFx.P(pDir), '--apply'] + pExtra);
  Good(['gen-dataservice', '--repo', FFx.P(pRepo), '--code-dir', FFx.P(pDir), '--server-dir', FFx.P(pDir), '--client-dir', FFx.P(pDir), '--apply'] + pExtra);
end;

procedure TDLV290OrmNames.SetupFixture;
begin
  try
    FFx:= TC4Fx.Create('v290ormnames');
    for var Name: string in [SCHEMA, 'Names.dpr.txt'] do
      FFx.Put(Name.Replace('.txt', ''), TFile.ReadAllText(TDLPaths.Repo(FIXTURE + Name)));
    Seed(REPO, SCHEMA);
    TypeAsByte(REPO);
    Units(BINARY_DIR, ['--base-units', 'on'], REPO);
    Units(BOTH_DIR, ['--stream-form', 'both'], REPO);
    Good(['gen-orm-tests', '--repo', FFx.P(REPO), '--tests-dir', FFx.P(BOTH_DIR), '--stream-form', 'both', '--apply']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-25 v290 ORMGEN29: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV290OrmNames.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290OrmNames.ProgramSavesAndLoads;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Names', FFx.P(BINARY_DIR), 'out'), 1, MSG_LEN));
  var Output: string:= StartOnFirebird(FFx, 'out', 'Names', SCHEMA);
  { control: every column takes part }
  Assert.Contains(Output, 'line columns 17');
  Assert.Contains(Output, 'pair columns 11');
  Assert.Contains(Output, 'one byte, loaded: ok');
  Assert.IsFalse(Output.Contains('FAILED'), Output);
end;

procedure TDLV290OrmNames.CompilesForWin32;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN32_BITS, 'Names', FFx.P(BINARY_DIR), 'out32'), 1, MSG_LEN));
end;

procedure TDLV290OrmNames.BothFormsAndTestsCompile;
const
  STUB_DIR = 'tests\fieldrepo\ormgen';
  DUNITX_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\DUnitX';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Names: TArray<string>:= nil;
  for var Table: string in TABLES.Split([',']) do
    Names:= Names + [Format('u%0:s_CLIENT, u%0:s_SERVER, Test.BinRoundTrip.%0:s', [Table])];
  FFx.Put('Both.dpr', 'program Both;' + sLineBreak + 'uses ' + string.Join(', ', Names) + ';' + sLineBreak + 'begin' + sLineBreak + 'end.');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Both', string.Join(';', [FFx.P(BOTH_DIR), TDLPaths.Repo(STUB_DIR), DUNITX_DIR]),
    'outboth'), 1, MSG_LEN));
end;

procedure TDLV290OrmNames.UpdateChangesNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var Dir: string in [BINARY_DIR, BOTH_DIR] do
  begin
    var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(Dir), '--server-dir', FFx.P(Dir),
      '--client-dir', FFx.P(Dir)];
    if Dir = BINARY_DIR then
      Args:= Args + ['--base-units', 'on'];
    var R: TDLProcResult:= TT3.Go(FFx, Args);
    Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(R.Both.Contains(Format(' 0 changed, %d unchanged', [Length(TABLES.Split([','])) * (if Dir = BINARY_DIR then 3 else 4)])), Copy(R.Both, 1, MSG_LEN));
    Assert.IsFalse(R.Both.Contains('REFUSED'), Copy(R.Both, 1, MSG_LEN));
  end;
end;

procedure TDLV290OrmNames.SequenceIsTheOneOfTheRepository;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FFx.Put('seq.sql', 'CREATE SEQUENCE "my numbers"; CREATE TABLE "log" ("id" BIGINT NOT NULL, CONSTRAINT PK_LOG PRIMARY KEY ("id"));');
  Seed('seq.dlrepo', 'seq.sql');
  Good(['backup', '--repo', FFx.P('seq.dlrepo'), '--output', FFx.P('seq.txt')]);
  var Text: string:= FFx.Text('seq.txt');
  var Row: TMatch:= TRegEx.Match(Text, '\[DL_FIELDS_INFO log\|id\]\r?\n');
  Assert.IsTrue(Row.Success, 'log.id is not in the backup');
  Text:= TRegEx.Replace(Text, '(?m)^SEQUENCE_NAME=.*\n', '');
  TFile.WriteAllText(FFx.P('seq.txt'), Text.Replace(Row.Value, Row.Value + 'SEQUENCE_NAME=my numbers'#10));
  TFile.Delete(FFx.P('seq.dlrepo'));
  Good(['restore', '--repo', FFx.P('seq.dlrepo'), '--in', FFx.P('seq.txt')]);
  TDirectory.CreateDirectory(FFx.P('seq'));
  Good(['gen-dataservice', '--repo', FFx.P('seq.dlrepo'), '--code-dir', FFx.P('seq'), '--server-dir', FFx.P('seq'), '--base-units', 'on', '--apply']);
  Assert.Contains(FFx.Text('seq\uLog_SERVER.PAS'), '"my numbers"');
end;

procedure TDLV290OrmNames.SmallLettersOfAHandWrittenRepositoryStayBare;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FFx.Put('hand.sql', 'CREATE TABLE "Goods" ("Goods_Id" BIGINT NOT NULL, "a b" INTEGER, CONSTRAINT PK_G PRIMARY KEY ("Goods_Id"));');
  Seed('hand.dlrepo', 'hand.sql');
  var Meta: TRegEx:= TRegEx.Create('(\[DL_META schema_facts_version\]\r?\nMETA_VALUE=)\d+');
  for var Captured: Boolean in [True, False] do
  begin
    var Dir: string:= 'hand' + Ord(Captured).ToString;
    if not Captured then
    begin
      Good(['backup', '--repo', FFx.P('hand.dlrepo'), '--output', FFx.P('hand.txt')]);
      var Text: string:= FFx.Text('hand.txt');
      var Bare: string:= Meta.Replace(Text, '$1');
      Assert.AreNotEqual(Text, Bare, 'control: the import has captured the schema');
      TFile.WriteAllText(FFx.P('hand.txt'), Bare);
      TFile.Delete(FFx.P('hand.dlrepo'));
      Good(['restore', '--repo', FFx.P('hand.dlrepo'), '--in', FFx.P('hand.txt')]);
    end;
    TDirectory.CreateDirectory(FFx.P(Dir));
    Good(['gen-dataservice', '--repo', FFx.P('hand.dlrepo'), '--code-dir', FFx.P(Dir), '--server-dir', FFx.P(Dir), '--base-units', 'on', '--apply']);
    var Code: string:= FFx.Text(Dir + '\uGoods_SERVER.PAS');
    Assert.AreEqual(Captured, Code.Contains('FROM "Goods"'), 'the table in quotes');
    Assert.AreEqual(Captured, Code.Contains('"Goods_Id"'), 'the key in quotes');
    Assert.Contains(Code, '"a b"', 'a blank always needs the quotes');
  end;
end;

function TDLV290OrmNames.Refused(const pName, pScript, pTable: string): string;
begin
  FFx.Put(pName + '.sql', pScript);
  Seed(pName + '.dlrepo', pName + '.sql');
  TDirectory.CreateDirectory(FFx.P(pName));
  Result:= TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(pName + '.dlrepo'), '--code-dir', FFx.P(pName), '--apply']).Both;
  Assert.IsFalse(TFile.Exists(FFx.P(pName + '\u' + pTable + '.PAS')), pName + ': a unit that cannot be compiled was written');
end;

procedure TDLV290OrmNames.ImpossibleNamesAreRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(Refused('made', 'CREATE TABLE MADE (ID INTEGER NOT NULL, ASSIGN INTEGER, CONSTRAINT PK_MADE PRIMARY KEY (ID));', 'MADE'), 'MADE.ASSIGN');
  Assert.Contains(Refused('getter', 'CREATE TABLE MADE (ID INTEGER NOT NULL, GETID INTEGER, CONSTRAINT PK_MADE PRIMARY KEY (ID));', 'MADE'), 'MADE.GETID');
  Assert.Contains(Refused('quote', 'CREATE TABLE MADE (ID INTEGER NOT NULL, "it''s" INTEGER, CONSTRAINT PK_MADE PRIMARY KEY (ID));', 'MADE'), 'MADE.it''s');
  Assert.Contains(Refused('twins', 'CREATE TABLE MY_LOG (ID INTEGER NOT NULL, CONSTRAINT PK_1 PRIMARY KEY (ID)); ' +
    'CREATE TABLE "my log" (ID INTEGER NOT NULL, CONSTRAINT PK_2 PRIMARY KEY (ID));', 'My_none'), 'the table MY_LOG');
  { control: the table whose name is a Delphi name is written }
  Assert.IsTrue(TFile.Exists(FFx.P('twins\uMY_LOG.PAS')));
end;

const
  MODIFIED_SCHEMA = 'modified.sql';
  MODIFIED_REPO = 'modified.dlrepo';
  { the table and its columns beside ID and QTY }
  MODIFIED_TABLES: array [0 .. 8, 0 .. 1] of string = (
    ('M_FLAG', 'MODIFIED BOOLEAN, NOTE BLOB SUB_TYPE 1'),
    ('M_FIELD', 'FMODIFIED BOOLEAN'),
    ('M_PAIR', 'MODIFIED BOOLEAN, FMODIFIED BOOLEAN'),
    ('M_INT', 'MODIFIED INTEGER'),
    ('M_OWNED', 'MODIFIED INTEGER, FMODIFIED BOOLEAN, NOTE BLOB SUB_TYPE 1'),
    ('M_GETTER', 'GETMODIFIED BOOLEAN, SETMODIFIED BOOLEAN'),
    ('M_STAMP', 'MODIFIED TIMESTAMP, FMODIFIED VARCHAR(9)'),
    ('M_PICTURE', 'MODIFIED VARCHAR(9), PIC BLOB SUB_TYPE 0'),
    ('M_TAKEN', 'MODIFIED BOOLEAN, MODIFIED_2 INTEGER'));
  { M_GETTER has no column with a name of the flag }
  RENAMED_TABLES = 8;
  TABLE_SQL = 'CREATE TABLE %0:s (ID INTEGER NOT NULL, QTY INTEGER, %1:s, CONSTRAINT PK_%0:s PRIMARY KEY (ID));';

function TDLV290OrmNames.TextOutput(const pArgs: TArray<string>): string;
begin
  var All: TArray<string>:= ['repo'];
  Result:= TT3.Go(FFx, All + pArgs).Both;
end;

{ the repository, and the units of its tables in both stream forms }
procedure TDLV290OrmNames.MakeModified;
begin
  if TFile.Exists(FFx.P(MODIFIED_REPO)) then
    Exit;
  var Tables: TArray<string>:= nil;
  for var I: Integer:= 0 to High(MODIFIED_TABLES) do
    Tables:= Tables + [Format(TABLE_SQL, [MODIFIED_TABLES[I, 0], MODIFIED_TABLES[I, 1]])];
  FFx.Put(MODIFIED_SCHEMA, string.Join(sLineBreak, Tables));
  Seed(MODIFIED_REPO, MODIFIED_SCHEMA);
  Units('modified', ['--base-units', 'on'], MODIFIED_REPO);
  Units('modifiedboth', ['--stream-form', 'both'], MODIFIED_REPO);
end;

procedure TDLV290OrmNames.ModifiedColumnsCompile;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  MakeModified;
  var FlagName: TRegEx:= TRegEx.Create('(?i)\bproperty\s+F?MODIFIED\b');
  var NewName: TRegEx:= TRegEx.Create('\bproperty\s+F?MODIFIED_[23]\b');
  for var Dir: string in ['modified', 'modifiedboth'] do
  begin
    var Names: TArray<string>:= nil;
    var Renamed: Integer:= 0;
    for var I: Integer:= 0 to High(MODIFIED_TABLES) do
    begin
      var Table: string:= MODIFIED_TABLES[I, 0];
      for var Prefix: string in ['i', 'u'] do
        Assert.IsFalse(FlagName.IsMatch(FFx.Text(Dir + '\' + Prefix + Table + '.PAS')), Dir + ' ' + Prefix + Table + ' hides the flag');
      Inc(Renamed, Ord(NewName.IsMatch(FFx.Text(Dir + '\u' + Table + '.PAS'))));
      Names:= Names + ['u' + Table, 'u' + Table + '_SERVER'];
      if Dir = 'modifiedboth' then
        Names:= Names + ['u' + Table + '_CLIENT'];
    end;
    Assert.AreEqual(RENAMED_TABLES, Renamed, Dir + ': tables with a new name');
    FFx.Put('All.dpr', 'program All;' + sLineBreak + 'uses ' + string.Join(', ', Names) + ';' + sLineBreak + 'begin' + sLineBreak + 'end.');
    Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'All', FFx.P(Dir) + (if Dir = 'modified' then '' else ';' + TDLPaths.Repo('tests\fieldrepo\ormgen')),
      'out' + Dir), 1, MSG_LEN), Dir);
  end;
  { a column whose own name is MODIFIED_2 keeps it }
  Assert.Contains(FFx.Text('modified\uM_TAKEN.PAS'), 'property MODIFIED_3 ');
  Assert.Contains(FFx.Text('modified\uM_TAKEN_SERVER.PAS'), 'MODIFIED_2');
end;

procedure TDLV290OrmNames.ModifiedColumnIsSavedAsGiven;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  MakeModified;
  FFx.Put('Modified.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'Modified.dpr.txt')));
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Modified', FFx.P('modified'), 'outmod'), 1, MSG_LEN));
  var Output: string:= StartOnFirebird(FFx, 'outmod', 'Modified', MODIFIED_SCHEMA);
  Assert.IsFalse(Output.Contains('FAILED'), Output);
  { control: every column was checked with both values }
  Assert.Contains(Output, 'columns with both values: 9');
end;

procedure TDLV290OrmNames.OldModifiedUnitsAreUpdated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FFx.Put('later.sql', Format(TABLE_SQL, ['LATER', 'MODIFIED BOOLEAN, FMODIFIED BOOLEAN, NOTE BLOB SUB_TYPE 1']));
  Seed('later.dlrepo', 'later.sql');
  for var Dir: string in ['later', 'fresh'] do
  begin
    TDirectory.CreateDirectory(FFx.P(Dir));
    Good(['gen-orm', '--repo', FFx.P('later.dlrepo'), '--code-dir', FFx.P(Dir), '--base-units', 'on', '--apply']);
  end;
  for var Prefix: string in ['i', 'u'] do
    TFile.WriteAllText(FFx.P('later\' + Prefix + 'LATER.PAS'), TFile.ReadAllText(TDLPaths.Repo(FIXTURE + Prefix + 'LATER-2.8.0.txt')), TEncoding.ASCII);
  var Update: TArray<string>:= ['update-orm', '--repo', FFx.P('later.dlrepo'), '--code-dir', FFx.P('later'), '--base-units', 'on', '--apply'];
  { the old units have no new column to offer }
  var Old: string:= TextOutput(['read-orm', '--repo', FFx.P('later.dlrepo'), '--code-dir', FFx.P('later')]);
  Assert.IsTrue(Old.Contains(' 0 changes') and Old.Contains('LATER.MODIFIED is the column MODIFIED'), Copy(Old, 1, MSG_LEN));
  Good(Update);
  var IidLine: TRegEx:= TRegEx.Create('(?m)^\s*\[''\{.*$');
  for var Prefix: string in ['i', 'u'] do
    { 2.11 brackets these two lines too, but they stand beside the regions: update-orm leaves them }
    Assert.AreEqual(IidLine.Replace(FFx.Text('fresh\' + Prefix + 'LATER.PAS'), '').Replace('  begin'#13#10'    inherited;'#13#10'  end'#13#10,
      '    inherited'#13#10), IidLine.Replace(FFx.Text('later\' + Prefix + 'LATER.PAS'), ''), False);
  Assert.Contains(TextOutput(Update), ' 0 changed');
  var Read: string:= TextOutput(['read-orm', '--repo', FFx.P('later.dlrepo'), '--code-dir', FFx.P('later')]);
  Assert.Contains(Read, ' 0 changes');
end;

procedure TDLV290OrmNames.KeywordColumnKeepsItsBinding(const pBinding: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Dir: string:= pBinding.Substring(0, pBinding.IndexOf('='));
  FFx.Put('keyword.sql', 'CREATE DOMAIN D_DAY AS DOUBLE PRECISION;' + sLineBreak +
    'CREATE TABLE KEYW (ID INTEGER NOT NULL, "OR" D_DAY, CONSTRAINT PK_KEYW PRIMARY KEY (ID));');
  Seed(Dir + '.dlrepo', 'keyword.sql');
  Units(Dir, ['--base-units', 'on', '--domain-bind', 'D_DAY:' + pBinding], Dir + '.dlrepo');
  var Name: string:= Dir + (if Dir = 'save' then '\uKEYW_SERVER.PAS' else '\uKEYW.PAS');
  var Before: string:= FFx.Text(Name);
  var Update: TArray<string>:= ['update-orm', '--repo', FFx.P(Dir + '.dlrepo'), '--code-dir', FFx.P(Dir), '--server-dir', FFx.P(Dir), '--base-units', 'on', '--apply'];
  Assert.Contains(Before, pBinding.Substring(pBinding.IndexOf('.') + 1), 'control: the unit is bound');
  var Output: string:= TextOutput(Update);
  Assert.IsTrue(Output.Contains('column OR') and Output.Contains('D_DAY:' + Dir + '='), Copy(Output, 1, MSG_LEN));
  Assert.AreEqual(Before, FFx.Text(Name), False);
end;
procedure TDLV290OrmNames.CodeOnlyKeepsTheLength(const pText, pExpected: string);
begin
  { the test runner trims its values: # stands for a blank }
  Assert.AreEqual(pExpected.Replace('#', ' '), CodeOnly(pText));
end;

procedure TDLV290OrmNames.UnitsAreLintClean;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Units: Integer:= 0;
  var Finding: TRegEx:= TRegEx.Create('(?i)\.pas:\d+');
  for var Dir: string in [BINARY_DIR, BOTH_DIR] do
    for var FileName: string in TDirectory.GetFiles(FFx.P(Dir), '*.pas') do
    begin
      var R: TDLProcResult:= TT3.Go(FFx, ['lint', FileName, '--rule', 'nil-comparison']);
      var R2: TDLProcResult:= TT3.Go(FFx, ['lint', FileName, '--rule', 'inline-declaration-explicit-type']);
      Assert.IsFalse(Finding.IsMatch(R.Both + R2.Both), TPath.GetFileName(FileName) + ': ' + Copy(R.Both + R2.Both, 1, MSG_LEN));
      Inc(Units);
    end;
  Assert.IsTrue(Units > Length(TABLES.Split([','])), 'no unit was linted');
  { control: the rules see the old lines }
  FFx.Put('old.pas', 'unit old;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'procedure P(pRow: TObject);' + sLineBreak +
    'begin' + sLineBreak + '  var L:= pRow;' + sLineBreak + '  if L <> nil then L.Free;' + sLineBreak + 'end;' + sLineBreak + 'end.');
  Assert.IsTrue(TRegEx.IsMatch(TT3.Go(FFx, ['lint', FFx.P('old.pas'), '--rule', 'nil-comparison']).Both, '(?i)\.pas:7'), 'nil-comparison');
  Assert.IsTrue(TRegEx.IsMatch(TT3.Go(FFx, ['lint', FFx.P('old.pas'), '--rule', 'inline-declaration-explicit-type']).Both, '(?i)\.pas:6'), 'inline-declaration-explicit-type');
end;

procedure TDLV290OrmNames.OldTemplateLinesAreUpdated;
const
  UNIT_NAME = 'uLENGTHS.PAS';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Fresh: string:= FFx.Text(BOTH_DIR + '\' + UNIT_NAME);
  var Old: string:= TRegEx.Replace(Fresh, ' hash=[0-9a-f]+', '');
  Old:= TRegEx.Replace(Old, '\bif not Assigned\((\w+)\) then', 'if $1 = nil then');
  Old:= TRegEx.Replace(Old, '\bif Assigned\(([\w.]+)\) and', 'if ($1 <> nil) and');
  Old:= TRegEx.Replace(Old, '\bif Assigned\(([\w.]+)\) then', 'if $1 <> nil then');
  Old:= TRegEx.Replace(Old, '\bvar (LSource|LDest|LNOTE): \w+:=', 'var $1:=');
  Assert.IsTrue(Old.Contains('var LSource:= Tmc') and Old.Contains('.fNOTE <> nil) and') and Old.Contains('= nil then'), 'control: the old lines are there');
  var Dir: string:= FFx.P('older');
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(FFx.P(BOTH_DIR + '\iLENGTHS.PAS'), Dir + '\iLENGTHS.PAS');
  TFile.WriteAllText(Dir + '\' + UNIT_NAME, Old, TEncoding.ASCII);
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', Dir, '--table', 'LENGTHS', '--apply'];
  var R: TDLProcResult:= TT3.Go(FFx, Args);
  Assert.AreEqual(Fresh, FFx.Text('older\' + UNIT_NAME), False, Copy(R.Both, 1, MSG_LEN));
  { a hand-written condition beside the old lines keeps the region }
  TFile.WriteAllText(Dir + '\' + UNIT_NAME, Old.Replace('      var LSource:= Tmc', '      if Tag = 7 then Exit;'#13#10'      var LSource:= Tmc'), TEncoding.ASCII);
  R:= TT3.Go(FFx, Args);
  Assert.IsTrue(FFx.Text('older\' + UNIT_NAME).Contains('if Tag = 7 then Exit;'), Copy(R.Both, 1, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290OrmNames);

end.