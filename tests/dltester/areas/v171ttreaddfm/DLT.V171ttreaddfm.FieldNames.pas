unit DLT.V171ttreaddfm.FieldNames;

/// <summary>1.71 lane TTREADDFM: `repo write-dfm --names` gives a new field the name the code of the unit already uses when
/// nothing declares that name (the field was lost from the form, its code was not); a declared name still gets a number.</summary>
/// <remarks>Spec: docs\wiki\repo-write-dfm.md "Adding and removing fields". Fixture calcorder170 without its NET field.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>The component name of a field write-dfm adds.</summary>
  [TestFixture]
  [Category('v171ttreaddfm')]
  TDLV171FieldNamesTest = class
  strict private
    FKit: TDLGridEventsKit;
    function Plan: string;
    procedure ReplaceInPas(const pFrom, pTo: string);
  public
    /// <summary>The calcorder170 form without the component memOrdersNET and its declaration, and the repository row of NET.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>N1: the code uses memOrdersNET, nothing declares it: the field comes back under that name, in the DFM and in
    /// the class.</summary>
    [Test] procedure N1_NameOfTheCodeIsRestored;
    /// <summary>N2: a variable of that name: the field is memOrdersNET1.</summary>
    [Test] procedure N2_VariableKeepsItsName;
    /// <summary>N3: a variable in a list `A, memOrdersNET: T`, an inline variable or a method of that name: memOrdersNET1.</summary>
    [Test]
    [TestCase('list', 'var|  VA, memOrdersNET, VB: Double;', '|')]
    [TestCase('inline', 'procedure P;begin var memOrdersNET := 1; end;|', '|')]
    [TestCase('method', 'procedure memOrdersNET; begin end;|', '|')]
    [TestCase('constant', 'const memOrdersNET = 1;|', '|')]
    procedure N3_OtherDeclarations(const pHead, pTail: string);
    /// <summary>N4: in an inherited form the ancestor may hold the field: the name gets a number.</summary>
    [Test] procedure N4_InheritedForm;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  NL = #13#10;
  NET_OBJECT = '    object memOrdersNET: TFloatField' + NL + '      FieldKind = fkCalculated' + NL + '      FieldName = ''NET''' + NL +
    '      Calculated = True' + NL + '    end' + NL;
  NET_DECL = '    memOrdersNET: TFloatField;' + NL;
  DFM_LINK = '{$R *.dfm}' + NL;
  RESTORED = 'uCalcOrder170.dfm memOrdersNET: ';
  NUMBERED = 'uCalcOrder170.dfm memOrdersNET1: ';

procedure TDLV171FieldNamesTest.Setup;
var
  VDfm: string;
begin
  FKit := TDLGridEventsKit.New('calcorder170', 'uCalcOrder170');
  VDfm := FKit.DfmText;
  Assert.Contains(VDfm, NET_OBJECT, 'control: the fixture has the field');
  TFile.WriteAllText(FKit.Dfm, VDfm.Replace(NET_OBJECT, ''), TEncoding.ASCII);
  ReplaceInPas(NET_DECL, '');
  FKit.Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED", "FIELD_AS_TYPE") ' +
    'VALUES (''ORDERS'', ''NET'', 2, 1, ''AsFloat'')']);
end;

procedure TDLV171FieldNamesTest.TearDown;
begin
  FKit.Drop;
end;

procedure TDLV171FieldNamesTest.ReplaceInPas(const pFrom, pTo: string);
begin
  Assert.Contains(FKit.PasText, pFrom, 'control: the edit applies');
  FKit.PutPas(FKit.PasText.Replace(pFrom, pTo));
end;

function TDLV171FieldNamesTest.Plan: string;
begin
  Result := FKit.Repo_('write-dfm', ['--dataset', 'memOrders', '--names', 'all', '--direction', 'repo-to-dfm']).Both;
end;

procedure TDLV171FieldNamesTest.N1_NameOfTheCodeIsRestored;
var
  VOut: string;
begin
  Assert.Contains(Plan, RESTORED);
  VOut := FKit.Repo_('write-dfm', ['--dataset', 'memOrders', '--names', 'NET', '--direction', 'repo-to-dfm', '--apply']).Both;
  Assert.Contains(FKit.DfmText, 'object memOrdersNET: TFloatField', VOut);
  Assert.Contains(FKit.PasText, NET_DECL, VOut);
end;

procedure TDLV171FieldNamesTest.N2_VariableKeepsItsName;
begin
  ReplaceInPas('  frmCalcOrder170: TfrmCalcOrder170;', '  frmCalcOrder170: TfrmCalcOrder170;' + NL + '  memOrdersNET: Double;');
  Assert.Contains(Plan, NUMBERED);
end;

procedure TDLV171FieldNamesTest.N3_OtherDeclarations(const pHead, pTail: string);
begin
  ReplaceInPas(DFM_LINK, DFM_LINK + pHead + NL + pTail + NL);
  Assert.Contains(Plan, NUMBERED);
end;

procedure TDLV171FieldNamesTest.N4_InheritedForm;
begin
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace('object frmCalcOrder170', 'inherited frmCalcOrder170'), TEncoding.ASCII);
  Assert.Contains(Plan, NUMBERED);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171FieldNamesTest);

end.
