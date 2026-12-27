unit DLT.V300legacy.Scope;

/// <summary>Which files lint-all reports for a project that has only a .dpr: the folder of the .dpr and below, the --own-root
/// folders, and nothing else unless --lint-third-party asks.</summary>
/// <remarks>Category v300legacy. The program lies in old\, two of its units outside: shared\ and vcl\.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small program per test.</summary>
  [TestFixture]
  [Category('v300legacy')]
  TDLTV300LegacyScopeTest = class
  strict private
    FWork: TC4Fx;
    function LintAll(const pMore: TArray<string>): TC4Res;
  public
    /// <summary>Writes the sample and its index.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Files outside the folder of the .dpr are left out; the report says how many and how to get them.</summary>
    [Test] procedure FilesElsewhereAreLeftOut;
    /// <summary>The same without --project: the index beside the .dpr names the program.</summary>
    [Test] procedure TheIndexAloneIsEnough;
    /// <summary>The same for a copy of the index in another folder.</summary>
    [Test] procedure ACopyOfTheIndexIsEnough;
    /// <summary>--own-root adds one folder, relative or absolute, and only that one.</summary>
    [Test] procedure OwnRootAddsAFolder;
    /// <summary>--own-root with a folder that does not exist ends the run with exit 2.</summary>
    [Test] procedure OwnRootThatIsMissingIsRefused;
    /// <summary>--lint-third-party reports every file, and no line speaks of files left out.</summary>
    [Test] procedure ThirdPartyFlagShowsAll;
    /// <summary>"ownRoots" of drag-lint-project.json decides as before.</summary>
    [Test] procedure DeclaredRootsDecide;
    /// <summary>--json: the notice third-party-skipped names the reason and the count.</summary>
    [Test] procedure JsonNamesTheReason;
    /// <summary>The report file holds the line too.</summary>
    [Test] procedure ReportFileSaysIt;
    /// <summary>Counter example: with a .dproj beside the .dpr an unmarked folder stays yours and no new line is printed.</summary>
    [Test] procedure DprojKeepsUnmarkedFiles;
    /// <summary>Counter example: --own-root in a project with a .dproj brings back a folder named third_party.</summary>
    [Test] procedure OwnRootWorksWithADproj;
    /// <summary>Counter example: the index of a whole folder that happens to hold a lone .dpr is no project; every file is reported.</summary>
    [Test] procedure AFolderIndexIsNoProgram;
    /// <summary>Counter example: a lone .dpr whose files all lie in its folder prints no line.</summary>
    [Test] procedure NothingElsewhereNoLine;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  System.Types;

const
  DB = 'old\_D-RAG\Shop.sqlite';
  LONE_LINE = 'Shop.dpr has no .dproj';
  ALL_UNITS = 'uOwn,uSub,uShared,uVendor';
  DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Shop.dpr</MainSource></PropertyGroup>' +
    '<ItemGroup><DCCReference Include="uOwn.pas"/><DCCReference Include="sub\uSub.pas"/><DCCReference Include="..\shared\uShared.pas"/>' +
    '<DCCReference Include="..\vcl\uVendor.pas"/></ItemGroup></Project>'#10;

{ A unit with one finding a per-file rule makes. }
function UnitText(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'procedure P' + pName + '(A: TObject);'#10'implementation'#10 +
    'procedure P' + pName + '(A: TObject);'#10'begin'#10'  with A do Free;'#10'end;'#10'end.'#10;
end;

procedure TDLTV300LegacyScopeTest.Setup;
begin
  FWork:= TC4Fx.Create('v300legacyscope');
  FWork.Put('old\Shop.dpr', 'program Shop;'#10'uses'#10'  uOwn in ''uOwn.pas'','#10'  uSub in ''sub\uSub.pas'','#10 +
    '  uShared in ''..\shared\uShared.pas'','#10'  uVendor in ''..\vcl\uVendor.pas'';'#10'begin'#10'end.'#10);
  FWork.Put('old\uOwn.pas', UnitText('uOwn'));
  FWork.Put('old\sub\uSub.pas', UnitText('uSub'));
  FWork.Put('shared\uShared.pas', UnitText('uShared'));
  FWork.Put('vcl\uVendor.pas', UnitText('uVendor'));
  FWork.Run(['index', '--project', FWork.P('old\Shop.dpr'), '--db', FWork.P(DB), '--target-compiler', '5']);
end;

procedure TDLTV300LegacyScopeTest.TearDown;
begin
  FWork.Free;
end;

function TDLTV300LegacyScopeTest.LintAll(const pMore: TArray<string>): TC4Res;
begin
  Result:= FWork.Run(TArray<string>.Create('lint-all', '--db', FWork.P(DB), '--library-db', 'none', '--output', FWork.P('report.txt')) + pMore);
end;

{ pText holds a with-statement finding of exactly the units pUnits names. }
procedure CheckReported(const pText, pUnits: string);
begin
  for var Name: string in ALL_UNITS.Split([',']) do
  begin
    var Found: Boolean:= False;
    for var Line: string in pText.Split([#10]) do Found:= Found or (ContainsText(Line, Name + '.pas') and Line.Contains('with-statement'));
    Assert.AreEqual(MatchStr(Name, pUnits.Split([','])), Found, Name + ' in: ' + pText);
  end;
end;

procedure TDLTV300LegacyScopeTest.FilesElsewhereAreLeftOut;
begin
  var Run: TC4Res:= LintAll(['--project', FWork.P('old\Shop.dpr')]);
  CheckReported(Run.Out, 'uOwn,uSub');
  Assert.Contains(Run.Out, LONE_LINE);
  Assert.Contains(Run.Out, '2 file(s) elsewhere left out');
  Assert.Contains(Run.Out, '--own-root <folder>');
  Assert.Contains(Run.Out, '--lint-third-party reports every file');
  Assert.Contains(Run.Out, '2 third-party file(s) skipped');
end;

procedure TDLTV300LegacyScopeTest.TheIndexAloneIsEnough;
begin
  CheckReported(LintAll([]).Out, 'uOwn,uSub');
end;

procedure TDLTV300LegacyScopeTest.ACopyOfTheIndexIsEnough;
begin
  TDirectory.CreateDirectory(FWork.P('copy'));
  TFile.Copy(FWork.P(DB), FWork.P('copy\x.sqlite'));
  var Run: TC4Res:= FWork.Run(['lint-all', '--db', FWork.P('copy\x.sqlite'), '--library-db', 'none', '--output', FWork.P('report.txt')]);
  CheckReported(Run.Out, 'uOwn,uSub');
  Assert.Contains(Run.Out, LONE_LINE);
end;

procedure TDLTV300LegacyScopeTest.OwnRootAddsAFolder;
begin
  CheckReported(LintAll(['--own-root', FWork.P('shared')]).Out, 'uOwn,uSub,uShared');
  CheckReported(LintAll(['--own-root', 'shared']).Out, 'uOwn,uSub,uShared');
  CheckReported(LintAll(['--own-root', 'shared', '--own-root', 'vcl']).Out, ALL_UNITS);
end;

procedure TDLTV300LegacyScopeTest.OwnRootThatIsMissingIsRefused;
begin
  var Run: TC4Res:= LintAll(['--own-root', 'nowhere']);
  Assert.AreEqual(2, Run.Code, Run.Out);
  Assert.Contains(Run.Out, '--own-root nowhere: this folder does not exist');
  CheckReported(Run.Out, '');
end;

procedure TDLTV300LegacyScopeTest.ThirdPartyFlagShowsAll;
begin
  var Run: TC4Res:= LintAll(['--lint-third-party']);
  CheckReported(Run.Out, ALL_UNITS);
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
end;

procedure TDLTV300LegacyScopeTest.DeclaredRootsDecide;
begin
  FWork.Put('old\_D-RAG\drag-lint-project.json', '{"ownRoots":[".","..\\shared"]}');
  var Run: TC4Res:= LintAll([]);
  CheckReported(Run.Out, 'uOwn,uSub,uShared');
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
end;

procedure TDLTV300LegacyScopeTest.JsonNamesTheReason;
begin
  FWork.Run(['lint-all', '--db', FWork.P(DB), '--library-db', 'none', '--json', '--notices-file', FWork.P('n.json'), '--output', FWork.P('r.json')]);
  var Json: string:= FWork.Text('n.json').Replace(' ', '');
  Assert.Contains(Json, '"files_skipped":2');
  Assert.Contains(Json, '"reason":"outside-program-folder"');
end;

procedure TDLTV300LegacyScopeTest.ReportFileSaysIt;
begin
  LintAll([]);
  Assert.Contains(FWork.Text('report.txt'), LONE_LINE);
end;

procedure TDLTV300LegacyScopeTest.DprojKeepsUnmarkedFiles;
begin
  FWork.Put('old\Shop.dproj', DPROJ);
  var Run: TC4Res:= LintAll(['--project', FWork.P('old\Shop.dproj')]);
  CheckReported(Run.Out, ALL_UNITS);
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
  CheckReported(LintAll(['--project', FWork.P('old\Shop.dpr')]).Out, ALL_UNITS);
end;

procedure TDLTV300LegacyScopeTest.OwnRootWorksWithADproj;
begin
  FWork.Put('old\Shop.dproj', DPROJ.Replace('..\vcl\uVendor.pas', 'third_party\uVendor.pas'));
  FWork.Put('old\Shop.dpr', FWork.Text('old\Shop.dpr').Replace('..\vcl\', 'third_party\'));
  FWork.Put('old\third_party\uVendor.pas', UnitText('uVendor'));
  TFile.Delete(FWork.P(DB));
  TFile.Delete(FWork.P('vcl\uVendor.pas'));
  FWork.Run(['index', '--project', FWork.P('old\Shop.dproj'), '--db', FWork.P(DB)]);
  CheckReported(LintAll([]).Out, 'uOwn,uSub,uShared');
  CheckReported(LintAll(['--own-root', 'old\third_party']).Out, ALL_UNITS);
end;

procedure TDLTV300LegacyScopeTest.AFolderIndexIsNoProgram;
begin
  FWork.Run(['index', FWork.Work, '--db', FWork.P('all.sqlite')]);
  var Run: TC4Res:= FWork.Run(['lint-all', '--db', FWork.P('all.sqlite'), '--library-db', 'none', '--lint-third-party', '--output', FWork.P('report.txt')]);
  CheckReported(Run.Out, ALL_UNITS);
  Run:= FWork.Run(['lint-all', '--db', FWork.P('all.sqlite'), '--library-db', 'none', '--output', FWork.P('report.txt')]);
  CheckReported(Run.Out, ALL_UNITS);
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
end;

procedure TDLTV300LegacyScopeTest.NothingElsewhereNoLine;
begin
  FWork.Put('old\Shop.dpr', 'program Shop;'#10'uses'#10'  uOwn in ''uOwn.pas'';'#10'begin'#10'end.'#10);
  TFile.Delete(FWork.P(DB));
  FWork.Run(['index', '--project', FWork.P('old\Shop.dpr'), '--db', FWork.P(DB)]);
  var Run: TC4Res:= LintAll([]);
  CheckReported(Run.Out, 'uOwn');
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300LegacyScopeTest);

end.