unit DLT.V300legacy.Scope;

/// <summary>Which files lint-all reports for a project that has only a .dpr: the folder of the .dpr and below, the folders of
/// the units the .dpr names with a path, the --own-root folders, and nothing else unless --lint-third-party asks.</summary>
/// <remarks>Category v300legacy. The program lies in old\, its other units in shared\ and FastMM4\ (named with a path) and vcl\.
/// Setup names vcl\uVendor.pas with a path for the index and takes the path out afterwards: the .dpr then says about it what it
/// says about VCL source, a bare name a search path has to find. --no-reindex keeps that unit in the index.</remarks>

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
    /// <summary>A shared folder and FastMM4 are named in the .dpr with a path, so they are own, with the second unit of each
    /// folder; the VCL-like unit is left out. The line names the folders, the counts and the ways out.</summary>
    [Test] procedure FilesElsewhereAreLeftOut;
    /// <summary>The same without --project: the index beside the .dpr names the program.</summary>
    [Test] procedure TheIndexAloneIsEnough;
    /// <summary>The same for a copy of the index in another folder.</summary>
    [Test] procedure ACopyOfTheIndexIsEnough;
    /// <summary>Counter example: a unit named with a path inside a comment does not make its folder own.</summary>
    [Test] procedure ACommentNamesNothing;
    /// <summary>"excludeRoots" of drag-lint-project.json takes a named folder out again.</summary>
    [Test] procedure ExcludeRootsBeatTheName;
    /// <summary>The filter itself: VCL source on the library path and a third_party folder are left out, unless a unit in exactly
    /// that folder is named; a folder below a named one is not own.</summary>
    [Test] procedure OnlyTheNamedFolderItself;
    /// <summary>ProgramNamedFolders: each folder once, both slashes; no comment, no macro, no unit without a folder.</summary>
    [Test] procedure FoldersOfTheProgram;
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
  System.Types,
  DRagLint.Lint.OwnFilter,
  DRagLint.Project.OwnRoots;

const
  DB = 'old\_D-RAG\Shop.sqlite';
  LONE_LINE = 'Shop.dpr has no .dproj';
  NAMED_UNITS = 'uOwn,uSub,uShared,uSharedMore,FastMM4,FastMM4Msg';
  ALL_UNITS = NAMED_UNITS + ',uVendor';
  VENDOR_ENTRY = 'uVendor in ''..\vcl\uVendor.pas''';
  DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Shop.dpr</MainSource></PropertyGroup>' +
    '<ItemGroup><DCCReference Include="uOwn.pas"/><DCCReference Include="sub\uSub.pas"/><DCCReference Include="..\shared\uShared.pas"/>' +
    '<DCCReference Include="..\FastMM4\FastMM4.pas"/><DCCReference Include="..\vcl\uVendor.pas"/></ItemGroup></Project>'#10;

{ A unit with one finding a per-file rule makes. }
function UnitText(const pName: string; const pUses: string = ''): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10 + pUses + 'procedure P' + pName + '(A: TObject);'#10'implementation'#10 +
    'procedure P' + pName + '(A: TObject);'#10'begin'#10'  with A do Free;'#10'end;'#10'end.'#10;
end;

procedure TDLTV300LegacyScopeTest.Setup;
begin
  FWork:= TC4Fx.Create('v300legacyscope');
  FWork.Put('old\Shop.dpr', 'program Shop;'#10'uses'#10'  uOwn in ''uOwn.pas'','#10'  uSub in ''sub\uSub.pas'','#10 +
    '  uShared in ''..\shared\uShared.pas'','#10'  FastMM4 in ''..\FastMM4\FastMM4.pas'','#10'  ' + VENDOR_ENTRY + ';'#10'begin'#10'end.'#10);
  FWork.Put('old\uOwn.pas', UnitText('uOwn'));
  FWork.Put('old\sub\uSub.pas', UnitText('uSub'));
  FWork.Put('shared\uShared.pas', UnitText('uShared', 'uses uSharedMore;'#10));
  FWork.Put('shared\uSharedMore.pas', UnitText('uSharedMore'));
  FWork.Put('FastMM4\FastMM4.pas', UnitText('FastMM4', 'uses FastMM4Msg;'#10));
  FWork.Put('FastMM4\FastMM4Msg.pas', UnitText('FastMM4Msg'));
  FWork.Put('vcl\uVendor.pas', UnitText('uVendor'));
  FWork.Run(['index', '--project', FWork.P('old\Shop.dpr'), '--db', FWork.P(DB), '--target-compiler', '5']);
  FWork.Put('old\Shop.dpr', FWork.Text('old\Shop.dpr').Replace(VENDOR_ENTRY, 'uVendor'));
end;

procedure TDLTV300LegacyScopeTest.TearDown;
begin
  FWork.Free;
end;

function TDLTV300LegacyScopeTest.LintAll(const pMore: TArray<string>): TC4Res;
begin
  Result:= FWork.Run(TArray<string>.Create('lint-all', '--db', FWork.P(DB), '--library-db', 'none', '--no-reindex', '--output', FWork.P('report.txt')) + pMore);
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
  CheckReported(LintAll(['--project', FWork.P('old\Shop.dpr')]).Out, NAMED_UNITS); { --project: uVendor is no file of the program, so nobody counts it }
  var Run: TC4Res:= LintAll([]);
  CheckReported(Run.Out, NAMED_UNITS);
  Assert.Contains(Run.Out, LONE_LINE);
  Assert.Contains(Run.Out, 'the units it names with a path: ..\FastMM4 (2), ..\shared (2)');
  Assert.Contains(Run.Out, '1 file(s) found over a search path only left out');
  Assert.Contains(Run.Out, '"excludeRoots"');
  Assert.Contains(Run.Out, '--own-root <folder>');
  Assert.Contains(Run.Out, '--lint-third-party reports every file');
  Assert.Contains(Run.Out, '1 third-party file(s) skipped');
end;

procedure TDLTV300LegacyScopeTest.ACommentNamesNothing;
begin
  FWork.Put('old\Shop.dpr', FWork.Text('old\Shop.dpr').Replace('uVendor;', 'uVendor { ' + VENDOR_ENTRY + ' };'#10'// ' + VENDOR_ENTRY));
  CheckReported(LintAll([]).Out, NAMED_UNITS);
end;

procedure TDLTV300LegacyScopeTest.ExcludeRootsBeatTheName;
begin
  FWork.Put('old\_D-RAG\drag-lint-project.json', '{"excludeRoots":["..\\FastMM4"]}');
  CheckReported(LintAll([]).Out, 'uOwn,uSub,uShared,uSharedMore');
end;

procedure TDLTV300LegacyScopeTest.OnlyTheNamedFolderItself;
begin
  var Setup: TOwnFilterSetup:= Default(TOwnFilterSetup);
  Setup.Own:= TOwnRoots.Load(FWork.P('old'));
  Setup.LoneProgram:= FWork.P('old\Shop.dpr');
  Setup.NamedFolders:= [FWork.P('third_party\mm\'), FWork.P('shared\')];
  var Filter: IOwnFilter:= MakeOwnFilter(Setup);
  Assert.AreEqual(srOwn, Filter.Judge(FWork.P('old\uOwn.pas')));
  Assert.AreEqual(srOwn, Filter.Judge(FWork.P('shared\uSharedMore.pas')));
  Assert.AreEqual(srOwn, Filter.Judge(FWork.P('third_party\mm\FastMM4.pas')), 'named, so own, whatever the folder is called');
  Assert.AreEqual(srVendoredFolder, Filter.Judge(FWork.P('third_party\other\uOther.pas')));
  Assert.AreEqual(srOutsideProgramFolder, Filter.Judge(FWork.P('shared\demo\uDemo.pas')));
  Assert.AreEqual(srOutsideProgramFolder, Filter.Judge(FWork.P('Delphi5\Source\Vcl\Forms.pas')));
  Assert.AreEqual(srOwn, Filter.VendoredReason(FWork.P('third_party\mm\FastMM4.pas')));
  Setup.FixRun:= True;
  Assert.AreEqual(srOutsideFixScope, MakeOwnFilter(Setup).Judge(FWork.P('shared\uShared.pas')), '--fix writes in the own roots only');
end;

procedure TDLTV300LegacyScopeTest.FoldersOfTheProgram;
begin
  FWork.Put('p\P.dpr', 'program P;'#10'uses'#10'  A in ''A.pas'','#10'  B in ''..\x\B.pas'','#10'  C IN ''../x/C.pas'' {Form1},'#10 +
    '  (* D in ''..\d\D.pas'', *)'#10'  E in ''$(LIB)\e\E.pas'','#10'  F in ''sub\F.pas'';'#10'begin'#10'end.'#10);
  Assert.AreEqual(LowerCase(FWork.P('x\') + '|' + FWork.P('p\sub\')), LowerCase(string.Join('|', ProgramNamedFolders(FWork.P('p\P.dpr')))));
  Assert.AreEqual(0, Integer(Length(ProgramNamedFolders(''))));
end;

procedure TDLTV300LegacyScopeTest.TheIndexAloneIsEnough;
begin
  CheckReported(LintAll([]).Out, NAMED_UNITS);
end;

procedure TDLTV300LegacyScopeTest.ACopyOfTheIndexIsEnough;
begin
  TDirectory.CreateDirectory(FWork.P('copy'));
  TFile.Copy(FWork.P(DB), FWork.P('copy\x.sqlite'));
  var Run: TC4Res:= FWork.Run(['lint-all', '--db', FWork.P('copy\x.sqlite'), '--library-db', 'none', '--output', FWork.P('report.txt')]);
  CheckReported(Run.Out, NAMED_UNITS);
  Assert.Contains(Run.Out, LONE_LINE);
end;

procedure TDLTV300LegacyScopeTest.OwnRootAddsAFolder;
begin
  CheckReported(LintAll(['--own-root', FWork.P('vcl')]).Out, ALL_UNITS);
  CheckReported(LintAll(['--own-root', 'vcl']).Out, ALL_UNITS);
  CheckReported(LintAll(['--own-root', 'shared']).Out, NAMED_UNITS);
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
  CheckReported(Run.Out, 'uOwn,uSub,uShared,uSharedMore');
  Assert.IsFalse(Run.Out.Contains(LONE_LINE), Run.Out);
end;

procedure TDLTV300LegacyScopeTest.JsonNamesTheReason;
begin
  FWork.Run(['lint-all', '--db', FWork.P(DB), '--library-db', 'none', '--json', '--notices-file', FWork.P('n.json'), '--output', FWork.P('r.json')]);
  var Json: string:= FWork.Text('n.json').Replace(' ', '');
  Assert.Contains(Json, '"files_skipped":1');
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
  FWork.Put('old\Shop.dpr', FWork.Text('old\Shop.dpr').Replace('uVendor;', 'uVendor in ''third_party\uVendor.pas'';'));
  FWork.Put('old\third_party\uVendor.pas', UnitText('uVendor'));
  TFile.Delete(FWork.P(DB));
  TFile.Delete(FWork.P('vcl\uVendor.pas'));
  FWork.Run(['index', '--project', FWork.P('old\Shop.dproj'), '--db', FWork.P(DB)]);
  CheckReported(LintAll([]).Out, NAMED_UNITS);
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