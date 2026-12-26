unit DLT.V290fev29d.AddColumn;

/// <summary>2.9 lane FEV29-D: `repo read-dfm` offers a form field without a column as an unchecked add-column change that `ddl` and
/// `alter-table` carry out.</summary>
/// <remarks>Spec: docs\wiki\repo-read-dfm.md. Category v290fev29d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V290fev29d.Common;

type
  /// <summary>The engine on a form over DEMO_ORDER.</summary>
  [TestFixture]
  [Category('v290fev29d')]
  TDLV290Fev29dAddColumnTest = class(TDLFev29dBase)
  strict private
    procedure Form(const pFieldClass, pName, pProps: string; const pFile: string = 'uOrder.dfm');
    function Read(const pMore: TArray<string> = nil): string;
  public
    /// <summary>The repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A1: a new TStringField(40) = one unchecked add-column VARCHAR(40), not taken by --apply.</summary>
    [Test] procedure A1_Offered;
    /// <summary>A2: a calculated and a lookup field are never offered as columns.</summary>
    [Test]
    [TestCase('calc', 'fkCalculated')]
    [TestCase('lookup', 'fkLookup')]
    [TestCase('internal calc', 'fkInternalCalc')]
    procedure A2_NoColumn(const pKind: string);
    /// <summary>A3: the column type follows the class and its size.</summary>
    [Test]
    [TestCase('string', 'TStringField||VARCHAR(20)', '|')]
    [TestCase('wide', 'TWideStringField|Size = 7|VARCHAR(7)', '|')]
    [TestCase('fixed', 'TStringField|FixedChar = True;Size = 3|CHAR(3)', '|')]
    [TestCase('smallint', 'TSmallintField||SMALLINT', '|')]
    [TestCase('integer', 'TIntegerField||INTEGER', '|')]
    [TestCase('word', 'TWordField||INTEGER', '|')]
    [TestCase('largeint', 'TLargeintField||BIGINT', '|')]
    [TestCase('boolean', 'TBooleanField||BOOLEAN', '|')]
    [TestCase('single', 'TSingleField||FLOAT', '|')]
    [TestCase('float', 'TFloatField||DOUBLE PRECISION', '|')]
    [TestCase('currency', 'TCurrencyField||NUMERIC(18,4)', '|')]
    [TestCase('bcd', 'TBCDField|Precision = 10;Size = 2|NUMERIC(10,2)', '|')]
    [TestCase('bcd small', 'TBCDField|Precision = 9;Size = 2|NUMERIC(9,2)', '|')]
    [TestCase('bcd default', 'TBCDField||NUMERIC(18,4)', '|')]
    [TestCase('fmtbcd', 'TFMTBCDField|Precision = 30;Size = 6|NUMERIC(30,6)', '|')]
    [TestCase('fmtbcd default', 'TFMTBCDField||NUMERIC(18,8)', '|')]
    [TestCase('fmtbcd whole', 'TFMTBCDField|Precision = 12;Size = 0|NUMERIC(12,0)', '|')]
    [TestCase('date', 'TDateField||DATE', '|')]
    [TestCase('time', 'TTimeField||TIME', '|')]
    [TestCase('datetime', 'TDateTimeField||TIMESTAMP', '|')]
    [TestCase('stamp', 'TSQLTimeStampField||TIMESTAMP', '|')]
    [TestCase('stamp zone', 'TSQLTimeStampOffsetField||TIMESTAMP WITH TIME ZONE', '|')]
    [TestCase('memo', 'TMemoField|BlobType = ftMemo;Size = 1|BLOB SUB_TYPE 1', '|')]
    [TestCase('blob', 'TBlobField||BLOB SUB_TYPE 0', '|')]
    [TestCase('blob memo', 'TBlobField|BlobType = ftWideMemo|BLOB SUB_TYPE 1', '|')]
    [TestCase('graphic', 'TGraphicField||BLOB SUB_TYPE 0', '|')]
    [TestCase('bytes', 'TBytesField|Size = 8|CHAR(8) CHARACTER SET OCTETS', '|')]
    [TestCase('varbytes', 'TVarBytesField||VARCHAR(16) CHARACTER SET OCTETS', '|')]
    procedure A3_Types(const pClass, pProps, pType: string);
    /// <summary>A4: no provable type or name = BLOCKED as before, with the reason.</summary>
    [Test]
    [TestCase('autoinc', 'TAutoIncField|NOTE||TAutoIncField', '|')]
    [TestCase('variant', 'TVariantField|NOTE||TVariantField', '|')]
    [TestCase('guid', 'TGuidField|NOTE||TGuidField', '|')]
    [TestCase('long', 'TStringField|NOTE|Size = 40000|32765', '|')]
    [TestCase('digits', 'TFMTBCDField|NOTE|Precision = 39;Size = 2|38', '|')]
    [TestCase('scale', 'TBCDField|NOTE|Precision = 2;Size = 4|scale', '|')]
    [TestCase('name', 'TStringField|Order Note|Size = 4|name', '|')]
    [TestCase('system', 'TStringField|RDB$NOTE|Size = 4|name', '|')]
    procedure A4_Blocked(const pClass, pName, pProps, pReason: string);
    /// <summary>A5: `all` in a --select file leaves an add-column out; its id takes it, once.</summary>
    [Test] procedure A5_Select;
    /// <summary>A6: two forms that disagree give two alternatives; both together are refused.</summary>
    [Test] procedure A6_Disagree;
    /// <summary>A7: a dataset that only copies another one proves no column.</summary>
    [Test] procedure A7_Copy;
    /// <summary>A8: the applied column is the last one of `repo ddl`, with its precision.</summary>
    [Test] procedure A8_Ddl;
    /// <summary>A9: `alter-table --dry-run` prints the exact ALTER.</summary>
    [Test] procedure A9_Alter;
    /// <summary>A10: the JSON change has the op add-column and is not checked.</summary>
    [Test] procedure A10_Json;
    /// <summary>A11: the type cells are those `refresh-schema` writes for such a column: it finds nothing to change after the ALTER.</summary>
    [Test] procedure A11_SameAsSchema;
    [Test] procedure A12_EventSideStays;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Engine;

const
  NOTE_LINE = 'add-column DL_FIELDS_INFO DEMO_ORDER|NOTE:  -> ';
  NOTE_RX = 'add-column DL_FIELDS_INFO DEMO_ORDER\|NOTE: ';
  BLOCKED = '  BLOCKED: not a column of DEMO_ORDER in the repository schema facts';
  NO_FIREBIRD = 'SKIP: no Firebird 4 on this machine';

procedure TDLV290Fev29dAddColumnTest.Setup;
begin
  Prepare;
end;

procedure TDLV290Fev29dAddColumnTest.TearDown;
begin
  Clean;
end;

procedure TDLV290Fev29dAddColumnTest.Form(const pFieldClass, pName, pProps, pFile: string);
var
  VProps, VProp: string;
begin
  VProps := '';
  for VProp in pProps.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    VProps := VProps + '      ' + VProp + #13#10;
  WriteFile(pFile, ['object frmOrder: TfrmOrder', '  object tblOrder: TFDTable', '    TableName = ''DEMO_ORDER''',
    '    object tblOrderQTY: TIntegerField', '      FieldName = ''QTY''', '    end',
    '    object tblOrderNOTE: ' + pFieldClass, '      FieldName = ''' + pName + '''', VProps + '    end', '  end', 'end']);
end;

function TDLV290Fev29dAddColumnTest.Read(const pMore: TArray<string>): string;
begin
  Result := Ok(TArray<string>.Create('read-dfm', '--direction', 'dfm-to-repo', '--dfm', PathOf('uOrder.dfm')) + pMore).StdOut.Replace(#13, '');
end;

procedure TDLV290Fev29dAddColumnTest.A1_Offered;
var
  VText: string;
begin
  Form('TStringField', 'NOTE', 'Size = 40');
  VText := Read(['--apply']);
  Assert.Contains(VText, NOTE_LINE + 'VARCHAR(40); from TStringField');
  Assert.IsMatch(NOTE_RX + '[^\n]*\n  \(unchecked\)', VText);
  Assert.IsFalse(VText.Contains('BLOCKED'), VText);
  Assert.AreEqual('', Scalar('SELECT FIELD_NAME FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''NOTE'''), 'not without its id');
end;

procedure TDLV290Fev29dAddColumnTest.A2_NoColumn(const pKind: string);
var
  VText: string;
begin
  Form('TStringField', 'NOTE', 'FieldKind = ' + pKind + ';Size = 40');
  VText := Read;
  Assert.Contains(VText, 'insert DL_FIELDS_INFO DEMO_ORDER|NOTE:');
  Assert.IsFalse(VText.Contains('add-column'), VText);
end;

procedure TDLV290Fev29dAddColumnTest.A3_Types(const pClass, pProps, pType: string);
begin
  Form(pClass, 'NOTE', pProps);
  Assert.Contains(Read, NOTE_LINE + pType + '; from ' + pClass);
end;

procedure TDLV290Fev29dAddColumnTest.A4_Blocked(const pClass, pName, pProps, pReason: string);
var
  VText: string;
begin
  Form(pClass, pName, pProps);
  VText := Read;
  Assert.IsFalse(VText.Contains('add-column'), VText);
  Assert.IsMatch('\n' + BLOCKED + '; [^\n]*' + pReason.Replace('$', '\$'), VText);
end;

procedure TDLV290Fev29dAddColumnTest.A5_Select;
var
  VText: string;
begin
  Form('TStringField', 'NOTE', 'Size = 40');
  VText := Read(['--select', SelectFile(['all'])]);
  Assert.AreEqual('', Scalar('SELECT FIELD_NAME FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''NOTE'''), VText);
  VText := Read;
  Assert.AreNotEqual('', IdOf(VText, NOTE_RX), VText);
  Assert.Contains(Read(['--select', SelectFile([IdOf(VText, NOTE_RX)])]), 'applied: 1 changes');
  Assert.AreEqual('37/40/40/1/string/AsString', Scalar('SELECT FIELD_TYPE || ''/'' || CHAR_LENGTH || ''/'' || STRING_SIZE || ''/'' || FIELD_KIND ' +
    '|| ''/'' || VAR_TYPE || ''/'' || FIELD_AS_TYPE FROM DL_FIELDS_INFO WHERE FIELD_NAME = ''NOTE'''));
  VText := Read;
  Assert.IsFalse(VText.Contains('NOTE'), 'a second read finds nothing: ' + VText);
end;

procedure TDLV290Fev29dAddColumnTest.A6_Disagree;
var
  VText: string;
  VResult: TDLRunResult;
  VFiles: string;
begin
  Form('TStringField', 'NOTE', 'Size = 40');
  Form('TMemoField', 'NOTE', '', 'uSecond.dfm');
  VFiles := PathOf('uOrder.dfm') + ';' + PathOf('uSecond.dfm');
  VText := Ok(['read-dfm', '--direction', 'dfm-to-repo', '--dfm', VFiles]).StdOut;
  Assert.Contains(VText, NOTE_LINE + 'VARCHAR(40)');
  Assert.Contains(VText, NOTE_LINE + 'BLOB SUB_TYPE 1');
  VResult := Engine(['read-dfm', '--direction', 'dfm-to-repo', '--dfm', VFiles, '--select',
    SelectFile([IdOf(VText, NOTE_RX + ' -> VARCHAR'), IdOf(VText, NOTE_RX + ' -> BLOB')])]);
  Assert.AreEqual<Integer>(1, VResult.ExitCode, VResult.Both);
  Assert.Contains(VResult.Both, 'set the same value');
end;

procedure TDLV290Fev29dAddColumnTest.A7_Copy;
var
  VText: string;
begin
  WriteFile('uOrder.dfm', ['object frmOrder: TfrmOrder', '  object tblOrder: TFDTable', '    TableName = ''DEMO_ORDER''', '  end',
    '  object memOrder: TkbmMemTable', '    AttachedTo = tblOrder', '    object memOrderNOTE: TStringField', '      FieldName = ''NOTE''',
    '    end', '  end', 'end']);
  VText := Read;
  Assert.IsFalse(VText.Contains('add-column'), VText);
  Assert.Contains(VText, BLOCKED + '; ');
end;

procedure TDLV290Fev29dAddColumnTest.A8_Ddl;
var
  VText: string;
begin
  Form('TBCDField', 'AMOUNT', 'Precision = 12;Size = 3');
  VText := Read;
  Read(['--select', SelectFile([IdOf(VText, 'add-column')])]);
  VText := Ddl;
  Assert.IsMatch('(?s)FLAG"? BOOLEAN.*AMOUNT"? NUMERIC\(12, ?3\)', VText);
end;

procedure TDLV290Fev29dAddColumnTest.A9_Alter;
var
  VText: string;
begin
  Form('TStringField', 'NOTE', 'Size = 40');
  VText := Read;
  Read(['--select', SelectFile([IdOf(VText, NOTE_RX)])]);
  VText := AlterDryRun;
  if VText = '' then
    Assert.Pass(NO_FIREBIRD);
  Assert.Contains(VText, 'ALTER TABLE "DEMO_ORDER" ADD "NOTE" VARCHAR(40)');
  Assert.IsFalse(VText.Contains('DROP'), VText);
end;

procedure TDLV290Fev29dAddColumnTest.A10_Json;
var
  VText: string;
begin
  Form('TBCDField', 'NOTE', 'Precision = 10;Size = 2');
  VText := Read(['--json']);
  Assert.IsMatch('"op":"add-column","target":"DL_FIELDS_INFO DEMO_ORDER\|NOTE","prop":"","old":"","new":"NUMERIC\(10,2\); from TBCDField[^}]*"checked":false,"blocked":""',
    VText);
end;

procedure TDLV290Fev29dAddColumnTest.A11_SameAsSchema;
var
  VText: string;
begin
  Form('TBCDField', 'NOTE', 'Precision = 10;Size = 2');
  VText := Read;
  Read(['--select', SelectFile([IdOf(VText, NOTE_RX)])]);
  VText := Ok(['refresh-schema', '--ddl', WriteFile('after.sql', ['CREATE TABLE DEMO_ORDER (ORDER_ID BIGINT NOT NULL, QTY INTEGER, ' +
    'PRICE NUMERIC(10,2), CUSTOMER VARCHAR(60), FLAG BOOLEAN, NOTE NUMERIC(10,2), CONSTRAINT PK_DEMO_ORDER PRIMARY KEY (ORDER_ID));'])]).StdOut;
  Assert.IsFalse(VText.Contains('DEMO_ORDER|NOTE'), VText);
end;

procedure TDLV290Fev29dAddColumnTest.A12_EventSideStays;
const
  SQL_SIDE = 'SELECT SIDE || ''/'' || SIDE_SOURCE FROM DL_EVENT_SIDES WHERE ITEM_NAME = ''QTY''';
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(PathOf('demo.dlrepo'), False);
  try
    VConn.ExecSQL('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''if {{QTY}} < 0 then Abort;'' WHERE FIELD_NAME = ''QTY''');
  finally
    VConn.Free;
  end;
  Ok(['event-side', '--set', 'DEMO_ORDER.QTY.OnValidate=server']);
  Form('TStringField', 'NOTE', 'Size = 40');
  Read(['--apply']);
  Assert.AreEqual('server/set', Scalar(SQL_SIDE), 'after the form is read back');
  Ok(['event-side', '--derive', '--apply']);
  Assert.AreEqual('server/set', Scalar(SQL_SIDE), 'after --derive');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Fev29dAddColumnTest);

end.
