unit DLT.V320ormgen.HandTypes;

/// <summary>2.20 lane ORMGEN320: a VAR_TYPE set by hand over a refresh, also when it is a type of the dictionary, and how update-orm counts
/// units without a file.</summary>
/// <remarks>The program of the units runs on a private embedded Firebird 4.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>The table HANDS of hand.sql: columns with another type of the dictionary, two with one that cannot work.</summary>
  [TestFixture]
  [Category('v320ormgen')]
  TDLV320HandTypes = class
  strict private
    FRig: TOrmRig;
    procedure SetType(const pColumn, pType, pAccessor: string);
    function TypeOf(const pColumn: string): string;
    procedure SetAll;
    function Refresh(const pArgs: TArray<string>): string;
    function Update(const pArgs: TArray<string>): string;
  public
    /// <summary>A repository of hand.sql.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A type of the dictionary that the accessor gives stays, with its accessor, and a line says so; a second refresh changes
    /// nothing.</summary>
    [Test] procedure DictionaryTypeStays;
    /// <summary>A type the accessor cannot give is repaired as before; a cleared VAR_TYPE gets the type of the column.</summary>
    [Test] procedure ControlTypeThatCannotWork;
    /// <summary>When the column gets another type, the type set by hand gives way, with a warning.</summary>
    [Test] procedure ControlColumnChanged;
    /// <summary>The units generated after the refresh compile, save and load each of these columns, in both save forms; a number that does
    /// not fit into the column is refused.</summary>
    [TestCase('current', 'current')]
    [TestCase('legacy', 'legacy')]
    procedure UnitsWork(const pSaveForm: string);
    /// <summary>A table without a unit is counted apart from what is skipped, in the text and in --json.</summary>
    [Test] procedure MissingFilesAreCounted;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DLT.T3s1.Common, DLT.T4ds1.Common, DLT.V270ormbin27.Common;

const
  FIXTURE_320 = 'tests\dltester\areas\v320ormgen\fixture';
  REPO = 'h.dlrepo';
  SCRIPT = 'hand.sql';
  UNITS = 'orm';
  STAYS: array [0 .. 17, 0 .. 2] of string = (('N_BIG', 'Int64', 'AsLargeInt'), ('N_BIG2', 'Int64', 'AsInteger'), ('D_STAMP', 'TDateTime', 'AsDateTime'),
    ('A_SUM', 'double', 'AsFloat'), ('F_EXACT', 'TBCD', 'AsBCD'), ('T_BIN', 'string', 'AsString'), ('M_TEXT', 'string', 'AsString'),
    ('M_RAW', 'TBytes', 'AsBytes'), ('M_RAW2', 'TBytes', 'AsBlob'), ('M_LIST', 'TStringList', 'AsString'),
    ('T_LIST', 'TStringList', 'AsString'), ('N_SMALL', 'Int64', 'AsLargeInt'), ('N_SMALLR', 'double', 'AsInteger'), ('N_LESS', 'integer', 'AsLargeInt'), ('N_REAL', 'double', 'AsInteger'),
    ('A_LONG', 'double', 'AsFloat'), ('F_BCD', 'TBCD', 'AsFloat'), ('B_ONE', 'TBytes', 'AsByte'));

procedure TDLV320HandTypes.Setup;
begin
  FRig:= TOrmRig.Create('v320hand', FIXTURE_320);
  FRig.NewRepository(REPO, SCRIPT);
end;

procedure TDLV320HandTypes.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV320HandTypes.SetType(const pColumn, pType, pAccessor: string);
begin
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), Format('UPDATE DL_FIELDS_INFO SET VAR_TYPE = %s, FIELD_AS_TYPE = ''%s'' WHERE TABLE_NAME = ''HANDS'' ' +  // dl:ok sql-injection-format -- names and types of the constant table of this test, no input
    'AND FIELD_NAME = ''%s''', [if pType = '' then 'NULL' else QuotedStr(pType), pAccessor, pColumn])));
end;

function TDLV320HandTypes.TypeOf(const pColumn: string): string;
begin
  Result:= TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format('SELECT VAR_TYPE || ''/'' || FIELD_AS_TYPE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''HANDS'' ' +
    'AND FIELD_NAME = ''%s''', [pColumn]));
end;

procedure TDLV320HandTypes.SetAll;
begin
  for var I: Integer:= Low(STAYS) to High(STAYS) do
    SetType(STAYS[I, 0], STAYS[I, 1], STAYS[I, 2]);
end;

function TDLV320HandTypes.Refresh(const pArgs: TArray<string>): string;
begin
  Result:= FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT)] + pArgs).Both;
end;

function TDLV320HandTypes.Update(const pArgs: TArray<string>): string;
begin
  Result:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup'] + pArgs).Both;
end;

procedure TDLV320HandTypes.DictionaryTypeStays;
begin
  SetAll;
  var Output: string:= Refresh(['--apply']);
  for var I: Integer:= Low(STAYS) to High(STAYS) do
  begin
    Assert.AreEqual(STAYS[I, 1] + '/' + STAYS[I, 2], TypeOf(STAYS[I, 0]), STAYS[I, 0]);
    Assert.Contains(Output, Format('HANDS.%s: VAR_TYPE %s was set by hand and stays', [STAYS[I, 0], STAYS[I, 1]]));
  end;
  Assert.Contains(Output, 'HANDS.N_BIG: VAR_TYPE Int64 was set by hand and stays; the column itself gives integer (clear VAR_TYPE to get that)');
  Assert.DoesNotContain(Output, 'HANDS.N_FREE: VAR_TYPE', 'control: nobody touched it');
  Assert.AreEqual('integer/AsInteger', TypeOf('N_FREE'));
  Assert.Contains(Refresh([]), ' 0 changes');
end;

procedure TDLV320HandTypes.ControlTypeThatCannotWork;
begin
  SetType('T_BAD', 'double', 'AsString');
  SetType('N_BAD', 'string', 'AsInteger');
  SetType('N_BYTE', 'Byte', 'AsInteger');
  SetType('M_RAW3', 'TBytes', 'AsBytes');
  SetType('N_FREE', '', 'AsInteger');
  var Output: string:= Refresh(['--apply']);
  Assert.AreEqual('string/AsString', TypeOf('T_BAD'));
  Assert.AreEqual('integer/AsInteger', TypeOf('N_BAD'));
  Assert.AreEqual('TStringList/AsString', TypeOf('M_RAW3'), 'the bytes of a text BLOB come back as UTF-16');
  Assert.AreEqual('integer/AsInteger', TypeOf('N_BYTE'), 'Get1Byte and Set1Byte are for a BINARY(1)');
  Assert.AreEqual('integer/AsInteger', TypeOf('N_FREE'));
  Assert.DoesNotContain(Output, 'was set by hand and stays');
end;

procedure TDLV320HandTypes.ControlColumnChanged;
begin
  SetType('N_TURNS', 'Int64', 'AsLargeInt');
  SetType('N_BIG', 'Int64', 'AsLargeInt');
  FRig.Fx.Put(SCRIPT, FRig.Fx.Text(SCRIPT).Replace('N_TURNS INTEGER', 'N_TURNS VARCHAR(5)').Replace('N_BIG INTEGER', 'N_BIG BIGINT'));
  var Output: string:= Refresh(['--apply']);
  Assert.AreEqual('string/AsString', TypeOf('N_TURNS'));
  Assert.Contains(Output, 'HANDS.N_TURNS: the column has another type now, so VAR_TYPE Int64, set by hand, gives way to string');
  Assert.AreEqual('Int64/AsLargeInt', TypeOf('N_BIG'));
  Assert.DoesNotContain(Output, 'HANDS.N_BIG: the column has another type now', 'the new type is the one that was asked for');
end;

procedure TDLV320HandTypes.UnitsWork(const pSaveForm: string);
begin
  SetAll;
  Refresh(['--apply']);
  FRig.Generate(REPO, UNITS);
  Update(['--server-dir', FRig.Fx.P(UNITS), '--save-form', pSaveForm, '--apply']);
  Assert.AreEqual(pSaveForm = 'legacy', FRig.Fx.Text(UNITS + '\uHANDS_SERVER.PAS').Contains('.AsString:= pObj.T_NOTE'), 'the form is written');
  Assert.Contains(FRig.Fx.Text(UNITS + '\uHANDS.PAS').Replace(' ', ''), 'fN_BIG:Int64;');
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'Hand', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'Hand', SCRIPT), 'ALL OK');
end;

procedure TDLV320HandTypes.MissingFilesAreCounted;
begin
  FRig.Generate(REPO, UNITS);
  Assert.Contains(Update([]), ', 0 skipped; dry run', 'control: every unit is there');
  TFile.Delete(FRig.Fx.P(UNITS + '\uNOUNIT.PAS'));
  var Output: string:= Update([]);
  Assert.Contains(Output, 'uNOUNIT.pas: file does not exist');
  Assert.Contains(Output, ', 0 skipped, 1 without a file; dry run');
  Output:= Update(['--json']);
  Assert.Contains(Output, '"skipped":1,"missing_files":1,"refused":0');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320HandTypes);

end.
