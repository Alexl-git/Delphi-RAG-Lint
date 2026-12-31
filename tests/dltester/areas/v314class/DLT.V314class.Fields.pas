unit DLT.V314class.Fields;

/// <summary>2.14: a persistent field gets the class FireDAC opens the dataset with, or the class a form states; read-dfm names a loop
/// between calculated fields.</summary>
/// <remarks>Spec: docs\wiki\repo-write-dfm.md. The classes are measured: tests\fixtures\fieldrepo\class314\measured.txt, made by
/// tests\fieldrepo\FieldClassMeasure.dpr. Category v314class.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>read-dfm and write-dfm over data modules with one dataset of table T.</summary>
  [TestFixture]
  [Category('v314class')]
  TDLV314ClassTest = class
  strict private
    FDir: string;
    FRepo: string;
    function RunRepo(const pArgs: array of string): TDLRunResult;
    procedure Make(const pName, pDataset: string; const pFields: TArray<string>; const pCalcCode: string = '');
    procedure Start(const pDdl: string);
    function ReadForm(const pName: string): string;
    function Write(const pName, pFields: string; const pCharset: string = ''): string;
    procedure Connect(const pName, pConnection: string; const pParams: string = '');
    function TextOf(const pFile: string): string;
    function Cell(const pField, pColumn: string): string;
  public
    /// <summary>An empty work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Every measured column type gets the class, and where it counts the Size, FireDAC gives it.</summary>
    [Test] procedure M1_EveryTypeAsMeasured;
    /// <summary>The two reported columns are in the measured table: NUMERIC(15,2) and NUMERIC(5,2).</summary>
    [Test] procedure M2_TheTableHasBothNumericCases;
    /// <summary>A BDE query keeps the classes it got before 2.14.</summary>
    [Test] procedure B1_BdeAsBefore;
    /// <summary>The class a FireDAC form states is stored beside the other properties and written into another form; the types of the
    /// schema stay.</summary>
    [Test] procedure S1_StatedClassIsKept;
    /// <summary>The class FireDAC gives anyway is not stored.</summary>
    [Test] procedure S2_UsualClassIsNotStored;
    /// <summary>A BDE form says nothing about the class, and does not remove a stored one.</summary>
    [Test] procedure S3_BdeFormSaysNothing;
    /// <summary>A stored class of another sort than the column has now is not used, with a warning.</summary>
    [Test] procedure S4_TypeOfTheColumnChanged;
    /// <summary>The class an older write-dfm wrote is named, not stored, and can be selected.</summary>
    [Test] procedure D1_OlderClassIsNamed;
    /// <summary>An older form: another class is offered unchecked; selected, form and unit get it without the Size.</summary>
    [Test] procedure O1_OlderFormIsRepaired;
    /// <summary>TMyQuery = class(TFDQuery) and TMyMem = class(TFDMemTable), known from the index of the project, get the classes of
    /// FireDAC; without an index the dataset is planned as before.</summary>
    [Test] procedure O2_OwnDescendant;
    /// <summary>read-dfm stores the class a form states on an own descendant of TFDQuery, once the index of the project knows it (2.15).</summary>
    [Test] procedure O3_OwnDescendantIsRead;
    /// <summary>Two calculated fields that need each other are named, also when the repository has one of them.</summary>
    [Test] procedure L1_LoopIsNamed;
    /// <summary>Calculated fields that read each other in one direction give no warning.</summary>
    [Test] procedure L2_NoLoop;
    /// <summary>With a known character set of the connection every text type gets the measured class: 20 types, 8 connections.</summary>
    [Test] procedure T1_TextAsMeasured;
    /// <summary>The character set comes from the TFDConnection of the form, or of the data module the dataset names.</summary>
    [Test] procedure T2_CharsetOfTheConnection;
    /// <summary>Not known: text fields as before 2.14, one warning that says why, no offer for existing fields.</summary>
    [Test] procedure T3_UnknownIsAsBefore;
    /// <summary>Known: a string field FireDAC refuses is offered, unchecked; a memo field never; read-dfm names the same field and
    /// stores no text class.</summary>
    [Test] procedure T4_ExistingTextFields;
    /// <summary>A --charset that Firebird does not have, OCTETS and a missing value are refused by both verbs.</summary>
    [Test] procedure T5_WrongCharsetOption;  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

const
  NL = #13#10;
  DDL_MONEY = 'CREATE TABLE T (ID INTEGER NOT NULL, PRICE NUMERIC(15,2), RATE NUMERIC(5,2), Q4 NUMERIC(18,4), N1 VARCHAR(10), PRIMARY KEY (ID));';
  ALL_MONEY = 'ID,PRICE,RATE,Q4';

procedure TDLV314ClassTest.Setup;
begin
  FDir := TDLWorkDir.New('v314class');
  FRepo := TPath.Combine(FDir, 'r.sqlite');
end;

procedure TDLV314ClassTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV314ClassTest.RunRepo(const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs + ['--repo', FRepo], FDir);
end;

{ A data module with dataset q of class pDataset on table T. A field: 'NAME TClass' and further DFM lines after '|'; a calculated
  one: '*NAME TClass'. pCalcCode = the statements of OnCalcFields. }
procedure TDLV314ClassTest.Make(const pName, pDataset: string; const pFields: TArray<string>; const pCalcCode: string);
var
  VField, VName, VClass, VLine, VDfm, VPas: string;
  VParts, VHead, VObjects, VDecls: TArray<string>;
  VIsCalc: Boolean;
begin
  VObjects := nil;
  VDecls := nil;
  for VField in pFields do
  begin
    VParts := VField.Split(['|']);
    VHead := VParts[0].Split([' ']);
    VIsCalc := VHead[0].StartsWith('*');
    VName := VHead[0].Replace('*', '');
    VClass := VHead[1];
    VDecls := VDecls + ['    q' + VName + ': ' + VClass + ';' + NL];
    VObjects := VObjects + ['    object q' + VName + ': ' + VClass + NL];
    if VIsCalc then
      VObjects := VObjects + ['      FieldKind = fkCalculated' + NL];
    VObjects := VObjects + ['      FieldName = ' + QuotedStr(VName) + NL];
    if VIsCalc then
      VObjects := VObjects + ['      Calculated = True' + NL];
    for VLine in Copy(VParts, 1) do
      VObjects := VObjects + ['      ' + VLine + NL];
    VObjects := VObjects + ['    end' + NL];
  end;
  VDfm := 'object dm' + pName + ': Tdm' + pName + NL + '  Height = 150' + NL + '  Width = 215' + NL + '  object q: ' + pDataset + NL
    + (if pCalcCode = '' then '' else '    OnCalcFields = qCalcFields' + NL)
    + (if pDataset = 'TFDQuery' then '    UpdateOptions.UpdateTableName = ''T''' + NL else '')
    + '    SQL.Strings = (' + NL + '      ''SELECT * FROM T'')' + NL + string.Join('', VObjects) + '  end' + NL + 'end' + NL;
  VPas := 'unit ' + pName + ';' + NL + 'interface' + NL + 'uses' + NL + '  System.Classes, Data.DB, FireDAC.Comp.Client;' + NL + 'type' + NL
    + '  Tdm' + pName + ' = class(TDataModule)' + NL + '    q: ' + pDataset + ';' + NL + string.Join('', VDecls)
    + (if pCalcCode = '' then '' else '    procedure qCalcFields(DataSet: TDataSet);' + NL) + '  end;' + NL + 'implementation' + NL + '{$R *.dfm}' + NL
    + (if pCalcCode = '' then '' else 'procedure Tdm' + pName + '.qCalcFields(DataSet: TDataSet);' + NL + 'begin' + NL + '  ' + pCalcCode + NL + 'end;' + NL)
    + 'end.' + NL;
  TFile.WriteAllText(TPath.Combine(FDir, pName + '.dfm'), VDfm, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, pName + '.pas'), VPas, TEncoding.ASCII);
end;

procedure TDLV314ClassTest.Start(const pDdl: string);
var
  VR: TDLRunResult;
begin
  TFile.WriteAllText(TPath.Combine(FDir, 't.sql'), pDdl + NL, TEncoding.ASCII);
  VR := RunRepo(['init']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := RunRepo(['seed-fb', '--ddl', 't.sql', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

function TDLV314ClassTest.ReadForm(const pName: string): string;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', pName + '.dfm', '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Result := VR.Both;
end;

function TDLV314ClassTest.Write(const pName, pFields, pCharset: string): string;
var
  VR: TDLRunResult;
begin
  if pCharset = '' then
    VR := RunRepo(['write-dfm', '--dfm', pName + '.dfm', '--dataset', 'q', '--names', pFields, '--direction', 'repo-to-dfm', '--apply'])
  else
    VR := RunRepo(['write-dfm', '--dfm', pName + '.dfm', '--dataset', 'q', '--names', pFields, '--direction', 'repo-to-dfm', '--apply', '--charset', pCharset]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Result := VR.Both;
end;

{ Gives dataset q a Connection; a name without a dot is a TFDConnection of the same module with the Params lines pParams ('|'
  between them). }
procedure TDLV314ClassTest.Connect(const pName, pConnection, pParams: string);
var
  VText, VLines: string;
begin
  VText := TextOf(pName + '.dfm').Replace('  object q: TFDQuery' + NL, '  object q: TFDQuery' + NL + '    Connection = ' + pConnection + NL);
  if not pConnection.Contains('.') then
  begin
    VLines := if pParams = '' then '' else '    Params.Strings = (' + NL + '      ''' + pParams.Replace('|', '''' + NL + '      ''') + ''')' + NL;
    VText := VText.Replace('  object q: TFDQuery' + NL, '  object ' + pConnection + ': TFDConnection' + NL + VLines + '  end' + NL + '  object q: TFDQuery' + NL);
  end;
  TFile.WriteAllText(TPath.Combine(FDir, pName + '.dfm'), VText, TEncoding.ASCII);
end;

function TDLV314ClassTest.TextOf(const pFile: string): string;
begin
  Result := TFile.ReadAllText(TPath.Combine(FDir, pFile), TEncoding.ANSI);
end;

{ One value of table T; NULL = (null), line ends as '; '. }
function TDLV314ClassTest.Cell(const pField, pColumn: string): string;
var
  VConn: TFDConnection;
  VValue: Variant;
begin
  VConn := OpenRepository(FRepo, True);
  try
    VValue := VConn.ExecSQLScalar('SELECT COALESCE(CAST("' + pColumn + '" AS TEXT), ''(null)'') FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''T'' AND '
      + '"FIELD_NAME" = ' + QuotedStr(pField));
    Result := VValue;
    Result := Result.Replace(#13#10, '; ').Replace(#10, '; ');
  finally
    VConn.Free;
  end;
end;

{ The object block of one field. }
function FieldBlock(const pDfm, pComponent: string): string;
var
  VFirst: Integer;
begin
  VFirst := pDfm.IndexOf('object ' + pComponent + ':');
  Result := if VFirst < 0 then '' else pDfm.Substring(VFirst, pDfm.IndexOf(NL + '    end', VFirst) - VFirst);
end;

{ The first group of a match, '' = no match. }
function Found(const pText, pPattern: string): string;
var
  VMatch: TMatch;
begin
  VMatch := TRegEx.Match(pText, pPattern);
  Result := if VMatch.Success then VMatch.Groups[1].Value else '';
end;

{ The lines of measured.txt: type, class, Size, accepted classes. }
function Measured: TArray<TArray<string>>;
var
  VLine: string;
begin
  Result := nil;
  for VLine in TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\fieldrepo\class314\measured.txt')) do
    if (VLine <> '') and not VLine.StartsWith('#') then
      Result := Result + [VLine.Split([#9])];
end;

procedure TDLV314ClassTest.M1_EveryTypeAsMeasured;
const
  WITH_SIZE = ';TBCDField;TBytesField;TVarBytesField;TStringField;TWideStringField;';
  ACCEPTED_TOO: array[0..0] of string = ('BLOB SUB_TYPE TEXT CHARACTER SET UTF8');
  DEFAULT_SIZES: array[0..4] of string = ('TBCDField=4', 'TBytesField=16', 'TVarBytesField=16', 'TStringField=20', 'TWideStringField=20');
var
  VTypes: TArray<TArray<string>>;
  VText, VBlock, VClass, VSize, VWrong, VSizeLine: string;
  VColumns, VNames: TArray<string>;
  VI: Integer;
begin
  VTypes := Measured;
  Assert.AreEqual<Integer>(173, Length(VTypes), 'control');
  VColumns := ['  ID INTEGER NOT NULL'];
  VNames := ['ID'];
  for VI := 0 to High(VTypes) do
  begin
    VColumns := VColumns + ['  C' + VI.ToString + ' ' + VTypes[VI][0]];
    VNames := VNames + ['C' + VI.ToString];
  end;
  Start('CREATE TABLE T (' + NL + string.Join(',' + NL, VColumns) + ',' + NL + '  PRIMARY KEY (ID));');
  Make('uAll', 'TFDQuery', ['ID TIntegerField']);
  Write('uAll', string.Join(',', VNames), 'none');
  VText := TextOf('uAll.dfm');
  VWrong := '';
  for VI := 0 to High(VTypes) do
  begin
    VBlock := FieldBlock(VText, 'qC' + VI.ToString);
    VClass := Found(VBlock, '^object \w+: (\w+)');
    { A text blob in UTF8: narrow and wide memo open it. }
    if (VClass <> VTypes[VI][1]) and not (MatchStr(VTypes[VI][0], ACCEPTED_TOO) and ContainsStr(' ' + VTypes[VI][3] + ' ', ' ' + VClass + ' ')) then
      VWrong := VWrong + NL + VTypes[VI][0] + ': ' + VClass + ', FireDAC gives ' + VTypes[VI][1]
    else if ContainsStr(WITH_SIZE, ';' + VClass + ';') then
    begin
      VSizeLine := Found(VBlock, ' Size = (\d+)');
      VSize := if VSizeLine = '' then DEFAULT_SIZES[IndexStr(VClass, ['TBCDField', 'TBytesField', 'TVarBytesField', 'TStringField', 'TWideStringField'])].Split(['='])[1]
        else VSizeLine;
      if VSize <> VTypes[VI][2] then
        VWrong := VWrong + NL + VTypes[VI][0] + ': Size ' + VSize + ', FireDAC gives ' + VTypes[VI][2];
    end;
  end;
  Assert.AreEqual('', VWrong);
end;

procedure TDLV314ClassTest.M2_TheTableHasBothNumericCases;
var
  VRow: TArray<string>;
  VFound: Integer;
begin
  VFound := 0;
  for VRow in Measured do
    if VRow[0] = 'NUMERIC(15,2)' then
    begin
      Inc(VFound);
      Assert.AreEqual('TFMTBCDField', VRow[1]);
      Assert.AreEqual('TFMTBCDField', VRow[3], 'the only class FireDAC accepts');
    end
    else if VRow[0] = 'NUMERIC(5,2)' then
    begin
      Inc(VFound);
      Assert.AreEqual('TCurrencyField', VRow[1]);
    end;
  Assert.AreEqual<Integer>(2, VFound);
end;

procedure TDLV314ClassTest.B1_BdeAsBefore;
var
  VText: string;
begin
  Start(DDL_MONEY);
  Make('uBde', 'TQuery', ['ID TIntegerField']);
  Write('uBde', ALL_MONEY);
  VText := TextOf('uBde.dfm');
  Assert.Contains(VText, 'object qPRICE: TBCDField');
  Assert.Contains(FieldBlock(VText, 'qPRICE'), 'Size = 2');
  Assert.Contains(VText, 'object qRATE: TBCDField');
  Assert.Contains(FieldBlock(VText, 'qRATE'), 'Size = 2');
end;

procedure TDLV314ClassTest.S1_StatedClassIsKept;
var
  VText, VAsType, VVarType: string;
begin
  Start(DDL_MONEY);
  VAsType := Cell('RATE', 'FIELD_AS_TYPE');
  VVarType := Cell('RATE', 'VAR_TYPE');
  Make('uA', 'TFDQuery', ['ID TFDAutoIncField', 'PRICE TFMTBCDField|Precision = 15|Size = 2', 'RATE TFloatField|Required = True']);
  VText := ReadForm('uA');
  Assert.AreEqual('Required = True; ClassName = TFloatField', Cell('RATE', 'FIELD_PROPS'), VText);
  Assert.AreEqual('ClassName = TFDAutoIncField', Cell('ID', 'FIELD_PROPS'));
  Assert.AreEqual(VAsType, Cell('RATE', 'FIELD_AS_TYPE'), 'the ORM generator reads it');
  Assert.AreEqual(VVarType, Cell('RATE', 'VAR_TYPE'), 'the ORM generator reads it');
  Make('uB', 'TFDQuery', ['N1 TStringField|Size = 10']);
  VText := Write('uB', ALL_MONEY + ',N1');
  Assert.DoesNotContain(VText, 'not written');
  VText := TextOf('uB.dfm');
  Assert.Contains(VText, 'object qRATE: TFloatField');
  Assert.Contains(FieldBlock(VText, 'qRATE'), 'Required = True');
  Assert.DoesNotContain(VText, 'ClassName');
  Assert.Contains(VText, 'object qID: TFDAutoIncField');
  Assert.Contains(VText, 'object qPRICE: TFMTBCDField');
  Assert.Contains(TextOf('uB.pas'), 'qRATE: TFloatField;');
  VText := ReadForm('uB');
  Assert.DoesNotContain(VText, 'FIELD_PROPS: ', 'reading the written form changes nothing');
end;

procedure TDLV314ClassTest.S2_UsualClassIsNotStored;
begin
  Start(DDL_MONEY);
  Make('uA', 'TFDQuery', ['ID TIntegerField', 'PRICE TFMTBCDField', 'RATE TCurrencyField', 'Q4 TBCDField', 'N1 TWideStringField|Size = 10']);
  ReadForm('uA');
  Assert.AreEqual('(null)', Cell('PRICE', 'FIELD_PROPS'));
  Assert.AreEqual('(null)', Cell('RATE', 'FIELD_PROPS'));
  Assert.AreEqual('(null)', Cell('Q4', 'FIELD_PROPS'));
  Assert.AreEqual('(null)', Cell('N1', 'FIELD_PROPS'));
end;

procedure TDLV314ClassTest.S3_BdeFormSaysNothing;
begin
  Start(DDL_MONEY);
  Make('uBde', 'TQuery', ['PRICE TFloatField', 'RATE TFloatField|Required = True']);
  ReadForm('uBde');
  Assert.AreEqual('(null)', Cell('PRICE', 'FIELD_PROPS'));
  Assert.AreEqual('Required = True', Cell('RATE', 'FIELD_PROPS'));
  Make('uA', 'TFDQuery', ['RATE TFloatField|Required = True']);
  ReadForm('uA');
  Assert.AreEqual('Required = True; ClassName = TFloatField', Cell('RATE', 'FIELD_PROPS'), 'control');
  Make('uBde', 'TQuery', ['RATE TBCDField|Required = True|Precision = 5']);
  ReadForm('uBde');
  Assert.AreEqual('Required = True; Precision = 5; ClassName = TFloatField', Cell('RATE', 'FIELD_PROPS'));
end;

procedure TDLV314ClassTest.S4_TypeOfTheColumnChanged;
var
  VConn: TFDConnection;
  VText: string;
begin
  Start(DDL_MONEY);
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "FIELD_PROPS" = ''ClassName = TDateField'' WHERE "FIELD_NAME" = ''RATE''');
  finally
    VConn.Free;
  end;
  Make('uB', 'TFDQuery', ['ID TIntegerField']);
  VText := Write('uB', ALL_MONEY);
  Assert.Contains(VText, 'T.RATE: the stored class TDateField is not used');
  Assert.Contains(TextOf('uB.dfm'), 'object qRATE: TCurrencyField');
end;

procedure TDLV314ClassTest.D1_OlderClassIsNamed;
var
  VText, VPlan, VId: string;
  VR: TDLRunResult;
begin
  Start(DDL_MONEY);
  Make('uOld', 'TFDQuery', ['ID TIntegerField', 'PRICE TBCDField|Precision = 15|Size = 2', 'Q4 TBCDField']);
  VText := ReadForm('uOld');
  Assert.Contains(VText, 'uOld.dfm qPRICE: TBCDField is not stored');
  Assert.DoesNotContain(VText, 'qQ4: TBCDField is not stored');
  Assert.DoesNotContain(Cell('PRICE', 'FIELD_PROPS'), 'ClassName');
  Assert.Contains(Cell('PRICE', 'FIELD_PROPS'), 'Precision = 15');
  VR := RunRepo(['read-dfm', '--dfm', 'uOld.dfm', '--direction', 'dfm-to-repo']);
  VPlan := TRegEx.Match(VR.Both, '(?m)^# plan \w+').Value;
  VId := Found(VR.Both, '(?m)^\[(\d+)\][^\r\n]*T\|PRICE FIELD_PROPS');
  Assert.AreNotEqual('', VId, VR.Both);
  TFile.WriteAllText(TPath.Combine(FDir, 'pick.txt'), VPlan + NL + VId + NL, TEncoding.ASCII);
  VR := RunRepo(['read-dfm', '--dfm', 'uOld.dfm', '--direction', 'dfm-to-repo', '--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(Cell('PRICE', 'FIELD_PROPS'), 'ClassName = TBCDField', VR.Both);
  Assert.Contains(Cell('PRICE', 'FIELD_PROPS'), 'Precision = 15');
  Make('uB', 'TFDQuery', ['ID TIntegerField']);
  Write('uB', ALL_MONEY);
  Assert.Contains(FieldBlock(TextOf('uB.dfm'), 'qPRICE'), 'TBCDField');
  Assert.Contains(FieldBlock(TextOf('uB.dfm'), 'qPRICE'), 'Size = 2');
  Assert.DoesNotContain(ReadForm('uOld'), 'is not stored', 'it is stored now');
end;

procedure TDLV314ClassTest.O2_OwnDescendant;
const
  OWN_UNIT = 'unit uOwn;' + NL + 'interface' + NL + 'uses FireDAC.Comp.Client;' + NL + 'type' + NL + '  TMyBase = class(TFDQuery)' + NL + '  end;' + NL
    + '  TMyQuery = class(TMyBase)' + NL + '  end;' + NL + '  TMyMem = class(TFDMemTable)' + NL + '  end;' + NL + 'implementation' + NL + 'end.' + NL;
var
  VR: TDLRunResult;
begin
  Start(DDL_MONEY);
  TFile.WriteAllText(TPath.Combine(FDir, 'uOwn.pas'), OWN_UNIT, TEncoding.ASCII);
  Make('uNone', 'TMyQuery', ['ID TIntegerField'], '');
  Write('uNone', 'ID,PRICE');
  Assert.Contains(TextOf('uNone.dfm'), 'object qPRICE: TBCDField', 'control: no index');
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  VR := TDLEngine.Run(['index', FDir, '--db', TPath.Combine(FDir, '_D-RAG\own.sqlite')], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Make('uOwnQ', 'TMyQuery', ['ID TIntegerField'], '');
  Write('uOwnQ', 'ID,PRICE,RATE');
  Assert.Contains(TextOf('uOwnQ.dfm'), 'object qPRICE: TFMTBCDField');
  Assert.Contains(TextOf('uOwnQ.dfm'), 'object qRATE: TCurrencyField');
  Make('uOwnM', 'TMyMem', ['ID TIntegerField'], '');
  Write('uOwnM', 'ID,PRICE');
  Assert.Contains(TextOf('uOwnM.dfm'), 'object qPRICE: TFMTBCDField');
  Make('uOldQ', 'TMyQuery', ['ID TIntegerField', 'PRICE TBCDField|Size = 2'], '');
  Assert.Contains(Write('uOldQ', 'ID,PRICE'), 'uOldQ.dfm q: field classes that FireDAC refuses');
end;

procedure TDLV314ClassTest.O3_OwnDescendantIsRead;
const
  OWN_UNIT = 'unit uOwn;' + NL + 'interface' + NL + 'uses FireDAC.Comp.Client;' + NL + 'type' + NL + '  TMyQuery = class(TFDQuery)' + NL + '  end;' + NL
    + 'implementation' + NL + 'end.' + NL;
var
  VR: TDLRunResult;
begin
  Start(DDL_MONEY);
  TFile.WriteAllText(TPath.Combine(FDir, 'uOwn.pas'), OWN_UNIT, TEncoding.ASCII);
  Make('uRead', 'TMyQuery', ['ID TIntegerField', 'RATE TFloatField'], '');
  ReadForm('uRead');
  Assert.DoesNotContain(Cell('RATE', 'FIELD_PROPS'), 'ClassName', 'control: no index');
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  VR := TDLEngine.Run(['index', FDir, '--db', TPath.Combine(FDir, '_D-RAG\own.sqlite')], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  ReadForm('uRead');
  Assert.AreEqual('ClassName = TFloatField', Cell('RATE', 'FIELD_PROPS'));
end;


procedure TDLV314ClassTest.O1_OlderFormIsRepaired;
var
  VText, VPlan: string;
  VPick: TArray<string>;
  VMatch: TMatch;
  VR: TDLRunResult;
begin
  Start(DDL_MONEY);
  Make('uOld', 'TFDQuery', ['ID TIntegerField', 'PRICE TBCDField|Precision = 15|Size = 2', 'RATE TBCDField|DisplayFormat = ''0.##''|Size = 2', 'Q4 TBCDField']);
  VText := Write('uOld', ALL_MONEY);
  Assert.Contains(VText, 'uOld.dfm q: field classes that FireDAC refuses');
  Assert.Contains(VText, 'qPRICE TBCDField -> TFMTBCDField');
  Assert.DoesNotContain(VText, 'qQ4 TBCDField ->');
  Assert.Contains(TextOf('uOld.dfm'), 'object qPRICE: TBCDField', '--apply does not change a class');
  VR := RunRepo(['write-dfm', '--dfm', 'uOld.dfm', '--dataset', 'q', '--direction', 'repo-to-dfm']);
  VPlan := TRegEx.Match(VR.Both, '(?m)^# plan \w+').Value;
  VPick := [VPlan];
  for VMatch in TRegEx.Matches(VR.Both, '(?m)^\[(\d+)\][^\r\n]* class: TBCDField -> ') do
    VPick := VPick + [VMatch.Groups[1].Value];
  TFile.WriteAllText(TPath.Combine(FDir, 'pick.txt'), string.Join(NL, VPick) + NL, TEncoding.ASCII);
  VR := RunRepo(['write-dfm', '--dfm', 'uOld.dfm', '--dataset', 'q', '--direction', 'repo-to-dfm', '--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := TextOf('uOld.dfm');
  Assert.Contains(FieldBlock(VText, 'qPRICE'), 'TFMTBCDField');
  Assert.Contains(FieldBlock(VText, 'qPRICE'), 'Precision = 15');
  Assert.Contains(FieldBlock(VText, 'qPRICE'), 'Size = 2');
  Assert.Contains(FieldBlock(VText, 'qRATE'), 'TCurrencyField');
  Assert.DoesNotContain(FieldBlock(VText, 'qRATE'), 'Size');
  Assert.Contains(FieldBlock(VText, 'qRATE'), 'DisplayFormat = ''0.##''');
  Assert.Contains(TextOf('uOld.pas'), '    qPRICE: TFMTBCDField;' + NL + '    qRATE: TCurrencyField;' + NL + '    qQ4: TBCDField;');
  Assert.DoesNotContain(RunRepo(['write-dfm', '--dfm', 'uOld.dfm', '--dataset', 'q', '--direction', 'repo-to-dfm']).Both, 'FireDAC refuses');
end;

procedure TDLV314ClassTest.L1_LoopIsNamed;
const
  LOOP = 'calculated fields need each other: NET -> TAX -> NET';
var
  VText: string;
begin
  Start(DDL_MONEY);
  Make('uLoop', 'TFDQuery', ['RATE TCurrencyField', '*NET TCurrencyField', '*TAX TCurrencyField'],
    'qNET.AsCurrency := qTAX.AsCurrency * 2;' + NL + '  qTAX.AsCurrency := qNET.AsCurrency + qRATE.AsCurrency;');
  VText := ReadForm('uLoop');
  Assert.Contains(VText, 'T: ' + LOOP);
  { the repository holds NET; a second form closes the loop }
  TFile.Delete(FRepo);
  Start(DDL_MONEY);
  Make('uOne', 'TFDQuery', ['TAX TCurrencyField', '*NET TCurrencyField'], 'qNET.AsCurrency := qTAX.AsCurrency * 2;');
  TFile.WriteAllText(TPath.Combine(FDir, 'uOne.dfm'), TextOf('uOne.dfm').Replace('FieldName = ''TAX''', 'FieldKind = fkCalculated' + NL + '      FieldName = ''TAX'''), TEncoding.ASCII);
  Assert.DoesNotContain(ReadForm('uOne'), 'need each other', 'control');
  Make('uTwo', 'TFDQuery', ['RATE TCurrencyField', '*NET TCurrencyField', '*TAX TCurrencyField'], 'qTAX.AsCurrency := qNET.AsCurrency + qRATE.AsCurrency;');
  Assert.Contains(ReadForm('uTwo'), LOOP);
end;

procedure TDLV314ClassTest.L2_NoLoop;
var
  VText: string;
begin
  Start(DDL_MONEY);
  Make('uLine', 'TFDQuery', ['RATE TCurrencyField', '*NET TCurrencyField', '*TAX TCurrencyField', '*SUM TCurrencyField'],
    'qNET.AsCurrency := qRATE.AsCurrency * 2;' + NL + '  qTAX.AsCurrency := qNET.AsCurrency;' + NL + '  qSUM.AsCurrency := qNET.AsCurrency + qTAX.AsCurrency;');
  VText := ReadForm('uLine');
  Assert.DoesNotContain(VText, 'need each other');
  Assert.Contains(Cell('SUM', 'CALC_BODY'), '{{NET}}', 'control');
end;

const
  DDL_TEXT = 'CREATE DOMAIN D_UTF AS VARCHAR(10) CHARACTER SET UTF8;' + NL + 'CREATE TABLE T (ID INTEGER NOT NULL, V_UTF VARCHAR(10) CHARACTER SET UTF8, '
    + 'C_UTF CHAR(10) CHARACTER SET UTF8, V_WIN VARCHAR(10) CHARACTER SET WIN1252, V_NONE VARCHAR(10) CHARACTER SET NONE, V_DOM D_UTF, '
    + 'B_UTF BLOB SUB_TYPE TEXT CHARACTER SET UTF8, PRIMARY KEY (ID));';
  ALL_TEXT = 'ID,V_UTF,C_UTF,V_WIN,V_NONE,V_DOM,B_UTF';
  TEXT_FIELDS: array[0..5] of string = ('qV_UTF', 'qC_UTF', 'qV_WIN', 'qV_NONE', 'qV_DOM', 'qB_UTF');
  WARN_UNKNOWN = 'depends on the character set of the connection, which is not known';

{ N = narrow, W = wide, ? = missing, for each of TEXT_FIELDS. }
function Widths(const pDfm: string): string;
var
  VName, VClass: string;
begin
  Result := '';
  for VName in TEXT_FIELDS do
  begin
    VClass := Found(pDfm, 'object ' + VName + ': (\w+)');
    Result := Result + (if VClass = '' then '?' else if VClass.StartsWith('TWide') then 'W' else 'N');
  end;
end;

procedure TDLV314ClassTest.T1_TextAsMeasured;
var
  VRows: TArray<TArray<string>>;
  VRow: TArray<string>;
  VColumns, VNames, VCharsets: TArray<string>;
  VLine, VText, VBlock, VWrong, VCharset: string;
  VI, VAt: Integer;
begin
  VRows := nil;
  VCharsets := nil;
  for VLine in TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\fieldrepo\class314\textclass.txt')) do
    if not VLine.StartsWith('#') then
    begin
      VRow := VLine.Split([#9]);
      VRows := VRows + [VRow];
      if IndexStr(VRow[0], VCharsets) < 0 then
        VCharsets := VCharsets + [VRow[0]];
    end;
  Assert.AreEqual<Integer>(8, Length(VCharsets), 'control');
  Assert.AreEqual<Integer>(8 * 20, Length(VRows), 'control');
  VColumns := ['  ID INTEGER NOT NULL'];
  VNames := ['ID'];
  for VI := 0 to 19 do
  begin
    VColumns := VColumns + ['  C' + VI.ToString + ' ' + VRows[VI][1]];
    VNames := VNames + ['C' + VI.ToString];
  end;
  Start('CREATE TABLE T (' + NL + string.Join(',' + NL, VColumns) + ',' + NL + '  PRIMARY KEY (ID));');
  VWrong := '';
  VAt := 0;
  for VCharset in VCharsets do
  begin
    Make('uText', 'TFDQuery', ['ID TIntegerField']);
    VText := Write('uText', string.Join(',', VNames), if VCharset = '-' then 'none' else VCharset);
    Assert.DoesNotContain(VText, WARN_UNKNOWN);
    VText := TextOf('uText.dfm');
    for VI := 0 to 19 do
    begin
      VBlock := FieldBlock(VText, 'qC' + VI.ToString);
      if Found(VBlock, '^object \w+: (\w+)') <> VRows[VAt][2] then
        VWrong := VWrong + NL + string.Join(' ', VRows[VAt]) + ' but: ' + Found(VBlock, '^object \w+: (\w+)');
      Inc(VAt);
    end;
  end;
  Assert.AreEqual('', VWrong);
end;

procedure TDLV314ClassTest.T2_CharsetOfTheConnection;
begin
  Start(DDL_TEXT);
  Make('uWin', 'TFDQuery', ['ID TIntegerField']);
  Connect('uWin', 'conA', 'DriverID=FB|CharacterSet=WIN1252');
  Assert.DoesNotContain(Write('uWin', ALL_TEXT), WARN_UNKNOWN);
  Assert.AreEqual('NNNNNN', Widths(TextOf('uWin.dfm')));
  Make('uUtf', 'TFDQuery', ['ID TIntegerField']);
  Connect('uUtf', 'conA', 'CharacterSet=UTF8|DriverID=FB');
  Write('uUtf', ALL_TEXT);
  Assert.AreEqual('WWWNWW', Widths(TextOf('uUtf.dfm')));
  Make('uNone', 'TFDQuery', ['ID TIntegerField']);
  Connect('uNone', 'conA', 'CharacterSet=NONE');
  Write('uNone', ALL_TEXT);
  Assert.AreEqual('WWNNWN', Widths(TextOf('uNone.dfm')));
  { the connection is on the data module uUtf; the option wins over the DFM }
  Make('uForm', 'TFDQuery', ['ID TIntegerField']);
  Connect('uForm', 'dmuUtf.conA');
  Write('uForm', ALL_TEXT);
  Assert.AreEqual('WWWNWW', Widths(TextOf('uForm.dfm')), 'data module');
  Make('uForm', 'TFDQuery', ['ID TIntegerField']);
  Connect('uForm', 'dmuUtf.conA');
  Write('uForm', ALL_TEXT, 'win1251');
  Assert.AreEqual('NNNNNN', Widths(TextOf('uForm.dfm')), 'option');
end;

procedure TDLV314ClassTest.T3_UnknownIsAsBefore;
var
  VText: string;
begin
  Start(DDL_TEXT);
  Make('uBare', 'TFDQuery', ['ID TIntegerField']);
  VText := Write('uBare', ALL_TEXT);
  Assert.Contains(VText, WARN_UNKNOWN);
  Assert.Contains(VText, 'uBare.dfm q (the DFM does not name its connection)');
  Assert.Contains(VText, '--charset <name|none>');
  Assert.AreEqual<Integer>(1, TRegEx.Matches(VText, WARN_UNKNOWN).Count);
  Assert.AreEqual('NNNNWN', Widths(TextOf('uBare.dfm')), 'as 2.13.1');
  Make('uRun', 'TFDQuery', ['ID TIntegerField', 'V_WIN TWideStringField|Size = 10']);
  Connect('uRun', 'conA', 'DriverID=FB');
  VText := Write('uRun', ALL_TEXT);
  Assert.Contains(VText, 'the connection conA states no CharacterSet in uRun.dfm');
  Assert.AreEqual('WWWWWW', Widths(TextOf('uRun.dfm')), 'as the first string field, as 2.13.1');
  Assert.DoesNotContain(VText, 'that FireDAC refuses');
  Make('uCode', 'TFDQuery', ['ID TIntegerField'], 'conA.Params.Values[''CharacterSet''] := ''UTF8'';');
  Connect('uCode', 'conA', 'CharacterSet=WIN1252');
  Assert.Contains(Write('uCode', ALL_TEXT), 'uCode.pas names CharacterSet in its code');
  Make('uLost', 'TFDQuery', ['ID TIntegerField']);
  Connect('uLost', 'dmLost.conA');
  Assert.Contains(Write('uLost', ALL_TEXT), 'the data module dmLost of the connection is not found');
  { a column in NONE has one class in every connection, a memo field two: nothing to say }
  Make('uSure', 'TFDQuery', ['ID TIntegerField']);
  Assert.DoesNotContain(Write('uSure', 'ID,V_NONE,B_UTF'), WARN_UNKNOWN);
end;

procedure TDLV314ClassTest.T4_ExistingTextFields;
const
  OFFER = 'qV_UTF TWideStringField -> TStringField';
var
  VText: string;
begin
  Start(DDL_TEXT);
  Make('uOld', 'TFDQuery', ['ID TIntegerField', 'V_UTF TWideStringField|Size = 10', 'V_WIN TStringField|Size = 10', 'B_UTF TWideMemoField|BlobType = ftWideMemo']);
  Assert.DoesNotContain(Write('uOld', 'ID,V_UTF,V_WIN,B_UTF'), 'that FireDAC refuses', 'unknown');
  VText := ReadForm('uOld');
  Assert.DoesNotContain(VText, 'that FireDAC refuses', 'unknown');
  Connect('uOld', 'conA', 'CharacterSet=WIN1252');
  VText := Write('uOld', 'ID,V_UTF,V_WIN,B_UTF');
  Assert.Contains(VText, OFFER);
  Assert.DoesNotContain(VText, 'qB_UTF TWideMemoField ->');
  Assert.DoesNotContain(VText, 'qV_WIN TStringField ->');
  Assert.Contains(TextOf('uOld.dfm'), 'object qV_UTF: TWideStringField', 'unchecked');
  VText := ReadForm('uOld');
  Assert.Contains(VText, 'uOld.dfm q (connection character set WIN1252): text field classes that FireDAC refuses');
  Assert.Contains(VText, OFFER);
  Assert.DoesNotContain(VText, 'qV_WIN TStringField ->');
  Assert.AreEqual('(null)', Cell('V_UTF', 'FIELD_PROPS'));
  VText := RunRepo(['read-dfm', '--dfm', 'uOld.dfm', '--direction', 'dfm-to-repo', '--charset', 'UTF8']).Both;
  Assert.Contains(VText, 'qV_WIN TStringField -> TWideStringField');
  Assert.DoesNotContain(VText, OFFER);
end;

procedure TDLV314ClassTest.T5_WrongCharsetOption;
var
  VValue: string;
  VR: TDLRunResult;
begin
  Start(DDL_TEXT);
  Make('uA', 'TFDQuery', ['ID TIntegerField']);
  for VValue in ['UTF-8', 'WINN1252', 'OCTETS'] do
  begin
    VR := RunRepo(['write-dfm', '--dfm', 'uA.dfm', '--direction', 'repo-to-dfm', '--charset', VValue]);
    Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
    Assert.Contains(VR.Both, VValue + ' is no character set for text');
    VR := RunRepo(['read-dfm', '--dfm', 'uA.dfm', '--direction', 'dfm-to-repo', '--charset', VValue]);
    Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  end;
end;

initialization  TDUnitX.RegisterTestFixture(TDLV314ClassTest);

end.
