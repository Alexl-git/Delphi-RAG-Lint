program FieldClassMeasure;

{$APPTYPE CONSOLE}

{ Measures which TField class FireDAC gives each Firebird column type and which classes it accepts when the dataset is opened
  (default FormatOptions, SQL dialect 3, no CharacterSet). Its output is tests\fixtures\fieldrepo\class314\measured.txt, which
  DLT.V314class.Fields compares with write-dfm. With 	ext it measures the text types against the character sets of the connection:
  tests\fixtures\fieldrepo\class314\textclass.txt.

  FieldClassMeasure <fbclient.dll of a Firebird 4.0 of the same bitness> [new database file] [text]
  Makes a new database (default: measure.fdb beside the program; an existing file is refused). Not part of the battery: it needs
  a Firebird. }

uses
  System.SysUtils, System.Classes, System.IOUtils, Data.DB,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.Stan.Pool, FireDAC.Stan.Param, FireDAC.DApt,
  FireDAC.Phys.FB, FireDAC.Phys.FBDef, FireDAC.Comp.DataSet, FireDAC.Comp.Client, FireDAC.ConsoleUI.Wait;

const
  CLASSES: array[0..28] of TFieldClass = (TIntegerField, TSmallintField, TShortintField, TLongWordField, TLargeintField,
    TFloatField, TCurrencyField, TSingleField, TExtendedField, TBCDField, TFMTBCDField, TStringField, TWideStringField,
    TGuidField, TMemoField, TWideMemoField, TBooleanField, TDateField, TTimeField, TDateTimeField, TSQLTimeStampField,
    TSQLTimeStampOffsetField, TBlobField, TGraphicField, TBinaryField, TBytesField, TVarBytesField, TAutoIncField,
    TFDAutoIncField);
  PRECISIONS: array[0..9] of Integer = (1, 2, 4, 5, 9, 10, 15, 18, 19, 38);
  SCALES: array[0..10] of Integer = (0, 1, 2, 3, 4, 5, 6, 9, 10, 18, 38);
  OTHERS: array[0..26] of string = ('SMALLINT', 'INTEGER', 'BIGINT', 'INT128', 'FLOAT', 'DOUBLE PRECISION', 'DECFLOAT(16)',
    'DECFLOAT(34)', 'DATE', 'TIME', 'TIMESTAMP', 'TIME WITH TIME ZONE', 'TIMESTAMP WITH TIME ZONE', 'BOOLEAN', 'CHAR(10)',
    'VARCHAR(10)', 'CHAR(10) CHARACTER SET UTF8', 'VARCHAR(10) CHARACTER SET UTF8', 'CHAR(10) CHARACTER SET WIN1252',
    'VARCHAR(10) CHARACTER SET WIN1252', 'CHAR(16) CHARACTER SET OCTETS', 'CHAR(8) CHARACTER SET OCTETS',
    'VARCHAR(16) CHARACTER SET OCTETS', 'BLOB SUB_TYPE TEXT', 'BLOB SUB_TYPE TEXT CHARACTER SET UTF8', 'BLOB SUB_TYPE BINARY',
    'VARCHAR(10) CHARACTER SET UNICODE_FSS');

  { CharacterSet of the TFDConnection; '' = not stated }
  CONNECTIONS: array[0..7] of string = ('', 'NONE', 'ASCII', 'UTF8', 'UNICODE_FSS', 'WIN1252', 'WIN1251', 'ISO8859_1');
  TEXT_TYPES: array[0..19] of string = ('CHAR(10) CHARACTER SET NONE', 'CHAR(10) CHARACTER SET ASCII', 'CHAR(10) CHARACTER SET WIN1252',
    'CHAR(10) CHARACTER SET WIN1251', 'CHAR(10) CHARACTER SET UTF8', 'CHAR(10) CHARACTER SET UNICODE_FSS', 'CHAR(10) CHARACTER SET OCTETS',
    'VARCHAR(10) CHARACTER SET NONE', 'VARCHAR(10) CHARACTER SET ASCII', 'VARCHAR(10) CHARACTER SET WIN1252',
    'VARCHAR(10) CHARACTER SET WIN1251', 'VARCHAR(10) CHARACTER SET UTF8', 'VARCHAR(10) CHARACTER SET UNICODE_FSS',
    'VARCHAR(10) CHARACTER SET OCTETS', 'BLOB SUB_TYPE TEXT CHARACTER SET NONE', 'BLOB SUB_TYPE TEXT CHARACTER SET ASCII',
    'BLOB SUB_TYPE TEXT CHARACTER SET WIN1252', 'BLOB SUB_TYPE TEXT CHARACTER SET UTF8', 'BLOB SUB_TYPE TEXT CHARACTER SET UNICODE_FSS',
    'BLOB SUB_TYPE BINARY');

function AllTypes: TArray<string>;
var
  VName, VOther: string;
  VPrecision, VScale: Integer;
begin
  Result := nil;
  for VName in ['NUMERIC', 'DECIMAL'] do
    for VPrecision in PRECISIONS do
      for VScale in SCALES do
        if VScale <= VPrecision then
          Result := Result + [Format('%s(%d,%d)', [VName, VPrecision, VScale])];
  for VOther in OTHERS do
    Result := Result + [VOther];
end;

{ True when a persistent field of the class, with the Size of the column where the class has one, lets the query open. }
function Accepts(pQuery: TFDQuery; pClass: TFieldClass; pSize: Integer): Boolean;
var
  VField: TField;
begin
  VField := pClass.Create(pQuery);
  try
    VField.FieldName := 'C';
    try
      if (VField is TBCDField) or (VField is TFMTBCDField) or (VField is TStringField) or (VField is TBinaryField) then
        VField.Size := pSize;
      VField.DataSet := pQuery;
      pQuery.Open;
      Result := True;
    except
      on EDatabaseError do
        Result := False;
    end;
    pQuery.Close;
  finally
    VField.Free;
  end;
end;

procedure Measure(pConnection: TFDConnection; const pType: string; pIndex: Integer; const pPrefix: string = '');
var
  VQuery: TFDQuery;
  VClass: TFieldClass;
  VGiven, VAccepted: string;
  VSize: Integer;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConnection;
    VQuery.SQL.Text := Format('SELECT C FROM T%d', [pIndex]);
    VQuery.Open;
    VGiven := VQuery.Fields[0].ClassName;
    VSize := VQuery.Fields[0].Size;
    VQuery.Close;
    VAccepted := '';
    for VClass in CLASSES do
      if Accepts(VQuery, VClass, VSize) then
        VAccepted := VAccepted + ' ' + VClass.ClassName;
    Writeln(pPrefix, pType, #9, VGiven, #9, VSize, #9, Trim(VAccepted));
  finally
    VQuery.Free;
  end;
end;

{ Every type with the CharacterSet pCharset of the connection. }
procedure MeasureWith(pConnection: TFDConnection; const pTypes: TArray<string>; const pCharset: string);
var
  VI: Integer;
begin
  pConnection.Close;
  pConnection.Params.Values['CharacterSet'] := pCharset;
  pConnection.Open;
  for VI := 0 to High(pTypes) do
    Measure(pConnection, pTypes[VI], VI, (if pCharset = '' then '-' else pCharset) + #9);
end;

procedure Run(const pLibrary, pDatabase: string; pText: Boolean);
var
  VLink: TFDPhysFBDriverLink;
  VConnection: TFDConnection;
  VTypes: TArray<string>;
  VCharset: string;
  VI: Integer;
begin
  if TFile.Exists(pDatabase) then
    raise EInOutError.Create(pDatabase + ' exists');
  VLink := TFDPhysFBDriverLink.Create(nil);
  VConnection := TFDConnection.Create(nil);
  try
    VLink.VendorLib := pLibrary;
    VConnection.LoginPrompt := False;
    VConnection.Params.Values['DriverID'] := 'FB';
    VConnection.Params.Values['Database'] := pDatabase;
    VConnection.Params.Values['User_Name'] := 'SYSDBA';
    VConnection.Params.Values['OpenMode'] := 'OpenOrCreate';
    VConnection.Open;
    if pText then
    begin
      VTypes := nil;
      for VI := 0 to High(TEXT_TYPES) do
        VTypes := VTypes + [TEXT_TYPES[VI]];
    end
    else
      VTypes := AllTypes;
    for VI := 0 to High(VTypes) do
      VConnection.ExecSQL(Format('CREATE TABLE T%d (C %s)', [VI, VTypes[VI]]));
    if not pText then
      for VI := 0 to High(VTypes) do
        Measure(VConnection, VTypes[VI], VI)
    else
      for VCharset in CONNECTIONS do
        MeasureWith(VConnection, VTypes, VCharset);
  finally
    VConnection.Free;
    VLink.Free;
  end;
end;

begin
  try
    if ParamCount = 0 then
      raise EArgumentException.Create('FieldClassMeasure <fbclient.dll> [new database file] [text]');
    Run(ParamStr(1), if ParamCount > 1 then ParamStr(2) else ExtractFilePath(ParamStr(0)) + 'measure.fdb', SameText(ParamStr(ParamCount), 'text'));
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
