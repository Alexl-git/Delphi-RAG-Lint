unit DLT.V312orm.Changed;

/// <summary>2.12 lane ORM312: columns whose type or length changed in the database since the units were written.</summary>
/// <remarks>The program of the updated units runs on a private embedded Firebird 4. Category v312orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>What refresh-schema and update-orm say and do about a changed column.</summary>
  [TestFixture]
  [Category('v312orm')]
  TDLV312OrmChanged = class
  strict private
    FRig: TOrmRig;
    function Refresh(const pArgs: TArray<string>): string;
    function Update(const pArgs: TArray<string>): string;
    procedure DropGoneColumns;
  public
    /// <summary>A repository and units of changed_old.sql.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>refresh-schema says per column what changed, with the types as SQL writes them.</summary>
    [Test] procedure RefreshNamesTheColumns;
    /// <summary>A second refresh has nothing to say about columns.</summary>
    [Test] procedure ControlNothingChanged;
    /// <summary>A type chosen by hand stays while the column keeps its type, and gives way with a warning when it does not.</summary>
    [Test] procedure HandTypeStays;
    /// <summary>update-orm lists the properties and the hand code that uses one of another type, or one that is gone.</summary>
    [Test] procedure UpdateNamesProperties;
    /// <summary>The updated units store and load every changed column; a value that no longer fits is refused.</summary>
    [Test] procedure UpdatedUnitsWork;
    /// <summary>update-orm without --save-form leaves the save form of a unit as it is; the option still changes it.</summary>
    [Test] procedure SaveFormStays;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.T3s1.Common, DLT.T4ds1.Common, DLT.V270ormbin27.Common, DLT.V312orm.Numbers;

const
  REPO = 'c.dlrepo';
  UNITS = 'orm';
  NEW_SCRIPT = 'changed_new.sql';
  HEADING = 'columns that changed since the last refresh:';

procedure TDLV312OrmChanged.Setup;
begin
  FRig:= TOrmRig.Create('v312changed', FIXTURE_312);
  FRig.NewRepository(REPO, 'changed_old.sql');
  FRig.Generate(REPO, UNITS);
end;

procedure TDLV312OrmChanged.TearDown;
begin
  FreeAndNil(FRig);
end;

function TDLV312OrmChanged.Refresh(const pArgs: TArray<string>): string;
begin
  Result:= FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(NEW_SCRIPT)] + pArgs).Both;
end;

function TDLV312OrmChanged.Update(const pArgs: TArray<string>): string;
begin
  Result:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup'] + pArgs).Both;
end;

{ takes the ids out of the message, as a reader would }
procedure TDLV312OrmChanged.DropGoneColumns;
begin
  var Ids: string:= '';
  for var M: TMatch in TRegEx.Matches(Refresh([]), 'its row stays until --select names change (\d+)') do
    Ids:= Ids + M.Groups[1].Value + sLineBreak;
  TFile.WriteAllText(FRig.Fx.P('ids.txt'), Ids);
  Assert.Contains(Refresh(['--select', FRig.Fx.P('ids.txt')]), 'PARTS.GONE_X: INTEGER, gone from the database; its row is deleted');
end;

procedure TDLV312OrmChanged.RefreshNamesTheColumns;
const
  LINES: array [0 .. 10] of string = ('  PARTS.N_UP: INTEGER -> BIGINT'#13#10, '  PARTS.N_DOWN: BIGINT -> SMALLINT (smaller range)',
    '  PARTS.T_LONG: VARCHAR(20) -> VARCHAR(80)'#13#10, '  PARTS.T_SHORT: VARCHAR(50) -> VARCHAR(5) (shorter)',
    '  PARTS.T_NUM: VARCHAR(10) -> INTEGER (another kind)', '  PARTS.A_UP: NUMERIC(9,2) -> NUMERIC(18,4)'#13#10,
    '  PARTS.D_STAMP: DATE -> TIMESTAMP (another kind)', '  PARTS.F_UP: FLOAT -> DOUBLE PRECISION'#13#10, '  PARTS.NEWNAME: new, VARCHAR(10)',
    '  PARTS.GONE_X: INTEGER, gone from the database; its row stays until --select names change ', '  QUIET.T_LEN: VARCHAR(20) -> VARCHAR(5) (shorter)');
begin
  var Output: string:= Refresh([]);
  Assert.Contains(Output, HEADING);
  for var Line: string in LINES do
    Assert.Contains(Output, Line);
  Assert.DoesNotContain(Output, 'PARTS.SAME:', 'a column that only moved');
  { the numbers of this run are not those of the next one }
  Output:= Refresh(['--apply']);
  Assert.Contains(Output, 'PARTS.GONE_X: INTEGER, gone from the database; its row stays: run refresh-schema again');
end;

procedure TDLV312OrmChanged.ControlNothingChanged;
begin
  Refresh(['--apply']);
  DropGoneColumns;
  var Output: string:= Refresh([]);
  Assert.Contains(Output, ' 0 changes');
  Assert.DoesNotContain(Output, HEADING);
end;

procedure TDLV312OrmChanged.HandTypeStays;
const
  SET_TYPE = 'UPDATE DL_FIELDS_INFO SET VAR_TYPE = ''%s'' WHERE TABLE_NAME = ''PARTS'' AND FIELD_NAME = ''%s''';
  TYPE_OF = 'SELECT VAR_TYPE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''PARTS'' AND FIELD_NAME = ''%s''';
begin
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), Format(SET_TYPE, ['TABZMemoryStream', 'RAW_DATA'])));
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), Format(SET_TYPE, ['TPartCode', 'T_NUM'])));
  { what an older version may have written is no choice: the refresh repairs it }
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), Format(SET_TYPE, ['double', 'SAME'])));
  var Output: string:= Refresh(['--apply']);
  Assert.AreEqual('TABZMemoryStream', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['RAW_DATA'])));
  Assert.AreEqual('integer', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['T_NUM'])));
  Assert.Contains(Output, 'PARTS.T_NUM: the column has another type now, so VAR_TYPE TPartCode');
  Assert.AreEqual('string', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['SAME'])), 'control');
end;

procedure TDLV312OrmChanged.UpdateNamesProperties;
const
  LINES: array [0 .. 5] of string = ('column PARTS.N_UP: integer -> Int64', 'column PARTS.N_DOWN: Int64 -> integer', 'column PARTS.T_NUM: string -> integer',
    'column PARTS.NEWNAME: new, string', 'column PARTS.GONE_X: integer, no longer there', 'the client and the server must be built from the same units');
begin
  TFile.Copy(FRig.Fx.P('uHand.pas'), FRig.Fx.P(UNITS + '\uHand.pas'));
  Refresh(['--apply']);
  DropGoneColumns;
  var Output: string:= Update([]);
  for var Line: string in LINES do
    Assert.Contains(Output, Line);
  Assert.DoesNotContain(Output, 'column PARTS.T_LONG:', 'a longer text is the same property');
  Assert.IsTrue(TRegEx.IsMatch(Output, 'hand code .*uHand\.pas\(14\): uses N_UP of TmcPARTS, which was integer and is Int64 now: check the use'), Output);
  Assert.IsTrue(TRegEx.IsMatch(Output, 'hand code .*uHand\.pas\(15\): uses GONE_X of TmcPARTS, which is no longer generated'), Output);
  Assert.DoesNotContain(Output, 'uHand.pas(16)', 'control: a column that did not change');
  Assert.Contains(Output, '0 skipped, 1 line(s) of hand code to change, 1 line(s) of hand code to check');
  Assert.Contains(Update(['--json']), '"columns":["PARTS.');
end;

procedure TDLV312OrmChanged.UpdatedUnitsWork;
begin
  Refresh(['--apply']);
  DropGoneColumns;
  Update(['--apply']);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'Changed', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'Changed', NEW_SCRIPT), 'ALL OK');
end;

procedure TDLV312OrmChanged.SaveFormStays;
const
  FILE_NAME = UNITS + '\uQUIET_SERVER.PAS';
  CURRENT = 'FQrySave.Params[0].Value:= pObj.ID';
  LEGACY = 'FQrySave.Params[0].AsLargeInt:= pObj.ID';
begin
  Assert.Contains(FRig.Fx.Text(FILE_NAME), CURRENT);
  Update(['--apply']);
  Assert.Contains(FRig.Fx.Text(FILE_NAME), CURRENT, 'kept');
  Update(['--save-form', 'legacy', '--apply']);
  Assert.Contains(FRig.Fx.Text(FILE_NAME), LEGACY, 'asked for');
  Update(['--apply']);
  Assert.Contains(FRig.Fx.Text(FILE_NAME), LEGACY, 'the other form is kept too');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312OrmChanged);

end.