unit DLT.D2b1.DefaultSectionVisibility;

/// <summary>A class member declared before any visibility keyword (the unlabelled default section) is
/// distinguishable in `query --json`: vis_explicit is false there and true under an explicit keyword,
/// while the modifiers text is unchanged.</summary>
/// <remarks>Twin of tests\autotest\run_default_section_visibility.ps1 (19 checks -> 19 tests: index exit
/// plus three checks for each of six members, same expectations; the fixture text is
/// areas\d2b1\fixtures\uVis.pas.txt). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_default_section_visibility.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDefaultSectionTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexCode: Integer;
    function Member(const pName: string; out pHas: Boolean; out pExplicit: Boolean; out pModifiers: string): Boolean;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>The member is indexed and its row has a vis_explicit field.</summary>
    /// <param name="pName">Member name.</param>
    [Test]
    [TestCase('FDefaultField', 'FDefaultField')]
    [TestCase('DefaultMethod', 'DefaultMethod')]
    [TestCase('FPublicField', 'FPublicField')]
    [TestCase('FStrictField', 'FStrictField')]
    [TestCase('FPrivateField', 'FPrivateField')]
    [TestCase('FPublishedField', 'FPublishedField')]
    procedure HasVisExplicitField(const pName: string);
    /// <summary>vis_explicit has the expected value.</summary>
    /// <param name="pName">Member name.</param>
    /// <param name="pExplicit">Expected vis_explicit as True / False.</param>
    [Test]
    [TestCase('FDefaultField', 'FDefaultField,False')]
    [TestCase('DefaultMethod', 'DefaultMethod,False')]
    [TestCase('FPublicField', 'FPublicField,True')]
    [TestCase('FStrictField', 'FStrictField,True')]
    [TestCase('FPrivateField', 'FPrivateField,True')]
    [TestCase('FPublishedField', 'FPublishedField,True')]
    procedure VisExplicitValue(const pName, pExplicit: string);
    /// <summary>The modifiers text is still the visibility keyword.</summary>
    /// <param name="pName">Member name.</param>
    /// <param name="pModifiers">Expected modifiers text.</param>
    [Test]
    [TestCase('FDefaultField', 'FDefaultField,public')]
    [TestCase('DefaultMethod', 'DefaultMethod,public')]
    [TestCase('FPublicField', 'FPublicField,public')]
    [TestCase('FStrictField', 'FStrictField,strict private')]
    [TestCase('FPrivateField', 'FPrivateField,private')]
    [TestCase('FPublishedField', 'FPublishedField,published')]
    procedure ModifiersUnchanged(const pName, pModifiers: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

function TDLD2bDefaultSectionTest.Member(const pName: string; out pHas: Boolean; out pExplicit: Boolean;
  out pModifiers: string): Boolean;
begin
  Result:= False;
  pHas:= False;
  pExplicit:= False;
  pModifiers:= '';
  var Raw: string:= TDLEngine.Run(['query', '--name', pName, '--exact', '--json', '--db', FDb], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    if (Root is TJSONArray) and (TJSONArray(Root).Count > 0) and (TJSONArray(Root).Items[0] is TJSONObject) then
    begin
      Result:= True;
      var Obj: TJSONObject:= TJSONObject(TJSONArray(Root).Items[0]);
      var V: TJSONValue:= Obj.GetValue('vis_explicit');
      pHas:= V <> nil;
      pExplicit:= V is TJSONTrue;
      var M: TJSONValue:= Obj.GetValue('modifiers');
      if M <> nil then
        pModifiers:= M.Value.Trim;
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLD2bDefaultSectionTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('defsectvis', ['uVis.pas.txt'], Src);
  FDb:= FWork + '\vis.sqlite';
  FIndexCode:= TFX.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLD2bDefaultSectionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDefaultSectionTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDefaultSectionTest.HasVisExplicitField(const pName: string);
begin
  var Has, Expl: Boolean;
  var Mods: string;
  Assert.IsTrue(Member(pName, Has, Expl, Mods), pName + ' is indexed');
  Assert.IsTrue(Has, pName + ' has a vis_explicit field');
end;

procedure TDLD2bDefaultSectionTest.VisExplicitValue(const pName, pExplicit: string);
begin
  var Has, Expl: Boolean;
  var Mods: string;
  Assert.IsTrue(Member(pName, Has, Expl, Mods), pName + ' is indexed');
  Assert.AreEqual(SameText(pExplicit, 'True'), Expl, pName + ' vis_explicit');
end;

procedure TDLD2bDefaultSectionTest.ModifiersUnchanged(const pName, pModifiers: string);
begin
  var Has, Expl: Boolean;
  var Mods: string;
  Assert.IsTrue(Member(pName, Has, Expl, Mods), pName + ' is indexed');
  Assert.AreEqual(pModifiers, Mods, pName + ' modifiers');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDefaultSectionTest);

end.
