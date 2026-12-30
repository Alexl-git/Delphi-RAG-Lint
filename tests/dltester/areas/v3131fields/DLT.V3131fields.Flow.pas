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
    function Repo_(const pArgs: array of string): TDLRunResult;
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

function TDLV3131FlowTest.Repo_(const pArgs: array of string): TDLRunResult;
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
  Result := Repo_(['init']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
  Result := Repo_(['seed-fb', '--ddl', pDdl, '--apply']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
  Result := Repo_(['read-dfm', '--dfm', pSource, '--direction', READ_ON, '--apply']);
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
  VR := Repo_(['write-dfm', '--dfm', 'uHalf.dfm', '--dataset', 'qryHalf', '--names', FIELDS_OPEN, '--direction', WRITE_ON, '--apply']);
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
  VR := Repo_(['read-dfm', '--dfm', 'uCap.dfm', '--direction', READ_ON, '--apply']);
  Assert.Contains(VR.Both, 'ORDERS.QTY DISPLAY_LABEL: repository caption kept');
  Assert.Contains(VR.Both, 'says Qty');
  Assert.AreEqual(VOld, Cell('QTY', 'DISPLAY_LABEL'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV3131FlowTest);

end.
