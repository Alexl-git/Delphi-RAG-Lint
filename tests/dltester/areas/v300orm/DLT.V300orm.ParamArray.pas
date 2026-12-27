unit DLT.V300orm.ParamArray;

/// <summary>2.10: repo gen-param-array is repeatable. Its block stands in a marked region of the unit: the same input changes nothing,
/// another input replaces the block, a block finished by hand is never overwritten.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T2c4.Common;

type
  /// <summary>repo gen-param-array --apply more than once on a copy of the sample project, each run through the compile gate.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300ParamArray = class
  strict private
    FFx: TC4Fx;
    function Apply(const pExtra: TArray<string>): TDLProcResult;
    function UnitText: string;
    procedure SetUnitText(const pText: string);
    procedure First;
  public
    /// <summary>A new copy of the sample project.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the copy.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>The second run with the same input writes nothing and makes no backup; it says up-to-date and ends with 0.</summary>
    [Test] procedure SameInputChangesNothing;
    /// <summary>Another step size: one block with the new number, at the place of the old one.</summary>
    [Test] procedure ChangedInputReplacesTheBlock;
    /// <summary>A query with another name: the block of the query that is no longer in the unit is replaced.</summary>
    [Test] procedure RenamedQueryReplacesTheBlock;
    /// <summary>A block finished by hand stays while the input is the same; with another input the unit is not written and the run ends
    /// with 1.</summary>
    [Test] procedure HandWorkIsKept;
    /// <summary>The blocks without marks that two runs of an earlier version left become one marked block.</summary>
    [Test] procedure OldCopiesBecomeOneBlock;
    /// <summary>A start mark without its end: the unit is not written.</summary>
    [Test] procedure MissingEndMarkIsRefused;
    /// <summary>--plan of a changed input shows the lines that go and the lines that come; the same input gives an empty plan.</summary>
    [Test] procedure PlanShowsTheReplacement;
    /// <summary>The second run with --prepare-queries changes neither the form file nor the unit.</summary>
    [Test] procedure PreparedProjectIsRepeatable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4e.Dcc;

const
  VERB: array [0 .. 1] of string = ('repo', 'gen-param-array');
  MARK = '// region DL-PARAM-ARRAY qIns tblFOLDERS hash=';
  END_MARK = '// endregion DL-PARAM-ARRAY';
  STEP: array [0 .. 1] of string = ('--step-size', '500');
  MSG_LEN = 900;

procedure TDLV300ParamArray.Setup;
begin
  FFx:= TC4Fx.Create('v300parama');
  FFx.CopyFixture('tests\fieldrepo\paramarray\proj', 'p');
end;

procedure TDLV300ParamArray.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV300ParamArray.Apply(const pExtra: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= [VERB[0], VERB[1], '--in', FFx.P('p\uFolders.pas'), '--project', FFx.P('p\PaDemo.dproj'), '--apply', '--platform', 'win64'];
  Result:= TT4eDcc.GatedRun(TT3.Exe, Args + pExtra, FFx.Work);
end;

function TDLV300ParamArray.UnitText: string;
begin
  Result:= TFile.ReadAllText(FFx.P('p\uFolders.pas'));
end;

procedure TDLV300ParamArray.SetUnitText(const pText: string);
begin
  TFile.WriteAllText(FFx.P('p\uFolders.pas'), pText, TEncoding.ASCII);
end;

procedure TDLV300ParamArray.First;
begin
  var R: TDLProcResult:= Apply([]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(1, TRegEx.Matches(UnitText, 'STEPSIZE = 20000;').Count, 'control: the first run writes the block');
end;

procedure TDLV300ParamArray.SameInputChangesNothing;
begin
  First;
  var Before: string:= UnitText;
  var R: TDLProcResult:= Apply([]);
  Assert.AreEqual(Before, UnitText, False);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.StdOut.Contains('uFolders: up-to-date'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(TFile.Exists(FFx.P('p\uFolders.pas.BCK2')), 'a backup of a unit that is not written');
end;

procedure TDLV300ParamArray.ChangedInputReplacesTheBlock;
begin
  First;
  var Before: string:= UnitText;
  var R: TDLProcResult:= Apply([STEP[0], STEP[1]]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(UnitText, MARK);
  Assert.AreEqual(TRegEx.Replace(Before, 'hash=\w+', 'hash=').Replace('STEPSIZE = 20000;', 'STEPSIZE = 500;'),
    TRegEx.Replace(UnitText, 'hash=\w+', 'hash='), False);
end;

procedure TDLV300ParamArray.RenamedQueryReplacesTheBlock;
begin
  First;

  var Form: string:= FFx.P('p\uFolders.dfm');
  TFile.WriteAllText(Form, TFile.ReadAllText(Form).Replace('object qIns:', 'object qAdd:'), TEncoding.ASCII);
  var R: TDLProcResult:= Apply([]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(UnitText, '// region DL-PARAM-ARRAY qAdd tblFOLDERS hash=');
  Assert.DoesNotContain(UnitText, 'qIns');
  Assert.AreEqual(1, TRegEx.Matches(UnitText, 'STEPSIZE = 20000;').Count);
end;

procedure TDLV300ParamArray.HandWorkIsKept;
begin
  First;
  var Mine: string:= UnitText.Replace('  STEPSIZE = 20000;', '  STEPSIZE = 777; // mine');
  SetUnitText(Mine);
  var R: TDLProcResult:= Apply([]);
  Assert.AreEqual(Mine, UnitText, False);
  Assert.AreEqual(0, R.ExitCode, 'the same input: ' + Copy(R.Both, 1, MSG_LEN));
  R:= Apply([STEP[0], STEP[1]]);
  Assert.AreEqual(Mine, UnitText, False);
  Assert.AreEqual(1, R.ExitCode, 'another input: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.StdOut.Contains('uFolders: edited-block'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300ParamArray.OldCopiesBecomeOneBlock;
begin
  var Block: string:= TT3.Go(FFx, [VERB[0], VERB[1], '--in', FFx.P('p\uFolders.pas')]).StdOut;
  Assert.IsTrue(Block.StartsWith('const'), 'control: the printed block');
  { as up to 2.9: an empty line, the comment around the block and an empty line, before the final end. }
  var Old: string:= #13#10'{'#13#10 + Block + #13#10'}'#13#10;
  var Clean: string:= UnitText;
  SetUnitText(Clean.Insert(Clean.LastIndexOf('end.'), Old + Old));
  var R: TDLProcResult:= Apply([]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(1, TRegEx.Matches(UnitText, 'STEPSIZE = 20000;').Count);
  var Upgraded: string:= UnitText;
  SetUnitText(Clean);
  First;
  Assert.AreEqual(UnitText, Upgraded, False, 'as in a unit that never had the old block');
end;

procedure TDLV300ParamArray.MissingEndMarkIsRefused;
begin
  First;
  var Broken: string:= UnitText.Replace(END_MARK, '//');
  Assert.AreNotEqual(UnitText, Broken, 'control: the end mark is there');
  SetUnitText(Broken);
  var R: TDLProcResult:= Apply([STEP[0], STEP[1]]);
  Assert.AreEqual(1, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Broken, UnitText, False);
end;

procedure TDLV300ParamArray.PlanShowsTheReplacement;
begin
  First;
  var Args: TArray<string>:= [VERB[0], VERB[1], '--in', FFx.P('p\uFolders.pas'), '--plan'];
  var R: TDLProcResult:= TT3.Go(FFx, Args);
  Assert.AreEqual('', R.StdOut.Trim, 'the same input');
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Args:= Args + [STEP[0], STEP[1]];
  R:= TT3.Go(FFx, Args);
  Assert.IsTrue(R.StdOut.Contains(#10'-  STEPSIZE = 20000;'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.StdOut.Contains(#10'+  STEPSIZE = 500;'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300ParamArray.PreparedProjectIsRepeatable;
begin
  FFx.CopyFixture('tests\fieldrepo\paramarray\prepproj', 'q');
  var Args: TArray<string>:= [VERB[0], VERB[1], '--in', FFx.P('q\uLoad.pas'), '--prepare-queries', '--apply', '--project', FFx.P('q\PrepDemo.dproj')];
  var R: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, Args, FFx.Work);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  var Before: string:= FFx.Text('q\uLoad.pas') + FFx.Text('q\uLoad.dfm');
  R:= TT4eDcc.GatedRun(TT3.Exe, Args, FFx.Work);
  Assert.AreEqual(Before, FFx.Text('q\uLoad.pas') + FFx.Text('q\uLoad.dfm'), False);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300ParamArray);

end.