unit DLT.V290fev29d.OrmRead;

/// <summary>2.9 lane FEV29-D: `repo read-orm`, the properties of hand-edited ORM units compared with the repository.</summary>
/// <remarks>Spec: docs\wiki\repo-read-orm.md. Category v290fev29d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V290fev29d.Common;

type
  /// <summary>The engine on generated units of DEMO_ORDER that somebody edited.</summary>
  [TestFixture]
  [Category('v290fev29d')]
  TDLV290Fev29dOrmReadTest = class(TDLFev29dBase)
  strict private
    procedure Edit(const pUnit, pOld, pNew: string);
    procedure AddProperty(const pName, pType: string);
    function Read(const pMore: TArray<string> = nil): string;
  public
    /// <summary>The repository and the generated pair iDEMO_ORDER / uDEMO_ORDER in the folder orm.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>O1: control: units as they were generated = no change.</summary>
    [Test] procedure O1_Untouched;
    /// <summary>O2: a new Integer property is an unchecked add-column; selected, `ddl` and `alter-table` carry it out and the next
    /// read finds nothing.</summary>
    [Test] procedure O2_NewProperty;
    /// <summary>O3: the column type follows the Delphi type.</summary>
    [Test]
    [TestCase('smallint', 'SmallInt|SMALLINT', '|')]
    [TestCase('word', 'Word|INTEGER', '|')]
    [TestCase('cardinal', 'Cardinal|BIGINT', '|')]
    [TestCase('int64', 'Int64|BIGINT', '|')]
    [TestCase('boolean', 'Boolean|BOOLEAN', '|')]
    [TestCase('double', 'Double|DOUBLE PRECISION', '|')]
    [TestCase('single', 'Single|FLOAT', '|')]
    [TestCase('currency', 'Currency|NUMERIC(18,4)', '|')]
    [TestCase('date', 'TDate|DATE', '|')]
    [TestCase('time', 'TTime|TIME', '|')]
    [TestCase('datetime', 'TDateTime|TIMESTAMP', '|')]
    [TestCase('stamp', 'TSQLTimeStamp|TIMESTAMP', '|')]
    [TestCase('stamp zone', 'TSQLTimeStampOffset|TIMESTAMP WITH TIME ZONE', '|')]
    [TestCase('list', 'TStringList|BLOB SUB_TYPE 1', '|')]
    [TestCase('picture', 'TPicture|BLOB SUB_TYPE 0', '|')]
    [TestCase('byte', 'Byte|CHAR(1) CHARACTER SET OCTETS', '|')]
    [TestCase('unit name', 'System.Integer|INTEGER', '|')]
    procedure O3_Types(const pDelphi, pType: string);
    /// <summary>O4: a type without a size is BLOCKED until --size gives one.</summary>
    [Test] procedure O4_Size;
    /// <summary>O5: an unknown type is BLOCKED.</summary>
    [Test] procedure O5_UnknownType;
    /// <summary>O6: a changed type is one unchecked update; selected, it changes the column.</summary>
    [Test] procedure O6_ChangedType;
    /// <summary>O7: a removed property is listed and never a change.</summary>
    [Test] procedure O7_Removed;
    /// <summary>O8: what is no column is not offered: a comment, a private or a read-only property, `stored False`, an array.</summary>
    [Test]
    [TestCase('comment', '// property NOTE: Integer read GetNOTE write SetNOTE;|0', '|')]
    [TestCase('brace', '{ property NOTE: Integer read GetNOTE write SetNOTE; }|0', '|')]
    [TestCase('private', 'private property NOTE: Integer read FNOTE write FNOTE; published|0', '|')]
    [TestCase('read only', 'property NOTE: Integer read GetNOTE;|0', '|')]
    [TestCase('not stored', 'property NOTE: Integer read GetNOTE write SetNOTE stored False;|0', '|')]
    [TestCase('array', 'property NOTE[pIndex: Integer]: Integer read GetNOTE write SetNOTE;|0', '|')]
    [TestCase('redeclared', 'property NOTE;|0', '|')]
    [TestCase('control', 'property NOTE: Integer read GetNOTE write SetNOTE;|1', '|')]
    [TestCase('control two lines', 'property NOTE :' + sLineBreak + '  Integer read GetNOTE' + sLineBreak + ' write SetNOTE;|1', '|')]
    procedure O8_NotAColumn(const pText, pExpected: string);
    /// <summary>O9: a property inside a conditional block is BLOCKED.</summary>
    [Test] procedure O9_Conditional;
    /// <summary>O10: the interface and the class disagree = BLOCKED.</summary>
    [Test] procedure O10_Disagree;
    /// <summary>O11: no --code-dir, --apply without --select, a table that is not there: refused, nothing written.</summary>
    [Test] procedure O11_Usage;
    /// <summary>O12: a side set by hand is still set after regenerating and reading back.</summary>
    [Test] procedure O12_EventSideStays;
    /// <summary>O13: a table without units is listed.</summary>
    [Test] procedure O13_NoUnit;
    /// <summary>O14: one JSON document.</summary>
    [Test] procedure O14_Json;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Engine;

const
  INTF_UNIT = 'iDEMO_ORDER.PAS';
  CLASS_UNIT = 'uDEMO_ORDER.PAS';
  QTY_CLASS = '    property QTY                      : integer read GetQTY write SetQTY;';
  QTY_INTF = '    property QTY                      : integer                   read GetQTY                       write SetQTY                      ;';
  FLAG_CLASS = '    property FLAG                     : Boolean read GetFLAG write SetFLAG;';
  FLAG_INTF = '    property FLAG                     : Boolean                   read GetFLAG                      write SetFLAG                     ;';
  NOTE_LINE = 'add-column DL_FIELDS_INFO DEMO_ORDER|NOTE:  -> ';
  NOTE_RX = 'add-column DL_FIELDS_INFO DEMO_ORDER\|NOTE: ';
  QTY_RX = 'update DL_FIELDS_INFO DEMO_ORDER\|QTY ';
  NO_CHANGE = '0 changes, 0 blocked, 0 unchecked';

procedure TDLV290Fev29dOrmReadTest.Setup;
begin
  Prepare;
  TDirectory.CreateDirectory(PathOf('orm'));
  Ok(['gen-orm', '--code-dir', PathOf('orm'), '--apply', '--no-backup', '--no-manifest']);
end;

procedure TDLV290Fev29dOrmReadTest.TearDown;
begin
  Clean;
end;

procedure TDLV290Fev29dOrmReadTest.Edit(const pUnit, pOld, pNew: string);
var
  VFile, VText: string;
begin
  VFile := PathOf('orm\' + pUnit);
  VText := TFile.ReadAllText(VFile);
  Assert.Contains(VText, pOld, 'the generated text is not as the test expects');
  TFile.WriteAllText(VFile, VText.Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure TDLV290Fev29dOrmReadTest.AddProperty(const pName, pType: string);
var
  VLine: string;
begin
  VLine := '    property ' + pName + ': ' + pType + ' read Get' + pName + ' write Set' + pName + ';'#13#10;
  Edit(INTF_UNIT, QTY_INTF, VLine + QTY_INTF);
  Edit(CLASS_UNIT, QTY_CLASS, VLine + QTY_CLASS);
end;

function TDLV290Fev29dOrmReadTest.Read(const pMore: TArray<string>): string;
begin
  Result := Ok(TArray<string>.Create('read-orm', '--code-dir', PathOf('orm')) + pMore).StdOut.Replace(#13, '');
end;

procedure TDLV290Fev29dOrmReadTest.O1_Untouched;
begin
  Assert.Contains(Read, NO_CHANGE);
end;

procedure TDLV290Fev29dOrmReadTest.O2_NewProperty;
var
  VText: string;
begin
  AddProperty('NOTE', 'Integer');
  VText := Read;
  Assert.Contains(VText, NOTE_LINE + 'INTEGER; from property NOTE: Integer');
  Assert.Contains(VText, '1 changes, 0 blocked, 1 unchecked');
  Assert.AreEqual('', Scalar('SELECT FIELD_NAME FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''NOTE'''), 'a dry run writes nothing');
  Assert.Contains(Read(['--table', 'demo_order', '--select', SelectFile([IdOf(VText, NOTE_RX)])]), 'applied: 1 changes');
  Assert.Contains(Read, NO_CHANGE);
  Assert.IsMatch('NOTE"? INTEGER', Ddl);
  VText := AlterDryRun;
  if VText <> '' then
    Assert.Contains(VText, 'ALTER TABLE "DEMO_ORDER" ADD "NOTE" INTEGER');
end;

procedure TDLV290Fev29dOrmReadTest.O3_Types(const pDelphi, pType: string);
begin
  AddProperty('NOTE', pDelphi);
  Assert.Contains(Read, NOTE_LINE + pType + '; from property NOTE: ' + pDelphi);
end;

procedure TDLV290Fev29dOrmReadTest.O4_Size;
var
  VText: string;
begin
  AddProperty('NOTE', 'string');
  AddProperty('AMOUNT', 'TBCD');
  VText := Read;
  Assert.IsMatch('DEMO_ORDER\|NOTE: [^\n]*\n  BLOCKED: [^\n]*--size DEMO_ORDER\.NOTE=', VText);
  Assert.IsMatch('DEMO_ORDER\|AMOUNT: [^\n]*\n  BLOCKED: [^\n]*--size DEMO_ORDER\.AMOUNT=', VText);
  VText := Read(['--size', 'demo_order.note=40', '--size', 'DEMO_ORDER.AMOUNT=12,3']);
  Assert.Contains(VText, NOTE_LINE + 'VARCHAR(40); from');
  Assert.Contains(VText, 'DEMO_ORDER|AMOUNT:  -> NUMERIC(12,3); from');
  Assert.IsFalse(VText.Contains('BLOCKED'), VText);
end;

procedure TDLV290Fev29dOrmReadTest.O5_UnknownType;
begin
  AddProperty('NOTE', 'TDemoThing');
  Assert.IsMatch('DEMO_ORDER\|NOTE: [^\n]*\n  BLOCKED: [^\n]*TDemoThing', Read);
end;

procedure TDLV290Fev29dOrmReadTest.O6_ChangedType;
var
  VText: string;
begin
  Edit(INTF_UNIT, QTY_INTF, QTY_INTF.Replace('integer', 'Int64'));
  Edit(CLASS_UNIT, QTY_CLASS, QTY_CLASS.Replace('integer', 'Int64'));
  VText := Read;
  Assert.IsMatch(QTY_RX + 'FIELD_TYPE: INTEGER -> BIGINT; from property QTY: Int64[^\n]*\n  \(unchecked\)', VText);
  Assert.Contains(Read(['--select', SelectFile([IdOf(VText, QTY_RX)])]), 'applied: 1 changes');
  Assert.AreEqual('16/Int64/AsLargeInt', Scalar('SELECT FIELD_TYPE || ''/'' || VAR_TYPE || ''/'' || FIELD_AS_TYPE FROM DL_FIELDS_INFO ' +
    'WHERE FIELD_NAME = ''QTY'''));
  Assert.Contains(Read, NO_CHANGE);
end;

procedure TDLV290Fev29dOrmReadTest.O7_Removed;
var
  VText: string;
begin
  Edit(INTF_UNIT, FLAG_INTF, '');
  Edit(CLASS_UNIT, FLAG_CLASS, '');
  VText := Read;
  Assert.Contains(VText, NO_CHANGE);
  Assert.Contains(VText, 'removed: DEMO_ORDER.FLAG');
end;

procedure TDLV290Fev29dOrmReadTest.O8_NotAColumn(const pText, pExpected: string);
begin
  Edit(CLASS_UNIT, QTY_CLASS, '    ' + pText + #13#10 + QTY_CLASS);
  Assert.Contains(Read, pExpected + ' changes, 0 blocked');
end;

procedure TDLV290Fev29dOrmReadTest.O9_Conditional;
begin
  Edit(CLASS_UNIT, QTY_CLASS, '{$IFDEF DEMO}'#13#10'    property NOTE: Integer read GetNOTE write SetNOTE;'#13#10'{$ENDIF}'#13#10 + QTY_CLASS);
  Assert.IsMatch('DEMO_ORDER\|NOTE: [^\n]*\n  BLOCKED: [^\n]*\$IF', Read);
end;

procedure TDLV290Fev29dOrmReadTest.O10_Disagree;
begin
  Edit(CLASS_UNIT, QTY_CLASS, QTY_CLASS.Replace('integer', 'Int64'));
  Assert.IsMatch('DEMO_ORDER\|QTY [^\n]*\n  BLOCKED: [^\n]*iDEMO_ORDER', Read);
end;

procedure TDLV290Fev29dOrmReadTest.O11_Usage;
begin
  Assert.AreEqual<Integer>(2, Engine(['read-orm']).ExitCode, 'no --code-dir');
  AddProperty('NOTE', 'Integer');
  Assert.AreEqual<Integer>(2, Engine(['read-orm', '--code-dir', PathOf('orm'), '--apply']).ExitCode, '--apply without --select');
  Assert.AreEqual<Integer>(2, Engine(['read-orm', '--code-dir', PathOf('orm'), '--size', 'NOTE=4']).ExitCode, 'a --size without a table');
  Assert.AreEqual<Integer>(2, Engine(['read-orm', '--code-dir', PathOf('orm'), '--select', SelectFile(['9'])]).ExitCode, 'an unknown id');
  Assert.AreEqual<Integer>(1, Engine(['read-orm', '--code-dir', PathOf('orm'), '--table', 'NOT_THERE']).ExitCode, 'an unknown table');
  Assert.AreEqual<Integer>(1, Engine(['read-orm', '--code-dir', PathOf('none')]).ExitCode, 'a folder that is not there');
  Assert.AreEqual('', Scalar('SELECT FIELD_NAME FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''NOTE'''));
end;

procedure TDLV290Fev29dOrmReadTest.O12_EventSideStays;
const
  SQL_SIDE = 'SELECT SIDE || ''/'' || SIDE_SOURCE FROM DL_EVENT_SIDES WHERE ITEM_NAME = ''QTY''';
var
  VConn: TFDConnection;
  VText: string;
begin
  VConn := OpenRepository(PathOf('demo.dlrepo'), False);
  try
    VConn.ExecSQL('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''if {{QTY}} < 0 then Abort;'' WHERE FIELD_NAME = ''QTY''');
  finally
    VConn.Free;
  end;
  Ok(['event-side', '--set', 'DEMO_ORDER.QTY.OnValidate=server']);
  Ok(['update-orm', '--code-dir', PathOf('orm'), '--apply', '--no-backup', '--no-manifest']);
  AddProperty('NOTE', 'Integer');
  VText := Read;
  Read(['--select', SelectFile([IdOf(VText, NOTE_RX)])]);
  Assert.AreEqual('server/set', Scalar(SQL_SIDE));
  Ok(['event-side', '--derive', '--apply']);
  Assert.AreEqual('server/set', Scalar(SQL_SIDE), 'after --derive');
  Ok(['update-orm', '--code-dir', PathOf('orm'), '--apply', '--no-backup', '--no-manifest', '--overwrite-edited', '2']);
  Assert.IsFalse(Read.Contains('NOTE'), 'the written units hold no difference');
  Assert.AreEqual('server/set', Scalar(SQL_SIDE), 'after the units are written and read again');
end;

procedure TDLV290Fev29dOrmReadTest.O13_NoUnit;
begin
  TFile.Delete(PathOf('orm\' + CLASS_UNIT));
  TFile.Delete(PathOf('orm\' + INTF_UNIT));
  Assert.Contains(Read, 'no unit: DEMO_ORDER');
end;

procedure TDLV290Fev29dOrmReadTest.O14_Json;
var
  VRoot: TJSONValue;
  VText: string;
begin
  AddProperty('NOTE', 'Integer');
  VText := Read(['--json']);
  VRoot := TJSONObject.ParseJSONValue(VText);
  try
    Assert.IsNotNull(VRoot, VText);
    Assert.AreEqual('read-orm', VRoot.GetValue<string>('verb'));
    Assert.AreEqual('add-column', VRoot.GetValue<string>('changeSet.changes[0].op'));
    Assert.IsFalse(VRoot.GetValue<Boolean>('changeSet.changes[0].checked'));
    Assert.AreEqual<Integer>(0, VRoot.GetValue<Integer>('applied'));
  finally
    VRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Fev29dOrmReadTest);

end.
