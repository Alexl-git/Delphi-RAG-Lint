unit DLT.V170rules.GeneratedClasses;

/// <summary>Tests of the 1.70 additions to rules\form-object-without-field.exempt.txt: five classes whose objects the designer creates without a form field (notebook pages, grid row-layout and in-place edit-form items).</summary>
/// <remarks>MEASURE 2026-12-16: 47 of 69 findings on M2022 were these classes, and no object of them has a field anywhere in the project. Positive control: a TButton without a field, in the same form, is still reported. Category v170rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>form-object-without-field on designer-generated sub-objects.</summary>
  [TestFixture]
  [Category('v170rules')]
  TDLV170GeneratedClassesTest = class
  strict private
    FDir: string;
    FJson: string;
  public
    /// <summary>Writes a form with one object of every class, indexes and lints it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An object of the class is not reported.</summary>
    /// <param name="pObject">The object's name in the form.</param>
    [Test]
    [TestCase('TOvcTabPage', 'PageObj')]
    [TestCase('TcxGridTableRowLayoutItem', 'RowItemObj')]
    [TestCase('TcxGridTableRowLayoutGroup', 'RowGroupObj')]
    [TestCase('TcxGridInplaceEditFormLayoutItem', 'EditItemObj')]
    [TestCase('TcxGridInplaceEditFormGroup', 'EditGroupObj')]
    procedure GeneratedObjectIsSilent(const pObject: string);
    /// <summary>Positive control: an ordinary control without a field is still reported.</summary>
    [Test] procedure OrdinaryControlIsReported;
  end;

implementation

uses
  DLT.WorkDir,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine;

const
  RULE = 'form-object-without-field';
  UNIT_TEXT = 'unit uGen;'#13#10'interface'#13#10'uses Vcl.Forms, Vcl.StdCtrls;'#13#10'type'#13#10 +
    '  TGenForm = class(TForm)'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10;

procedure TDLV170GeneratedClassesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v170gen');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  TFile.WriteAllText(TPath.Combine(LSrc, 'uGen.pas'), UNIT_TEXT, TEncoding.ASCII);
  var LForm: string:= 'object GenForm: TGenForm'#13#10'  Left = 0'#13#10'  object Edit1: TEdit'#13#10'    Left = 8'#13#10'  end'#13#10;
  for var LPair: string in ['PageObj: TOvcTabPage', 'RowItemObj: TcxGridTableRowLayoutItem', 'RowGroupObj: TcxGridTableRowLayoutGroup',
    'EditItemObj: TcxGridInplaceEditFormLayoutItem', 'EditGroupObj: TcxGridInplaceEditFormGroup', 'PlainObj: TButton'] do
    LForm:= LForm + '  object ' + LPair + #13#10'    Tag = 1'#13#10'  end'#13#10;
  TFile.WriteAllText(TPath.Combine(LSrc, 'uGen.dfm'), LForm + 'end'#13#10, TEncoding.ASCII);
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, 'gen.sqlite');
  TDLEngine.Run(['index', LSrc, '--db', LDb], FDir);
  FJson:= TDLEngine.Run(['lint-all', '--db', LDb, '--library-db', 'none', '--rule', RULE, '--json', '--quiet', '--config', LCfg], FDir).StdOut;
end;

procedure TDLV170GeneratedClassesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ True when a finding of RULE names the object. }
function Reported(const pJson, pObject: string): Boolean;
begin
  Result:= False;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint-all gave no JSON array: ' + pJson);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if (LItem.GetValue<string>('rule', '') = RULE) and LItem.GetValue<string>('message', '').Contains(pObject) then Result:= True;
  finally
    LRoot.Free;
  end;
end;

procedure TDLV170GeneratedClassesTest.GeneratedObjectIsSilent(const pObject: string);
begin
  Assert.IsFalse(Reported(FJson, pObject), FJson);
end;

procedure TDLV170GeneratedClassesTest.OrdinaryControlIsReported;
begin
  Assert.IsTrue(Reported(FJson, 'PlainObj'), FJson);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170GeneratedClassesTest);

end.
