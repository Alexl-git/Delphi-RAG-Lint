unit DLT.V311Census.Scaffold;

/// <summary>2.11 CENSUS311: `convert-scaffold --only-used`, the walk that leaves out what only exists at run time, and the full names behind
/// `class not found`.</summary>
/// <remarks>Category v311census. The sample is DLT.V311Census.Sample.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Verb-level tests of convert-scaffold and proptree.</summary>
  [TestFixture]
  [Category('v311census')]
  TDLTV311CensusScaffoldTest = class
  strict private
    FWork: TC4Fx;
    function Scaffold(const pFrom, pTo: string; const pMore: array of string): TC4Res;
    function Used(const pMore: array of string): TC4Res;
  public
    /// <summary>Writes the sample.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the sample.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--only-used: one line per used property, by what the target says about it.</summary>
    /// <param name="pLine">The start of a line.</param>
    [Test]
    [TestCase('header', '#convert OldCtl.TOldButton -> NewCtl.TNewButton; NewCtl', '|')]
    [TestCase('same', '#link Caption <- Caption', '|')]
    [TestCase('sub-object', '#link Font.Color <- Font.Color', '|')]
    [TestCase('only used in code', '#link Hint <- Hint', '|')]
    [TestCase('at another path', '#link Options.GroupIndex <- GroupIndex', '|')]
    [TestCase('nowhere', '#note DROPPED Flat (no T target; used in 1 component(s); 1 place(s) in code)', '|')]
    [TestCase('other type', '#link Kind <- ???', '|')]
    [TestCase('other event', '#link OnDrop <- ???', '|')]
    procedure UsedLine(const pLine: string);
    /// <summary>--only-used names no property that nothing uses, and stays short.</summary>
    [Test] procedure UnusedIsLeftOut;
    /// <summary>The emitted text is a valid rules file.</summary>
    [Test] procedure UsedTextIsValid;
    /// <summary>--only-used without a project is a usage error.</summary>
    [Test] procedure UsedNeedsAProject;
    /// <summary>By default nothing below Parent and Canvas; the property itself and published sub-objects stay.</summary>
    [Test] procedure RuntimeHopsAreNotWalked;
    /// <summary>By default nothing below a property that refers to another component; a note names these properties.</summary>
    [Test] procedure ReferencesAreNotWalked;
    /// <summary>A component that is a part of its owner (published, read only) is walked into.</summary>
    [Test] procedure OwnedComponentIsWalked;
    /// <summary>Nothing below a property that is not published, whatever its name; a note says so.</summary>
    [Test] procedure PublicObjectsAreNotWalked;
    /// <summary>More than 20,000 paths: the default depth is lowered until they fit, and a note names the depth that lists them; a depth
    /// the user gave is kept.</summary>
    [Test] procedure TooManyPathsLowerTheDepth;
    /// <summary>A list that the depth cuts says so.</summary>
    [Test] procedure DepthLimitIsNamed;
    /// <summary>--all-paths and --surface pas give the whole walk.</summary>
    [Test] procedure AllPathsOnDemand;
    /// <summary>A name without its unit is answered with the full names, exit code unchanged.</summary>
    /// <param name="pFrom">The source.</param>
    /// <param name="pTo">The target.</param>
    /// <param name="pHint">The advice.</param>
    [Test]
    [TestCase('from', 'TOldButton,NewCtl.TNewButton,use: --from OldCtl.TOldButton')]
    [TestCase('to', 'OldCtl.TOldButton,tnewbutton,use: --to NewCtl.TNewButton')]
    [TestCase('wrong unit', 'NewCtl.TOldButton,NewCtl.TNewButton,use: --from OldCtl.TOldButton')]
    [TestCase('two units', 'TTwinButton,NewCtl.TNewButton,use: --from ThirdCtl.TTwinButton')]
    procedure CandidatesAreNamed(const pFrom, pTo, pHint: string);
    /// <summary>A name no index has keeps the short message.</summary>
    [Test] procedure UnknownClassStaysShort;
    /// <summary>proptree names the full names too.</summary>
    [Test] procedure PropTreeNamesCandidates;
  end;

implementation

uses
  System.SysUtils,
  DLT.V311Census.Sample;

const
  OLD_CLASS = 'OldCtl.TOldButton';
  NEW_CLASS = 'NewCtl.TNewButton';

procedure TDLTV311CensusScaffoldTest.SetupFixture;
begin
  FWork:= CensusSample('v311scaffold');
end;

procedure TDLTV311CensusScaffoldTest.TearDownFixture;
begin
  FWork.Free;
end;

function TDLTV311CensusScaffoldTest.Scaffold(const pFrom, pTo: string; const pMore: array of string): TC4Res;
begin
  var Line: TArray<string>:= ['convert-scaffold', '--from', pFrom, '--to', pTo];
  for var Arg: string in pMore do
    Line:= Line + [Arg];
  Result:= FWork.Run(Line + ['--db', FWork.P(LIB_DB)]);
end;

function TDLTV311CensusScaffoldTest.Used(const pMore: array of string): TC4Res;
begin
  var More: TArray<string>:= ['--only-used', '--project', FWork.P('app\App.dpr'), '--db', FWork.P(APP_DB)];
  for var Arg: string in pMore do
    More:= More + [Arg];
  Result:= Scaffold(OLD_CLASS, NEW_CLASS, More);
end;

procedure TDLTV311CensusScaffoldTest.UsedLine(const pLine: string);
begin
  var Run: TC4Res:= Used([]);
  Assert.AreEqual(0, Run.Code, Run.Out);
  Assert.Contains(#10 + Run.Out.Replace(#13, ''), #10 + pLine.Replace(';', ',').Replace('target,', 'target;'));
end;

procedure TDLTV311CensusScaffoldTest.UnusedIsLeftOut;
begin
  var Run: TC4Res:= Used([]);
  Assert.IsFalse(Run.Out.Contains('#default'), Run.Out);
  Assert.IsFalse(Run.Out.Contains('Tag'), Run.Out);
  Assert.IsTrue(Length(Run.Out.Trim.Split([#10])) < 20, Run.Out);
end;

procedure TDLTV311CensusScaffoldTest.UsedTextIsValid;
begin
  Assert.AreEqual(0, Used(['--output', FWork.P('used.rules')]).Code);
  var Run: TC4Res:= FWork.Run(['convert-validate', '--rules', FWork.P('used.rules'), '--db', FWork.P(LIB_DB)]);
  Assert.AreEqual(0, Run.Code, Run.Out);
end;

procedure TDLTV311CensusScaffoldTest.UsedNeedsAProject;
begin
  var Run: TC4Res:= FWork.Run(['convert-scaffold', '--only-used', '--from', OLD_CLASS, '--to', NEW_CLASS, '--db', FWork.P(LIB_DB)]);
  Assert.AreEqual(2, Run.Code, Run.Out);
end;

procedure TDLTV311CensusScaffoldTest.RuntimeHopsAreNotWalked;
begin
  var Run: TC4Res:= Scaffold(OLD_CLASS, NEW_CLASS, []);
  Assert.AreEqual(0, Run.Code, Run.Out);
  Assert.IsFalse(Run.Out.Contains('Parent.'), Run.Out);
  Assert.IsFalse(Run.Out.Contains('Canvas.'), Run.Out);
  Assert.Contains(Run.Out, '#link Font.Color <- Font.Color');
  Assert.Contains(Run.Out, '#link Options.GroupIndex <- GroupIndex');
end;

procedure TDLTV311CensusScaffoldTest.ReferencesAreNotWalked;
begin
  var Run: TC4Res:= Scaffold(OLD_CLASS, NEW_CLASS, []);
  Assert.IsFalse(Run.Out.Contains('Popup.'), Run.Out);
  Assert.Contains(Run.Out, '#link Popup <- Popup');
  Assert.Contains(Run.Out, '#note not listed: what is below Popup');
end;

procedure TDLTV311CensusScaffoldTest.OwnedComponentIsWalked;
begin
  Assert.Contains(Scaffold(OLD_CLASS, NEW_CLASS, []).Out, '#link SubLabel.SubText <- SubLabel.SubText');
end;

procedure TDLTV311CensusScaffoldTest.PublicObjectsAreNotWalked;
begin
  var Text:= Scaffold(OLD_CLASS, NEW_CLASS, []).Out;
  Assert.IsFalse(Text.Contains('Drawer.'), Text);
  Assert.Contains(Text, '#note not listed: what is below properties that are not published');
  Assert.Contains(Scaffold(OLD_CLASS, NEW_CLASS, ['--all-paths']).Out, 'Drawer.CanvasFont', 'control');
end;

procedure TDLTV311CensusScaffoldTest.TooManyPathsLowerTheDepth;
const
  WIDTH = 30; { 30 * 30 * 30 paths of three names }
  NOTE = '#note not listed: paths longer than 2 names -- with depth 2 there are more than 20000 paths; --depth 5 lists them all the same';
begin
  var Text:= TStringBuilder.Create('unit Wide;'#10'interface'#10'type'#10'  TPersistent = class'#10'  end;'#10);
  try
    for var Level:= 3 downto 1 do
    begin
      Text.AppendFormat('  TWide%d = class(TPersistent)'#10'  private'#10, [Level]);
      var Kind:= if Level = 3 then 'Integer' else Format('TWide%d', [Level + 1]);
      for var I:= 1 to WIDTH do
        Text.AppendFormat('    F%d: %s;'#10, [I, Kind]);
      Text.Append('  published'#10);
      for var I:= 1 to WIDTH do
        Text.AppendFormat('    property L%d_%d: %s read F%d write F%d;'#10, [Level, I, Kind, I, I]);
      Text.Append('  end;'#10);
    end;
    FWork.Put('wide\Wide.pas', Text.Append('implementation'#10'end.'#10).ToString);
  finally
    Text.Free;
  end;
  FWork.Index(FWork.P('wide'), FWork.P('wide.sqlite'));
  var Line: TArray<string>:= ['convert-scaffold', '--from', 'Wide.TWide3', '--to', 'Wide.TWide1', '--db', FWork.P('wide.sqlite')];
  var Run: TC4Res:= FWork.Run(Line);
  Assert.Contains(Run.Out, NOTE);
  Assert.Contains(Run.Out, 'L1_1.L2_30 ');
  Assert.IsFalse(Run.Out.Contains('.L3_1 '), 'one level less');
  Run:= FWork.Run(Line + ['--depth', '2']);
  Assert.Contains(Run.Out, 'L1_30.L2_30.L3_30 ');
  Assert.IsFalse(Run.Out.Contains('more than 20000'), 'control: a depth that was given is kept');
end;

procedure TDLTV311CensusScaffoldTest.DepthLimitIsNamed;
const
  NOTE = '#note not listed: paths longer than';
begin
  Assert.Contains(Scaffold('MiniBase.TCanvas', NEW_CLASS, ['--depth', '1', '--all-paths']).Out, NOTE);
  Assert.IsFalse(Scaffold(OLD_CLASS, NEW_CLASS, []).Out.Contains(NOTE));
end;

procedure TDLTV311CensusScaffoldTest.AllPathsOnDemand;
begin
  Assert.Contains(Scaffold(OLD_CLASS, NEW_CLASS, ['--all-paths']).Out, 'Popup.Tag');
  Assert.IsFalse(Scaffold(OLD_CLASS, NEW_CLASS, ['--all-paths']).Out.Contains('#note not listed: what is below'));
  Assert.Contains(Scaffold(OLD_CLASS, NEW_CLASS, ['--all-paths']).Out, 'Canvas.CanvasFont');
  Assert.Contains(Scaffold(OLD_CLASS, NEW_CLASS, ['--surface', 'pas']).Out, 'Canvas.CanvasFont');
end;

procedure TDLTV311CensusScaffoldTest.CandidatesAreNamed(const pFrom, pTo, pHint: string);
begin
  var Run: TC4Res:= Scaffold(pFrom, pTo, []);
  Assert.AreEqual(1, Run.Code, Run.Out);
  Assert.Contains(Run.Out, 'class not found: ');
  Assert.Contains(Run.Out, pHint);
end;

procedure TDLTV311CensusScaffoldTest.UnknownClassStaysShort;
begin
  Assert.AreEqual('class not found: TNoSuch', Scaffold('TNoSuch', NEW_CLASS, []).Out.Trim);
end;

procedure TDLTV311CensusScaffoldTest.PropTreeNamesCandidates;
begin
  var Run: TC4Res:= FWork.Run(['proptree', '--qname', 'TOldButton', '--db', FWork.P(LIB_DB)]);
  Assert.AreEqual(1, Run.Code, Run.Out);
  Assert.Contains(Run.Out, 'use: --qname OldCtl.TOldButton');
end;

initialization

TDUnitX.RegisterTestFixture(TDLTV311CensusScaffoldTest);

end.
