unit DLT.V318fixes.DeleteCheck;

/// <summary>2.18: `repo write-dfm` deletes no component that the unit still uses, also when names have letters outside ASCII.</summary>
/// <remarks>The command over a small form, its unit and a repository of its own. Each case writes the form and the unit in a stated
/// code. Spec: docs\wiki\repo-write-dfm.md. Category v318fixes.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>A field that the repository does not select is offered for deletion, or blocked with the reason.</summary>
  [TestFixture]
  [Category('v318fixes')]
  TDLV318DeleteCheck = class
  strict private
    FDir: string;
    function Run(const pName, pField, pFormCode, pUnitCode, pUseInCode: string; const pInForm: string = ''): TDLRunResult;
    function Plan(const pName, pField, pFormCode, pUnitCode, pUseInCode: string; const pInForm: string = ''): string;
    class procedure Blocked(const pPlan, pWhy: string);
    class procedure Free(const pPlan: string);
  public
    /// <summary>A repository that knows the table.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A component with a letter outside ASCII in its name: the whole form is refused, nothing is planned (the two form readers give two
    /// names). In an ANSI form Delphi itself reads no such name.</summary>
    /// <param name="pFormCode">utf8 (with BOM) or ansi.</param>
    /// <param name="pWhy">The reason.</param>
    [Test]
    [TestCase('UTF-8 form', 'utf8,the two DFM readers disagree')]
    [TestCase('ANSI form', 'ansi,Delphi cannot read the DFM text')]
    procedure ComponentNameIsRefused(const pFormCode, pWhy: string);
    /// <summary>The check itself (TDfmUnitDocument.UsesOf and Mentions) finds the use in every code a unit can have, with the same and with
    /// another capital letter.</summary>
    /// <param name="pUnitCode">utf8, utf8-plain (without BOM) or ansi.</param>
    [Test]
    [TestCase('UTF-8 unit', 'utf8')]
    [TestCase('UTF-8 unit without BOM', 'utf8-plain')]
    [TestCase('ANSI unit', 'ansi')]
    procedure UsesOfAName(const pUnitCode: string);
    /// <summary>The unit names the field in a string: blocked in every pair of codes, also as 'GR'#214'SSE' and in small letters.</summary>
    /// <param name="pFormCode">utf8 or ansi.</param>
    /// <param name="pUnitCode">utf8, utf8-plain or ansi.</param>
    [Test]
    [TestCase('UTF-8 form, UTF-8 unit', 'utf8,utf8')]
    [TestCase('UTF-8 form, UTF-8 unit without BOM', 'utf8,utf8-plain')]
    [TestCase('UTF-8 form, ANSI unit', 'utf8,ansi')]
    [TestCase('ANSI form, UTF-8 unit', 'ansi,utf8')]
    procedure FieldInAString(const pFormCode, pUnitCode: string);
    /// <summary>A name of ASCII letters in a string written with character numbers ('Q'#84'Y') is found too.</summary>
    [Test] procedure AsciiFieldWithNumbers;
    /// <summary>The field is named through a constant, or as an index of a name, and that name begins with a letter outside ASCII (2.20).</summary>
    /// <param name="pUnitCode">utf8 or ansi.</param>
    [Test]
    [TestCase('UTF-8 unit', 'utf8')]
    [TestCase('ANSI unit', 'ansi')]
    procedure ThroughANameOutsideAscii(const pUnitCode: string);
    /// <summary>A hard space right behind the name hides no use.</summary>
    [Test] procedure HardSpaceBehindTheName;
    /// <summary>The form names the field: in other capital letters, and with the letter as #nnn.</summary>
    [Test] procedure NamedInTheForm;
    /// <summary>Two codes that nobody states, and a name that differs in the letter outside ASCII only: it cannot be told, so it is blocked.</summary>
    [Test] procedure NotSureIsBlocked;
    /// <summary>Positive control: not used, or another name used: offered for deletion, in UTF-8 and for ASCII names.</summary>
    [Test] procedure UnusedIsOffered;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.FieldRepo.DfmWrite,
  DLT.WorkDir;

const
  REPO = 'r.dlrepo';
  FORM = 'uForm.dfm';
  UNIT_FILE = 'uForm.pas';
  ANSI_PAGE = 1252;
  U_SMALL = #$00FC;
  U_CAPITAL = #$00DC;
  O_SMALL = #$00F6;
  O_CAPITAL = #$00D6;
  E_ACUTE = #$00E9;
  COMPONENT = 'qNPr' + U_SMALL + 'f';
  COLUMN = 'GR' + O_CAPITAL + 'SSE';
  IN_CODE = 'used in the code of the unit';

procedure WriteIn(const pFile, pCode, pText: string);
var
  VText: TBytes;
  VEncoding: TEncoding;
begin
  var VLines: string := pText.Replace(#10, #13#10);
  if pCode = 'ansi' then
  begin
    VEncoding := TEncoding.GetEncoding(ANSI_PAGE);
    try
      VText := VEncoding.GetBytes(VLines);
    finally
      VEncoding.Free;
    end;
  end
  else
    VText := TEncoding.UTF8.GetBytes(VLines);
  if pCode = 'utf8' then
    VText := TEncoding.UTF8.GetPreamble + VText;
  TFile.WriteAllBytes(pFile, VText);
end;

procedure TDLV318DeleteCheck.Setup;
var
  VR: TDLRunResult;
begin
  FDir := TDLWorkDir.New('v318delete');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 't.sql'), 'CREATE TABLE ORDERS (ORDER_ID INTEGER NOT NULL PRIMARY KEY, QTY INTEGER);'#10);
  VR := TDLEngine.Run(['repo', 'init', '--repo', REPO], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := TDLEngine.Run(['repo', 'seed-fb', '--ddl', 't.sql', '--apply', '--repo', REPO], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

procedure TDLV318DeleteCheck.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

{ write-dfm for the selection ORDER_ID: the field pField, shown by the component pName, would be deleted. }
function TDLV318DeleteCheck.Run(const pName, pField, pFormCode, pUnitCode, pUseInCode, pInForm: string): TDLRunResult;
begin
  WriteIn(TPath.Combine(FDir, FORM), pFormCode, 'object frmA: TfrmA'#10'  Caption = ''A'''#10 + pInForm + '  object qN: TFDQuery'#10 +
    '    UpdateOptions.UpdateTableName = ''ORDERS'''#10'    SQL.Strings = ('#10'      ''SELECT * FROM ORDERS'')'#10 +
    '    object qNORDER_ID: TIntegerField'#10'      FieldName = ''ORDER_ID'''#10'    end'#10 +
    '    object ' + pName + ': TIntegerField'#10'      FieldName = ''' + pField + ''''#10'    end'#10'  end'#10'end'#10);
  WriteIn(TPath.Combine(FDir, UNIT_FILE), pUnitCode, 'unit uForm;'#10'interface'#10'uses Vcl.Forms, Data.DB, FireDAC.Comp.Client;'#10'type'#10 +
    '  TfrmA = class(TForm)'#10'    qN: TFDQuery;'#10'    qNORDER_ID: TIntegerField;'#10'    ' + pName + ': TIntegerField;'#10 +
    '    procedure Go;'#10'  end;'#10'implementation'#10'{ caf' + E_ACUTE + ' }'#10'procedure TfrmA.Go;'#10'begin'#10'  ' + pUseInCode + #10'end;'#10'end.'#10);
  Result := TDLEngine.Run(['repo', 'write-dfm', '--repo', REPO, '--dfm', FORM, '--direction', 'repo-to-dfm', '--dataset', 'qN', '--names', 'ORDER_ID'], FDir);
end;

function TDLV318DeleteCheck.Plan(const pName, pField, pFormCode, pUnitCode, pUseInCode, pInForm: string): string;
var
  VR: TDLRunResult;
begin
  VR := Run(pName, pField, pFormCode, pUnitCode, pUseInCode, pInForm);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Result := VR.Both;
  Assert.Contains(Result, '] delete ' + FORM, 'no deletion planned');
end;

class procedure TDLV318DeleteCheck.Blocked(const pPlan, pWhy: string);
begin
  Assert.Contains(pPlan, 'BLOCKED: ' + pWhy);
end;

class procedure TDLV318DeleteCheck.Free(const pPlan: string);
begin
  Assert.DoesNotContain(pPlan, 'BLOCKED: ');
end;

procedure TDLV318DeleteCheck.ComponentNameIsRefused(const pFormCode, pWhy: string);
var
  VR: TDLRunResult;
begin
  VR := Run(COMPONENT, 'QTY2', pFormCode, 'utf8', COMPONENT + '.Clear;');
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, pWhy);
end;

procedure TDLV318DeleteCheck.UsesOfAName(const pUnitCode: string);
const
  OTHER = 'qNPr' + E_ACUTE + 'f';
var
  VForm: TDfmDocument;
  VUnit: TDfmUnitDocument;
  VInForm: string;
begin
  Run(COMPONENT, 'QTY2', 'utf8', pUnitCode, COMPONENT + '.Clear; qnPR' + U_CAPITAL + 'F.Clear; ' + OTHER + '.Clear;');
  VForm := TDfmDocument.Create(TFile.ReadAllBytes(TPath.Combine(FDir, FORM)), FORM);
  try
    VUnit := TDfmUnitDocument.Create(TFile.ReadAllBytes(TPath.Combine(FDir, UNIT_FILE)), UNIT_FILE);
    try
      VInForm := VForm.Objects[High(VForm.Objects)].Name;
      Assert.AreEqual(COMPONENT, VForm.NameText(VInForm));
      Assert.AreEqual<Integer>(3, VUnit.Mentions(COMPONENT)); // the declaration and two uses
      Assert.AreEqual<Integer>(1, VUnit.Mentions(OTHER));
      { in an ANSI unit without a stated page the other letter may be this one }
      Assert.AreEqual<Integer>(if pUnitCode = 'ansi' then 4 else 3, VUnit.UsesOf(VForm, VInForm));
      Assert.AreEqual<Integer>(1, VUnit.UsesOf(VForm, 'qNORDER_ID'));
    finally
      VUnit.Free;
    end;
  finally
    VForm.Free;
  end;
end;

procedure TDLV318DeleteCheck.FieldInAString(const pFormCode, pUnitCode: string);
const
  WHY = 'the unit names ';
begin
  Blocked(Plan('qNX', COLUMN, pFormCode, pUnitCode, 'qN.FieldByName(''' + COLUMN + ''').Clear;'), WHY);
  Blocked(Plan('qNX', COLUMN, pFormCode, pUnitCode, 'qN.FieldByName(''gr' + O_SMALL + 'sse'').Clear;'), WHY);
  Blocked(Plan('qNX', COLUMN, pFormCode, pUnitCode, 'qN.FieldByName(''GR''#214''SSE'').Clear;'), WHY);
  Blocked(Plan('qNX', COLUMN, pFormCode, pUnitCode, 'qN.FieldByName(''GR''#$D6''SSE'').Clear;'), WHY);
end;

procedure TDLV318DeleteCheck.AsciiFieldWithNumbers;
begin
  Blocked(Plan('qNX', 'QTY2', 'utf8', 'utf8', 'qN.FieldByName(''Q''#84''Y2'').Clear;'), 'the unit names ');
  Blocked(Plan('qNX', 'QTY2', 'utf8', 'utf8', 'qN.FieldByName(''QTY2'').Clear;'), 'the unit names ');
end;

procedure TDLV318DeleteCheck.ThroughANameOutsideAscii(const pUnitCode: string);
const
  WHY = 'the unit names ';
  SPELLINGS: array[0..1] of string = ('FELD', O_CAPITAL + 'FELD');
begin
  for var VName: string in SPELLINGS do // the first one is the control
  begin
    Blocked(Plan('qNX', 'QTY2', 'utf8', pUnitCode, 'const ' + VName + ' = ''QTY2''; qN.FieldByName(' + VName + ').Clear;'), WHY);
    Blocked(Plan('qNX', 'QTY2', 'utf8', pUnitCode, VName + '[''QTY2''] := 1;'), WHY);
  end;
end;

procedure TDLV318DeleteCheck.HardSpaceBehindTheName;
const
  HARD_SPACE = #$00A0;
begin
  Blocked(Plan('qNX', 'QTY2', 'utf8', 'utf8', 'qNX' + HARD_SPACE + '.Clear;'), IN_CODE);
  Blocked(Plan('qNX', 'QTY2', 'utf8', 'ansi', 'qNX' + HARD_SPACE + '.Clear;'), IN_CODE);
end;

procedure TDLV318DeleteCheck.NamedInTheForm;
begin
  Blocked(Plan('qNX', COLUMN, 'utf8', 'utf8', '', '  object eA: TDBEdit'#10'    DataField = ''GR''#214''SSE'''#10'  end'#10), 'the DFM names ');
  Blocked(Plan('qNX', COLUMN, 'utf8', 'utf8', '', '  object eA: TDBEdit'#10'    DataField = ''gr' + O_SMALL + 'sse'''#10'  end'#10), 'the DFM names ');
end;

procedure TDLV318DeleteCheck.NotSureIsBlocked;
begin
  Blocked(Plan('qNX', COLUMN, 'utf8', 'ansi', 'qN.FieldByName(''GR' + E_ACUTE + 'SSE'').Clear;'), 'the unit names ');
end;

procedure TDLV318DeleteCheck.UnusedIsOffered;
begin
  Free(Plan('qNX', COLUMN, 'utf8', 'utf8', ''));
  Free(Plan('qNX', COLUMN, 'ansi', 'ansi', ''));
  Free(Plan('qNX', COLUMN, 'utf8', 'utf8', 'qN.FieldByName(''GR' + E_ACUTE + 'SSE'').Clear;'));
  Free(Plan('qNX', 'QTY2', 'utf8', 'utf8', 'qN' + U_SMALL + 'X.Clear; qN.FieldByName(''' + U_SMALL + 'QTY2'').Clear;'));
  Free(Plan('qNX', 'QTY2', 'utf8', 'ansi', 'Caption := ''QTY2'';'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318DeleteCheck);

end.
