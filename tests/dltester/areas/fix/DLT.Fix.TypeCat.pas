unit DLT.Fix.TypeCat;

/// <summary>`query typecat --name T` classifies a type: float, string, ordinal, boolean, char, pointer, class,
/// interface, enum, alias chains chased to the intrinsic, and unknown for an unknown name.</summary>
/// <remarks>Twin of tests\heritage\run_typecat_test.ps1 (14 checks -> 14 test cases, same expectations).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_typecat_test.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixTypeCatTest = class
  strict private
    FWork: string;
    FDb: string;
  public
    /// <summary>Indexes tests\heritage\typecat.pas once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The category of a type name.</summary>
    /// <param name="pType">Type name.</param>
    /// <param name="pCategory">Expected category.</param>
    [Test]
    [TestCase('Double', 'Double,float')]
    [TestCase('Single', 'Single,float')]
    [TestCase('string', 'string,string')]
    [TestCase('Integer', 'Integer,ordinal')]
    [TestCase('Boolean', 'Boolean,boolean')]
    [TestCase('Char', 'Char,char')]
    [TestCase('Pointer', 'Pointer,pointer')]
    [TestCase('PChar', 'PChar,pointer')]
    [TestCase('TFoo', 'TFoo,class')]
    [TestCase('IFoo', 'IFoo,interface')]
    [TestCase('TColor', 'TColor,enum')]
    [TestCase('TMyFloat', 'TMyFloat,float')]
    [TestCase('TMyAlias', 'TMyAlias,float')]
    [TestCase('TNoSuchType', 'TNoSuchType,unknown')]
    procedure Category(const pType, pCategory: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

procedure TDLFixTypeCatTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('typecat');
  FDb:= TPath.Combine(FWork, 'typecat.sqlite');
  TFX.Index(TFX.Fixture('tests\heritage\typecat.pas'), FDb, FWork);
end;

procedure TDLFixTypeCatTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixTypeCatTest.Category(const pType, pCategory: string);
begin
  var Got: string:= '<no-json>';
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'typecat', '--name', pType, '--db', FDb, '--json'],
    FWork).StdOut, '{');
  try
    if Root is TJSONObject then
      Got:= (if TJSONObject(Root).GetValue('category') = nil then '' else TJSONObject(Root).GetValue('category').Value);
  finally
    Root.Free;
  end;
  Assert.AreEqual(pCategory, Got, True, pType + ' category');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixTypeCatTest);

end.
