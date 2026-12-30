unit DLT.V3131fields.Flow;

/// <summary>2.13.1: the way of the fields of one query into the repository (read-dfm) and into a second query (write-dfm) and its grid
/// (write-grid): captions, classes, Visible, blocked inputs, columns of the dataset.</summary>
/// <remarks>Spec: docs\wiki\field-repository-forms.md. Fixture tests\fixtures\fieldrepo\flow3131 (uOpen, uCap: orders.sql; uSrc, uPart: d.sql).
/// Category v3131fields.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>read-dfm, write-dfm and write-grid over two queries of one table.</summary>
  [TestFixture]
  [Category('v3131fields')]
  TDLV3131FlowTest = class
  strict private
    FDir: string;
    FRepo: string;
    function RunRepo(const pArgs: array of string): TDLRunResult;
    function Start(const pDdl, pSource: string): TDLRunResult;
    function Cell(const pField, pColumn: string): string;
    function TextOf(const pFile: string): string;
  public
    /// <summary>A copy of the forms and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A caption that is the field name in another case is stored and written to the second query.</summary>
    [Test] procedure L1_CaptionInAnotherCase;
    /// <summary>Another caption for a stored one is reported as a conflict and not stored.</summary>
    [Test] procedure L2_CaptionConflict;
    /// <summary>A calculated TCurrencyField, TBCDField, TFMTBCDField, TSingleField, TExtendedField and TFloatField comes back in its
    /// class.</summary>
    [Test] procedure K1_NumberClassesComeBack;
    /// <summary>A repository row of an older version (AsFloat, double) still gives a TFloatField.</summary>
    [Test] procedure K2_OlderRowStaysFloat;
    /// <summary>Visible = False is listed, stored and written; a field without it is unknown and gets no offer.</summary>
    [Test] procedure V1_VisibleAsTheFormSays;
    /// <summary>A repository made before 2.13.1: False may be the value of a new row, so a new field does not get it.</summary>
    [Test] procedure V2_OlderRepositoryIsNotTrusted;
    /// <summary>A calculated field that reads a blocked field, also over another one, is blocked with that reason.</summary>
    [Test] procedure B1_InputBlocked;
    /// <summary>The same fields in a query that returns the input are added.</summary>
    [Test] procedure B2_InputThere;
    /// <summary>write-grid --apply writes the columns of the dataset only; the others are listed unchecked and can be selected.</summary>
    [Test] procedure G1_ColumnsOfTheDataset;
    /// <summary>sync-events --dataset: the events of one dataset go to another dataset of the same form; the source dataset stays as
    /// it is.</summary>
    [Test] procedure S1_SameForm;
    /// <summary>The source form as a target without --dataset, and a dataset the form does not have: usage errors, nothing
    /// written.</summary>
    [Test] procedure S2_UsageErrors;
    /// <summary>A person sets VISIBLE True for a field a form hides: showing it is offered unchecked, --apply leaves it hidden.</summary>
    [Test] procedure V3_ShownByHand;
    /// <summary>A repository made by 2.12 (its own backup): --apply hides no field, new or old; the hidden field is hidden by choosing its line
    /// in a second run, as the wiki says.</summary>
    [Test] procedure V4_RepositoryOf212;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

const
  NL = #13#10;
  READ_ON = 'dfm-to-repo';
  WRITE_ON = 'repo-to-dfm';
  FIELDS_OPEN = 'ORDER_ID,ORDER_DATE,QTY,PRICE,TAX_RATE,AMOUNT,NET,TAX';

procedure TDLV3131FlowTest.Setup;
begin
  FDir := TDLWorkDir.New('v3131flow');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\flow3131'), FDir);
  FRepo := TPath.Combine(FDir, 'r.sqlite');
end;

procedure TDLV3131FlowTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV3131FlowTest.RunRepo(const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs + ['--repo', FRepo], FDir);
end;

{ An empty repository, the tables of the DDL and the fields of the first form; the result is that of the read. }
function TDLV3131FlowTest.Start(const pDdl, pSource: string): TDLRunResult;
begin
  Result := RunRepo(['init']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
  Result := RunRepo(['seed-fb', '--ddl', pDdl, '--apply']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
  Result := RunRepo(['read-dfm', '--dfm', pSource, '--direction', READ_ON, '--apply']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
end;

{ One value of ORDERS; NULL = (null). }
function TDLV3131FlowTest.Cell(const pField, pColumn: string): string;
var
  VConn: TFDConnection;
  VValue: Variant;
begin
  VConn := OpenRepository(FRepo, True);
  try
    VValue := VConn.ExecSQLScalar('SELECT COALESCE(CAST("' + pColumn + '" AS TEXT), ''(null)'') FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''ORDERS'' AND '
      + '"FIELD_NAME" = ' + QuotedStr(pField));
    Result := VValue;
  finally
    VConn.Free;
  end;
end;

function TDLV3131FlowTest.TextOf(const pFile: string): string;
begin
  Result := TFile.ReadAllText(TPath.Combine(FDir, pFile), TEncoding.ANSI);
end;

{ The object block of one field of a form. }
function FieldBlock(const pDfm, pComponent: string): string;
var
  VFirst: Integer;
begin
  VFirst := pDfm.IndexOf('object ' + pComponent + ':');
  Result := if VFirst < 0 then '' else pDfm.Substring(VFirst, pDfm.IndexOf(NL + '    end', VFirst) - VFirst);
end;

procedure TDLV3131FlowTest.L1_CaptionInAnotherCase;
var
  VR: TDLRunResult;
begin
  Start('orders.sql', 'uOpen.dfm');
  Assert.AreEqual('Net', Cell('NET', 'DISPLAY_LABEL'));
  Assert.AreEqual('Tax', Cell('TAX', 'DISPLAY_LABEL'));
  VR := RunRepo(['write-dfm', '--dfm', 'uHalf.dfm', '--dataset', 'qryHalf', '--names', FIELDS_OPEN, '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(FieldBlock(TextOf('uHalf.dfm'), 'qryHalfNET'), 'DisplayLabel = ''Net''');
  Assert.Contains(FieldBlock(TextOf('uHalf.dfm'), 'qryHalfTAX'), 'DisplayLabel = ''Tax''');
end;

procedure TDLV3131FlowTest.L2_CaptionConflict;
var
  VR: TDLRunResult;
  VOld: string;
begin
  Start('orders.sql', 'uOpen.dfm');
  VOld := Cell('QTY', 'DISPLAY_LABEL');
  Assert.AreEqual('Quantity', VOld, 'control');
  VR := RunRepo(['read-dfm', '--dfm', 'uCap.dfm', '--direction', READ_ON, '--apply']);
  Assert.Contains(VR.Both, 'ORDERS.QTY DISPLAY_LABEL: repository caption kept');
  Assert.Contains(VR.Both, 'says Qty');
  Assert.AreEqual(VOld, Cell('QTY', 'DISPLAY_LABEL'));
end;

{ Forms with one dataset of six calculated fields, in every number class; the target has none of them. }
procedure MakeClassForms(const pDir: string);
const
  CLASSES: array[0..5] of string = ('TCurrencyField', 'TBCDField', 'TFMTBCDField', 'TSingleField', 'TExtendedField', 'TFloatField');
  UNIT_TEXT = 'unit %0:s;'#13#10'interface'#13#10'uses'#13#10'  System.Classes, Data.DB, Data.FMTBcd, FireDAC.Comp.Client;'#13#10'type'#13#10
    + '  Tdm%0:s = class(TDataModule)'#13#10'    q: TFDQuery;'#13#10'%1:s  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10;
  FORM_TEXT = 'object dm%0:s: Tdm%0:s'#13#10'  Height = 150'#13#10'  Width = 215'#13#10'  object q: TFDQuery'#13#10
    + '    UpdateOptions.UpdateTableName = ''ORDERS'''#13#10'    SQL.Strings = ('#13#10'      ''SELECT ORDER_ID FROM ORDERS'')'#13#10
    + '    object qORDER_ID: TIntegerField'#13#10'      FieldName = ''ORDER_ID'''#13#10'    end'#13#10'%1:s  end'#13#10'end'#13#10;
var
  VI: Integer;
  VFields, VObjects: string;
begin
  VFields := '    qORDER_ID: TIntegerField;' + NL;
  VObjects := '';
  TFile.WriteAllText(TPath.Combine(pDir, 'uTo.pas'), Format(UNIT_TEXT, ['uTo', VFields]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'uTo.dfm'), Format(FORM_TEXT, ['uTo', VObjects]), TEncoding.ASCII);
  for VI := 0 to High(CLASSES) do
  begin
    VFields := VFields + Format('    qN%d: %s;', [VI, CLASSES[VI]]) + NL;  // dl:ok concat-in-loop@18c4 -- five fixed classes
    VObjects := VObjects + Format('    object qN%d: %s'#13#10'      FieldKind = fkCalculated'#13#10'      FieldName = ''N%0:d'''#13#10'      Calculated = True'#13#10  // dl:ok concat-in-loop@0b78 -- five fixed classes
      + '    end'#13#10, [VI, CLASSES[VI]]);
  end;
  TFile.WriteAllText(TPath.Combine(pDir, 'uFrom.pas'), Format(UNIT_TEXT, ['uFrom', VFields]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'uFrom.dfm'), Format(FORM_TEXT, ['uFrom', VObjects]), TEncoding.ASCII);
end;

procedure TDLV3131FlowTest.K1_NumberClassesComeBack;
var
  VR: TDLRunResult;
  VText: string;
begin
  MakeClassForms(FDir);
  Start('orders.sql', 'uFrom.dfm');
  VR := RunRepo(['write-dfm', '--dfm', 'uTo.dfm', '--dataset', 'q', '--names', 'ORDER_ID,N0,N1,N2,N3,N4,N5', '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := TextOf('uTo.dfm');
  Assert.Contains(VText, 'object qN0: TCurrencyField');
  Assert.Contains(VText, 'object qN1: TBCDField');
  Assert.Contains(VText, 'object qN2: TFMTBCDField');
  Assert.Contains(VText, 'object qN3: TSingleField');
  Assert.Contains(VText, 'object qN4: TExtendedField');
  Assert.Contains(VText, 'object qN5: TFloatField');
  Assert.Contains(TextOf('uTo.pas'), 'qN0: TCurrencyField;');
end;

procedure TDLV3131FlowTest.K2_OlderRowStaysFloat;
var
  VR: TDLRunResult;
  VConn: TFDConnection;
begin
  MakeClassForms(FDir);
  Start('orders.sql', 'uFrom.dfm');
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "VAR_TYPE" = ''double'' WHERE "FIELD_NAME" = ''N0''');
  finally
    VConn.Free;
  end;
  VR := RunRepo(['write-dfm', '--dfm', 'uTo.dfm', '--dataset', 'q', '--names', 'ORDER_ID,N0', '--direction', WRITE_ON, '--apply']);
  Assert.Contains(TextOf('uTo.dfm'), 'object qN0: TFloatField', VR.Both);
end;

procedure TDLV3131FlowTest.V1_VisibleAsTheFormSays;
var
  VR: TDLRunResult;
  VText: string;
begin
  VR := Start('d.sql', 'uSrc.dfm');
  Assert.Contains(VR.Both, 'ORDERS|CUSTOMER_ID VISIBLE: True -> False');
  Assert.AreEqual('0', Cell('CUSTOMER_ID', 'VISIBLE'));
  Assert.AreEqual('1', Cell('ORDER_ID', 'VISIBLE'));
  VR := RunRepo(['write-dfm', '--dfm', 'uSrc.dfm', '--dataset', 'qB', '--direction', WRITE_ON]);
  VText := VR.Both;
  Assert.Contains(VText, 'qBCUSTOMER_ID Visible: True -> False', 'the field the form hides');
  Assert.AreEqual<Integer>(1, Length(VText.Split([' Visible: '])) - 1, 'and no other field: ' + VText);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', 'ORDER_ID,CUSTOMER_ID,QTY', '--direction', WRITE_ON]);
  Assert.Contains(VR.Both, 'BLOCKED: the SQL does not return it', 'control: qP does not read CUSTOMER_ID');
  TFile.WriteAllText(TPath.Combine(FDir, 'uPart.dfm'), TextOf('uPart.dfm').Replace('SELECT ORDER_ID, QTY FROM', 'SELECT ORDER_ID, CUSTOMER_ID, QTY FROM'), TEncoding.ASCII);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', 'ORDER_ID,CUSTOMER_ID,QTY', '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(FieldBlock(TextOf('uPart.dfm'), 'qPCUSTOMER_ID'), 'Visible = False');
  Assert.DoesNotContain(FieldBlock(TextOf('uPart.dfm'), 'qPQTY'), 'Visible');
end;

procedure TDLV3131FlowTest.V2_OlderRepositoryIsNotTrusted;
var
  VR: TDLRunResult;
  VConn: TFDConnection;
begin
  RunRepo(['init']);
  RunRepo(['seed-fb', '--ddl', 'd.sql', '--apply']);
  VConn := OpenRepository(FRepo, False);
  try // what 2.13.0 and older leave behind
    VConn.ExecSQL('DELETE FROM "DL_META" WHERE "META_KEY" = ''visible_stated''');
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "VISIBLE" = 0');  // dl:ok sql-update-delete-without-where@851a -- every row of the test repository, as older versions seeded it
  finally
    VConn.Free;
  end;
  VR := RunRepo(['read-dfm', '--dfm', 'uSrc.dfm', '--direction', READ_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', 'ORDER_ID,QTY', '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf('uPart.dfm'), 'object qPQTY');
  Assert.DoesNotContain(FieldBlock(TextOf('uPart.dfm'), 'qPQTY'), 'Visible', 'a new field is not hidden by a new-row value');
end;

const
  FIELDS_SRC = 'ORDER_ID,QTY,PRICE,AMOUNT,GROSS,REBATE';

procedure TDLV3131FlowTest.B1_InputBlocked;
var
  VR: TDLRunResult;
  VField: string;
begin
  Start('d.sql', 'uSrc.dfm');
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', FIELDS_SRC, '--direction', WRITE_ON, '--apply']);
  Assert.Contains(VR.Both, 'BLOCKED: it reads PRICE, which is blocked: the SQL does not return it');
  Assert.Contains(VR.Both, 'BLOCKED: it reads GROSS, which is blocked: it reads PRICE, which is blocked: the SQL does not return it');
  Assert.Contains(TextOf('uPart.dfm'), 'object qPQTY', 'control: the run writes');
  for VField in ['PRICE', 'AMOUNT', 'GROSS', 'REBATE'] do
  begin
    Assert.DoesNotContain(TextOf('uPart.dfm'), 'object qP' + VField);
    Assert.DoesNotContain(TextOf('uPart.pas'), 'qP' + VField);
  end;
end;

procedure TDLV3131FlowTest.B2_InputThere;
var
  VR: TDLRunResult;
  VField: string;
begin
  Start('d.sql', 'uSrc.dfm');
  TFile.WriteAllText(TPath.Combine(FDir, 'uPart.dfm'), TextOf('uPart.dfm').Replace('SELECT ORDER_ID, QTY FROM', 'SELECT ORDER_ID, QTY, PRICE FROM'), TEncoding.ASCII);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', FIELDS_SRC, '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  for VField in ['PRICE', 'AMOUNT', 'GROSS', 'REBATE'] do
    Assert.Contains(TextOf('uPart.dfm'), 'object qP' + VField, VR.Both);
end;

procedure TDLV3131FlowTest.G1_ColumnsOfTheDataset;
var
  VR: TDLRunResult;
  VText, VPlan, VId, VLine: string;
  VIsPrice: Boolean;
begin
  Start('d.sql', 'uSrc.dfm');
  RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', 'ORDER_ID,QTY', '--direction', WRITE_ON, '--apply']);
  VR := RunRepo(['write-grid', '--dfm', 'uPart.dfm', '--to', 'tvqP', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := TextOf('uPart.dfm');
  Assert.Contains(VText, 'DataBinding.FieldName = ''ORDER_ID''', VR.Both);
  Assert.Contains(VText, 'DataBinding.FieldName = ''QTY''', VR.Both);
  Assert.AreEqual<Integer>(2, Length(VText.Split(['DataBinding.FieldName'])) - 1, 'only the fields of qP: ' + VR.Both);
  VR := RunRepo(['write-grid', '--dfm', 'uPart.dfm', '--to', 'tvqP']);
  VPlan := '';
  VId := '';
  VIsPrice := False;
  for VLine in VR.Both.Replace(#13, '').Split([#10]) do
  begin
    if VLine.StartsWith('# plan ') then
      VPlan := VLine;
    if VIsPrice then
      Assert.AreEqual('(unchecked)', VLine.Trim, 'the line behind the change');
    VIsPrice := VLine.StartsWith('[') and VLine.Contains('PRICE');
    if VIsPrice then
      VId := VLine.Substring(1, VLine.IndexOf(']') - 1);
  end;
  Assert.IsTrue(VId <> '', 'PRICE is still a choice: ' + VR.Both);
  TFile.WriteAllText(TPath.Combine(FDir, 'pick.txt'), VPlan + NL + VId + NL, TEncoding.ASCII);
  VR := RunRepo(['write-grid', '--dfm', 'uPart.dfm', '--to', 'tvqP', '--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf('uPart.dfm'), 'DataBinding.FieldName = ''PRICE''', VR.Both);
end;

procedure TDLV3131FlowTest.S1_SameForm;
var
  VR: TDLRunResult;
  VPas, VOld, VCalc: string;
begin
  RunRepo(['init']);
  RunRepo(['seed-fb', '--ddl', 'd.sql', '--apply']);
  VOld := TextOf('uSrc.pas');
  VR := RunRepo(['sync-events', '--from', 'uSrc.dfm', '--dataset', 'qA', '--to', 'uSrc.dfm', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VPas := TextOf('uSrc.pas');
  Assert.Contains(VPas, 'procedure TfrmSrc.qBQTYValidate(Sender: TField);', VR.Both);
  Assert.Contains(VPas, 'if qBQTY.AsInteger < 0 then', VR.Both);
  Assert.Contains(VPas, 'procedure TfrmSrc.qBSTATUSGetText(', VR.Both);
  Assert.Contains(FieldBlock(TextOf('uSrc.dfm'), 'qBQTY'), 'OnValidate = qBQTYValidate');
  VCalc := VOld.Substring(VOld.IndexOf('procedure TfrmSrc.qACalcFields'), VOld.IndexOf('procedure TfrmSrc.qAQTYValidate') - VOld.IndexOf('procedure TfrmSrc.qACalcFields'));
  Assert.Contains(VPas, VCalc, 'the source dataset stays as it is');
  Assert.DoesNotContain(VR.Both, 'update uSrc.dfm qA', 'nothing is offered to the source dataset');
  VR := RunRepo(['sync-events', '--from', 'uSrc.dfm', '--dataset', 'qA', '--to', 'uSrc.dfm', '--apply']);
  Assert.AreEqual(VPas, TextOf('uSrc.pas'), 'second run: ' + VR.Both);
end;

procedure TDLV3131FlowTest.S2_UsageErrors;
const
  EXIT_USAGE = 2;
var
  VR: TDLRunResult;
  VOld: string;
begin
  RunRepo(['init']);
  VOld := TextOf('uSrc.pas');
  VR := RunRepo(['sync-events', '--from', 'uSrc.dfm', '--to', 'uSrc.dfm', '--apply']);
  Assert.AreEqual<Integer>(EXIT_USAGE, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, '--dataset <name>');
  VR := RunRepo(['sync-events', '--from', 'uSrc.dfm', '--dataset', 'qNone', '--to', 'uSrc.dfm', '--apply']);
  Assert.AreEqual<Integer>(EXIT_USAGE, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'uSrc.dfm has no dataset qNone');
  Assert.AreEqual(VOld, TextOf('uSrc.pas'));
end;
procedure TDLV3131FlowTest.V3_ShownByHand;
var
  VR: TDLRunResult;
  VConn: TFDConnection;
begin
  Start('d.sql', 'uSrc.dfm');
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "VISIBLE" = 1, "DISPLAY_LABEL" = ''Customer'' WHERE "FIELD_NAME" = ''CUSTOMER_ID''');
  finally
    VConn.Free;
  end;
  VR := RunRepo(['write-dfm', '--dfm', 'uSrc.dfm', '--dataset', 'qA', '--direction', WRITE_ON, '--apply']);
  Assert.Contains(VR.Both.Replace(#13, ''), 'qACUSTOMER_ID Visible: False -> True'#10'  (unchecked)');
  Assert.Contains(FieldBlock(TextOf('uSrc.dfm'), 'qACUSTOMER_ID'), 'Visible = False');
end;
procedure TDLV3131FlowTest.V4_RepositoryOf212;
var
  VR: TDLRunResult;
  VPlan, VId, VLine: string;
begin
  VR := RunRepo(['restore', '--in', 'made-by-2.12.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  TFile.WriteAllText(TPath.Combine(FDir, 'uPart.dfm'), TextOf('uPart.dfm').Replace('SELECT ORDER_ID, QTY FROM', 'SELECT ORDER_ID, CUSTOMER_ID, QTY FROM'), TEncoding.ASCII);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--names', 'ORDER_ID,CUSTOMER_ID,QTY', '--direction', WRITE_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf('uPart.dfm'), 'object qPCUSTOMER_ID');
  Assert.DoesNotContain(TextOf('uPart.dfm'), 'Visible = False', 'nothing is hidden by a new-row value');
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--direction', WRITE_ON]);
  VPlan := '';
  VId := '';
  for VLine in VR.Both.Replace(#13, '').Split([#10]) do
    if VLine.StartsWith('# plan ') then
      VPlan := VLine
    else if VLine.Contains('qPCUSTOMER_ID Visible: True -> False') then
      VId := VLine.Substring(1, VLine.IndexOf(']') - 1);
  Assert.IsTrue(VId <> '', VR.Both);
  TFile.WriteAllText(TPath.Combine(FDir, 'pick.txt'), VPlan + NL + VId + NL, TEncoding.ASCII);
  VR := RunRepo(['write-dfm', '--dfm', 'uPart.dfm', '--dataset', 'qP', '--direction', WRITE_ON, '--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(FieldBlock(TextOf('uPart.dfm'), 'qPCUSTOMER_ID'), 'Visible = False');
  Assert.DoesNotContain(FieldBlock(TextOf('uPart.dfm'), 'qPQTY'), 'Visible');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV3131FlowTest);

end.
