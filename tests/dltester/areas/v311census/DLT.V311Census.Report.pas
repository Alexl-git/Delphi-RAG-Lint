unit DLT.V311Census.Report;

/// <summary>2.11 CENSUS311: `component-report` -- counts of components, properties and events, the code side, and `--fit`.</summary>
/// <remarks>Category v311census. The sample is DLT.V311Census.Sample.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Verb-level tests of component-report.</summary>
  [TestFixture]
  [Category('v311census')]
  TDLTV311CensusReportTest = class
  strict private
    FWork: TC4Fx;
    FFull: TC4Res;
    function Report(const pArgs: array of string): TC4Res;
    class function ClassItem(const pResult: TC4Res; const pName: string): TJSONObject; static;
    function Number(const pClass, pList, pName, pField: string): Integer;
  public
    /// <summary>Writes the sample and reads its full report once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the sample.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Text, descendant and binary forms: components, forms, and blocks that only change an inherited component.</summary>
    [Test] procedure ComponentsAndForms;
    /// <summary>A component without a name counts; the form itself and a string that reads like a component do not.</summary>
    [Test] procedure NamelessAndTraps;
    /// <summary>A property counts for each component whose form file sets it, in a descendant form where it is set.</summary>
    /// <param name="pName">The property.</param>
    /// <param name="pCount">Its count.</param>
    [Test]
    [TestCase('in every form', 'GroupIndex,4')]
    [TestCase('changed in a descendant', 'Caption,3')]
    [TestCase('once', 'Flat,1')]
    [TestCase('binary data', 'Glyph.Data,1')]
    procedure PropertyCount(const pName: string; pCount: Integer);
    /// <summary>A wired method makes an event, and the place names the method.</summary>
    [Test] procedure Events;
    /// <summary>Assignments and reads in code, through a sub-object too; a comment is neither.</summary>
    [Test] procedure CodeUses;
    /// <summary>A component created only in code is a row of its own; a class that is no component is none.</summary>
    [Test] procedure CreatedInCode;
    /// <summary>Unit and library of a class; groups in the text.</summary>
    [Test] procedure UnitsAndLibraries;
    /// <summary>A unit used for a routine only is listed with the number of its names; one that gives a type is not; one in no index is
    /// not known.</summary>
    [Test] procedure UnitsWithoutComponentOrType;
    /// <summary>A .dpr without any index: the forms are counted all the same, and the text says what is not known.</summary>
    [Test] procedure WithoutIndex;
    /// <summary>With the index alone the form files are those it names.</summary>
    [Test] procedure FromTheIndexAlone;
    /// <summary>A folder is read without a project.</summary>
    [Test] procedure FolderOnly;
    /// <summary>--class limits the rows and names a class that is on no form.</summary>
    [Test] procedure ClassFilter;
    /// <summary>Places only on demand.</summary>
    [Test] procedure PlacesOnDemand;
    /// <summary>--fit: missing, not published, other type, other event parameters, same; exit code 1.</summary>
    /// <param name="pName">The property.</param>
    /// <param name="pStatus">Its state.</param>
    [Test]
    [TestCase('missing', 'Flat,missing')]
    [TestCase('missing at this path', 'GroupIndex,missing')]
    [TestCase('public only', 'Hint,fits')]
    [TestCase('other type', 'Kind,other-type')]
    [TestCase('other event', 'OnDrop,other-event')]
    [TestCase('same event', 'OnClick,fits')]
    [TestCase('the class writes the data', 'Glyph,fits')]
    [TestCase('sub-object', 'Font.Color,fits')]
    [TestCase('written by the class itself', 'Left,own-stream')]
    [TestCase('written by the common ancestor', 'IsControl,fits')]
    procedure FitStatus(const pName, pStatus: string);
    /// <summary>A class that fits gives exit code 0; the target may be given without its unit when only one unit has it.</summary>
    [Test] procedure FitWithoutLoss;
    /// <summary>A target that two units have is refused with both full names, exit 2.</summary>
    [Test] procedure FitTargetInTwoUnits;
    /// <summary>--output writes the file and makes its folder.</summary>
    [Test] procedure OutputFile;
    /// <summary>--html: every class with its counts, each component a link to its line, plain ASCII, nothing fetched.</summary>
    [Test] procedure HtmlPage;
    /// <summary>--html with --fit: the result comes first, a property that does not fit has its places.</summary>
    [Test] procedure HtmlFit;
    /// <summary>Exit codes of wrong command lines.</summary>
    /// <param name="pLine">The flags.</param>
    /// <param name="pCode">The exit code.</param>
    [Test]
    [TestCase('nothing to read', ';2', ';')]
    [TestCase('unknown flag', '--root . --clas X;3', ';')]
    [TestCase('fit without class', '--root . --fit X;2', ';')]
    [TestCase('two formats', '--root . --json --html;2', ';')]
    [TestCase('two groupings', '--root . --by-unit --by-library;2', ';')]
    [TestCase('no such index', '--db nothing.sqlite;2', ';')]
    procedure WrongCommandLine(const pLine: string; pCode: Integer);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.V311Census.Sample;

const
  OLD_BUTTON = 'TOldButton';

procedure TDLTV311CensusReportTest.SetupFixture;
begin
  FWork:= CensusSample('v311report');
  FFull:= Report(['--json', '--places']);
end;

procedure TDLTV311CensusReportTest.TearDownFixture;
begin
  FWork.Free;
end;

function TDLTV311CensusReportTest.Report(const pArgs: array of string): TC4Res;
begin
  var Line: TArray<string>:= ['component-report', '--project', FWork.P('app\App.dpr'), '--db', FWork.P(APP_DB), '--library-db', FWork.P(LIB_DB)];
  for var Arg: string in pArgs do
    Line:= Line + [Arg];
  Result:= FWork.Run(Line);
end;

class function TDLTV311CensusReportTest.ClassItem(const pResult: TC4Res; const pName: string): TJSONObject;
begin
  Assert.IsNotNull(pResult.J, pResult.Out);
  Result:= ItemWith(pResult.J.FindValue('classes'), 'class', pName);
end;

function TDLTV311CensusReportTest.Number(const pClass, pList, pName, pField: string): Integer;
begin
  Result:= ItemWith(ClassItem(FFull, pClass).GetValue(pList), 'name', pName).GetValue<Integer>(pField);
end;

procedure TDLTV311CensusReportTest.ComponentsAndForms;
begin
  var Item: TJSONObject:= ClassItem(FFull, OLD_BUTTON);
  Assert.AreEqual(4, Item.GetValue<Integer>('components'));
  Assert.AreEqual(3, Item.GetValue<Integer>('forms'));
  Assert.AreEqual(1, Item.GetValue<Integer>('changed_in_descendant_forms'));
  Assert.AreEqual(1, FFull.J.GetValue<Integer>('summary.binary_forms'));
  Assert.AreEqual(3, FFull.J.GetValue<Integer>('summary.forms_read'));
end;

procedure TDLTV311CensusReportTest.NamelessAndTraps;
begin
  Assert.AreEqual(2, ClassItem(FFull, 'TOldLabel').GetValue<Integer>('components'));
  Assert.AreEqual(7, FFull.J.GetValue<Integer>('summary.components'));
  Assert.IsFalse(FFull.J.FindValue('classes').ToJSON.Contains('"class":"TFormMain"'));
end;

procedure TDLTV311CensusReportTest.PropertyCount(const pName: string; pCount: Integer);
begin
  Assert.AreEqual(pCount, Number(OLD_BUTTON, 'properties', pName, 'components'));
end;

procedure TDLTV311CensusReportTest.Events;
begin
  Assert.AreEqual(1, Number(OLD_BUTTON, 'events', 'OnClick', 'components'));
  Assert.Contains(ItemWith(ClassItem(FFull, OLD_BUTTON).GetValue('events'), 'name', 'OnDrop').ToJSON, '"handler":"Drop"');
end;

procedure TDLTV311CensusReportTest.CodeUses;
begin
  Assert.AreEqual(1, Number(OLD_BUTTON, 'properties', 'Flat', 'code_sets'), 'Flat');
  Assert.AreEqual(1, Number(OLD_BUTTON, 'properties', 'Font.Color', 'code_sets'), 'Font.Color');
  Assert.AreEqual(1, Number(OLD_BUTTON, 'properties', 'Caption', 'code_sets'), 'Caption set');
  Assert.AreEqual(1, Number(OLD_BUTTON, 'properties', 'Caption', 'code_reads'), 'Caption read');
  Assert.AreEqual(1, Number(OLD_BUTTON, 'properties', 'Hint', 'code_sets'), 'Hint');
  Assert.AreEqual(0, Number(OLD_BUTTON, 'properties', 'Kind', 'code_sets'), 'in a comment');
end;

procedure TDLTV311CensusReportTest.CreatedInCode;
begin
  Assert.AreEqual(1, ClassItem(FFull, OLD_BUTTON).GetValue<Integer>('created_in_code'));
  Assert.AreEqual(1, ClassItem(FFull, 'TMiniCtl').GetValue<Integer>('created_in_code'));
  Assert.IsFalse(FFull.J.FindValue('classes').ToJSON.Contains('THolder'));
end;

procedure TDLTV311CensusReportTest.UnitsAndLibraries;
begin
  Assert.AreEqual('OldCtl', ClassItem(FFull, OLD_BUTTON).GetValue<string>('unit'));
  Assert.AreEqual('ctl', ClassItem(FFull, OLD_BUTTON).GetValue<string>('library'));
  Assert.AreEqual('OldCtl', ClassItem(FFull, 'TOldLabel').GetValue<string>('unit'), 'a nested class of the same name does not count');
  Assert.Contains(Report(['--by-library']).Out, '== ctl: 7 component(s) of 3 class(es) in 3 form(s)');
  Assert.Contains(Report(['--by-unit']).Out, '== OldCtl: 6 component(s) of 2 class(es) in 3 form(s)');
end;

procedure TDLTV311CensusReportTest.UnitsWithoutComponentOrType;
begin
  var Units: TJSONValue:= FFull.J.FindValue('units');
  var Tools: TJSONObject:= ItemWith(Units, 'unit', 'MiniTools');
  Assert.AreEqual(1, Tools.GetValue<TJSONArray>('no_component_or_type').Count, Tools.ToJSON);
  Assert.AreEqual(1, Tools.GetValue<Integer>('no_component_or_type[0].other_names'), Tools.ToJSON);
  Assert.AreEqual(0, ItemWith(Units, 'unit', 'OldCtl').GetValue<TJSONArray>('no_component_or_type').Count);
  Assert.IsFalse(ItemWith(Units, 'unit', 'Nowhere').GetValue<Boolean>('known'));
  Assert.Contains(Report(['--units']).Out, 'MiniTools [ctl]: 1 of 1 uses clause(s)');
end;

procedure TDLTV311CensusReportTest.WithoutIndex;
begin
  var Run: TC4Res:= FWork.Run(['component-report', '--project', FWork.P('app\App.dpr'), '--library-db', 'none', '--json']);
  Assert.AreEqual(0, Run.Code, Run.Out);
  Assert.AreEqual(4, ClassItem(Run, OLD_BUTTON).GetValue<Integer>('components'));
  Assert.AreEqual('', ClassItem(Run, OLD_BUTTON).GetValue<string>('unit'));
  Assert.Contains(Run.J.FindValue('not_known').ToJSON, 'no project index');
  Assert.Contains(Run.J.FindValue('not_known').ToJSON, 'no library index');
end;

procedure TDLTV311CensusReportTest.FromTheIndexAlone;
begin
  var Run: TC4Res:= FWork.Run(['component-report', '--db', FWork.P(APP_DB), '--library-db', FWork.P(LIB_DB), '--json']);
  Assert.AreEqual(4, ClassItem(Run, OLD_BUTTON).GetValue<Integer>('components'));
  Assert.AreEqual(3, Run.J.GetValue<Integer>('summary.forms_read'));
end;

procedure TDLTV311CensusReportTest.FolderOnly;
begin
  var Run: TC4Res:= FWork.Run(['component-report', '--root', FWork.P('app'), '--library-db', 'none']);
  Assert.AreEqual(0, Run.Code, Run.Out);
  Assert.Contains(Run.Out, 'TOldButton  4 in 3 form(s)');
end;

procedure TDLTV311CensusReportTest.ClassFilter;
begin
  var Run: TC4Res:= Report(['--class', 'toldlabel,TNewButton']);
  Assert.Contains(Run.Out, '2 component(s) of 2 class(es)');
  Assert.Contains(Run.Out, 'TNewButton  on no form');
  Assert.IsFalse(Run.Out.Contains(OLD_BUTTON), Run.Out);
end;

procedure TDLTV311CensusReportTest.PlacesOnDemand;
begin
  var Place: string:= FWork.P('app\uMain.dfm') + ':3  Button1';
  Assert.Contains(Report(['--places']).Out, Place);
  Assert.IsFalse(Report([]).Out.Contains(Place));
  Assert.IsFalse(Report(['--json']).Out.Contains('"places"'));
end;

procedure TDLTV311CensusReportTest.FitStatus(const pName, pStatus: string);
begin
  var Run: TC4Res:= Report(['--class', OLD_BUTTON, '--fit', 'NewCtl.TNewButton', '--json']);
  Assert.AreEqual(1, Run.Code, Run.Out);
  Assert.AreEqual(pStatus, ItemWith(Run.J.FindValue('fit.classes[0].properties'), 'name', pName).GetValue<string>('status'));
  Assert.AreEqual(3, Run.J.GetValue<Integer>('fit.classes[0].does_not_fit'), 'Flat, GroupIndex and OnDrop');
end;

procedure TDLTV311CensusReportTest.FitWithoutLoss;
begin
  var Run: TC4Res:= Report(['--class', 'TOldLabel', '--fit', 'TNewButton']);
  Assert.AreEqual(0, Run.Code, Run.Out);
  Assert.Contains(Run.Out, 'can NewCtl.TNewButton take their place?');
end;

procedure TDLTV311CensusReportTest.FitTargetInTwoUnits;
begin
  var Run: TC4Res:= Report(['--class', OLD_BUTTON, '--fit', 'TTwinButton']);
  Assert.AreEqual(2, Run.Code, Run.Out);
  Assert.Contains(Run.Out, 'use: --fit OtherCtl.TTwinButton');
  Assert.Contains(Run.Out, 'use: --fit ThirdCtl.TTwinButton');
end;

procedure TDLTV311CensusReportTest.OutputFile;
begin
  Assert.AreEqual(0, Report(['--output', FWork.P('out\new\r.txt')]).Code);
  Assert.Contains(TFile.ReadAllText(FWork.P('out\new\r.txt')), 'TOldButton  4 in 3 form(s)');
end;

procedure TDLTV311CensusReportTest.HtmlPage;
const
  ASCII_LAST = 126;
begin
  Assert.AreEqual(0, Report(['--html', '--output', FWork.P('page.html')]).Code);
  var Page: string:= TFile.ReadAllText(FWork.P('page.html'));
  Assert.Contains(Page, '<b>TOldButton</b><span class="n">4 in 3 forms</span>');
  Assert.Contains(Page, '>Panel1.Button2:16</a>');
  Assert.Contains(Page, 'uMain.dfm&amp;line=16"');
  Assert.Contains(Page, 'binary form, lines of its text');
  Assert.Contains(Page, '<tr><td>GroupIndex</td><td class="num">4</td><td class="values">1 2, 2 1, 4 1</td><td class="num">0</td><td class="num">0</td></tr>');
  Assert.IsFalse(Page.Contains('src=') or Page.Contains('http:') or Page.Contains('https:'), 'nothing is fetched');
  for var Sign in Page do
    if Ord(Sign) > ASCII_LAST then
      Assert.Fail('not ASCII: ' + Ord(Sign).ToString);
  Assert.IsFalse(Page.Contains('data-v="fit"'), 'no --fit, no such view');
  Assert.AreEqual(0, Report(['--html', '--places', '--output', FWork.P('places.html')]).Code);
  Assert.Contains(TFile.ReadAllText(FWork.P('places.html')), 'uMain.dfm Button1 = Drop:13</a>');
end;

procedure TDLTV311CensusReportTest.HtmlFit;
begin
  Assert.AreEqual(1, Report(['--html', '--class', OLD_BUTTON, '--fit', 'NewCtl.TNewButton', '--output', FWork.P('fit.html')]).Code);
  var Page: string:= TFile.ReadAllText(FWork.P('fit.html'));
  Assert.Contains(Page, 'Can NewCtl.TNewButton take their place?');
  Assert.Contains(Page, '<tr><td>Flat</td><td class="bad">NOT THERE</td>');
  Assert.IsTrue(Page.IndexOf('id="fit"') < Page.IndexOf('id="classes"'), 'the result comes first');
end;

procedure TDLTV311CensusReportTest.WrongCommandLine(const pLine: string; pCode: Integer);
begin
  var Line: TArray<string>:= ['component-report'];
  Line:= Line + pLine.Split([' '], TStringSplitOptions.ExcludeEmpty);
  var Run: TC4Res:= FWork.Run(Line);
  Assert.AreEqual(pCode, Run.Code, Run.Out);
end;

initialization

TDUnitX.RegisterTestFixture(TDLTV311CensusReportTest);

end.
