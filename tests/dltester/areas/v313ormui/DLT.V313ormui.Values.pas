unit DLT.V313ormui.Values;

/// <summary>component-report --class: the values of a property with their counts, and what the property is where the form file does not set it, on
/// tests\lint-project\oldpanels.</summary>
/// <remarks>Category v313ormui.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The values.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313ComponentValuesTest = class
  strict private
    FWork: string;
    FJson: TJSONObject;
    function Report(const pMore: TArray<string>): string;
    function Prop(const pClass, pName: string): TJSONObject;
  public
    /// <summary>Indexes the project and its small library, and reads the JSON once.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The text: values with counts, the most frequent first; components without a line and the default.</summary>
    /// <param name="pLine">A part of the text.</param>
    /// <remarks>Five panels of one form and a change in a descendant form: the change counts as a value, not as a component without a line. The
    /// colour has a stored clause, the caption no default, a property of collection items no number of components without a line.</remarks>
    [Test]
    [TestCase('Default', 'BevelOuter 4: bvLowered 2, bvNone 2; not set: 2 (default bvRaised)', '|')]
    [TestCase('Stored', 'Color 1: clRed 1; not set: 4 (default clBtnFace, or as the parent, an action or code sets it)', '|')]
    [TestCase('NoDefault', 'Caption 1: ''Old ''top'''' 1; not set: 4' + #13#10, '|')]
    [TestCase('Items', 'Columns[].Width 1: 10 2, 20 1' + #13#10, '|')]
    [TestCase('AllDifferent', 'Left 10: 10 different values' + #13#10, '|')]
    [TestCase('ManyValues', 'Tag 10: 7 2, 23 1, 24 1, 25 1, 26 1, 27 1, 28 1, 29 1, ... 1 more value(s)' + #13#10, '|')]
    procedure Text(const pLine: string);
    /// <summary>The JSON has the same numbers; the default is left out where it is not known.</summary>
    [Test]
    procedure Json;
    /// <summary>The page shows the values too.</summary>
    [Test]
    procedure Page;
    /// <summary>Without an index the values and their counts are there, and no default is claimed.</summary>
    [Test]
    procedure WithoutIndex;
    /// <summary>The short list of all classes has no values and says how to get them.</summary>
    [Test]
    procedure ShortList;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v313ormui';
  PANEL = 'TPanel';
  BEVEL = 'BevelOuter';

function TDLTV313ComponentValuesTest.Report(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['component-report', '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite')];
  var Answer:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Result:= Answer.StdOut;
end;

procedure TDLTV313ComponentValuesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\oldpanels'), FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  FJson:= TJSONObject.ParseJSONValue(Report(['--json'])) as TJSONObject;
end;

procedure TDLTV313ComponentValuesTest.TearDownFixture;
begin
  FJson.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLTV313ComponentValuesTest.Prop(const pClass, pName: string): TJSONObject;
begin
  for var Item in FJson.GetValue<TJSONArray>('classes') do
    if Item.GetValue<string>('class') = pClass then
      for var One in Item.GetValue<TJSONArray>('properties') do
        if One.GetValue<string>('name') = pName then
          Exit(One as TJSONObject);
  Result:= nil;
  Assert.Fail(pClass + '.' + pName + ' is not in the report');
end;

procedure TDLTV313ComponentValuesTest.Text(const pLine: string);
begin
  Assert.Contains(Report(['--class', 'TPanel,TList2']), pLine);
end;

procedure TDLTV313ComponentValuesTest.Json;
begin
  var Outer:= Prop(PANEL, BEVEL);
  Assert.AreEqual('[{"value":"bvLowered","count":2},{"value":"bvNone","count":2}]', Outer.GetValue('values').ToJSON);
  Assert.AreEqual(2, Outer.GetValue<Integer>('not_set'));
  Assert.AreEqual('bvRaised', Outer.GetValue<string>('default'));
  Assert.IsNull(Outer.GetValue('default_may_differ'));
  Assert.IsTrue(Prop(PANEL, 'Color').GetValue<Boolean>('default_may_differ'));
  Assert.IsNull(Prop(PANEL, 'Caption').GetValue('default'));
  Assert.IsNull(Prop('TList2', 'Columns[].Width').GetValue('not_set'));
end;

procedure TDLTV313ComponentValuesTest.Page;
begin
  Assert.Contains(Report(['--html']), '<td class="values">bvLowered 2, bvNone 2; not set: 2 (default bvRaised)</td>');
end;

procedure TDLTV313ComponentValuesTest.WithoutIndex;
begin
  var Answer:= TDLEngine.Run(['component-report', '--root', TPath.Combine(FWork, 'src'), '--library-db', 'none', '--class', PANEL], FWork).StdOut;
  Assert.Contains(Answer, 'BevelOuter 4: bvLowered 2, bvNone 2; not set: 2' + sLineBreak);
end;

procedure TDLTV313ComponentValuesTest.ShortList;
begin
  var Answer:= Report([]);
  Assert.Contains(Answer, '(--class <name> shows the values of the properties)');
  Assert.DoesNotContain(Answer, 'bvLowered');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313ComponentValuesTest);

end.
