unit DLT.V231renamelib23.BareInWith;

/// <summary>`rename --plan` decides a bare unit-level call inside `with C do` that an index built WITHOUT the platform
/// library left unbound, when the library is open at plan time; with no library it names the missing evidence.</summary>
/// <remarks>Fixture tests\fixtures\refactor\unwithlib (Report.pas:39 `with C do Lines.Add(... FormatArea(Perimeter, 1))`,
/// C a TDisc, TDisc -> TFigure -> TInterfacedObject), copied per test and indexed WITHOUT --library-db, as a default
/// manifest section does. Without the library the resolver cannot prove TInterfacedObject lacks FormatArea, so it binds
/// nothing. Before the fix the plan refused it as bare-unbound "the resolver bound it to nothing" even with --library-db.
/// The library is opened read-only and never copied; a machine without it skips. Category v231renamelib23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The rename proof of a bare call inside a with whose target's chain leaves the project.</summary>
  [TestFixture]
  [Category('v231renamelib23')]
  TDLV231renamelib23BareInWithTest = class
  strict private
    FFx: TT4e7Fx;
    function ProjectPath: string;
    function DbPath: string;
    function Plan(const pLibrary: string): TC4Res;
  public
    /// <summary>Copies the fixture and indexes it without a library; skips without the platform library.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--library-db at plan time: Report.pas:39 is an edit, undecided 0.</summary>
    [Test] procedure PlanWithLibraryDecidesBareCallInWith;
    /// <summary>--library-db none: still refused, and the reason names the with target, the ancestor that leaves the
    /// index and the missing library.</summary>
    [Test] procedure PlanWithoutLibraryNamesMissingEvidence;
    /// <summary>Control: an index built WITH the library binds the call itself (undecided 0, 7 edits).</summary>
    [Test] procedure ControlIndexWithLibraryBinds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  FIXTURE = 'tests\fixtures\refactor\unwithlib';
  SUB = 'rl';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@3270 -- REVIEWED 2026-12-21 RENAMELIB23: the machine's platform library, opened read-only; the test skips when it is absent
  SITE_EDIT = 'L39:C40  FormatArea -> FormatMeasure';
  UNDECIDED_NONE = 'undecided: 0';

function TDLV231renamelib23BareInWithTest.ProjectPath: string;
begin
  Result:= FFx.P(SUB + '\ShapeKit.dproj');
end;

function TDLV231renamelib23BareInWithTest.DbPath: string;
begin
  Result:= FFx.P('rl.sqlite');
end;

function TDLV231renamelib23BareInWithTest.Plan(const pLibrary: string): TC4Res;
begin
  Result:= FFx.Run(['rename', '--kind', 'symbol', '--name', 'Shapes.FormatArea', '--to', 'FormatMeasure', '--plan',
    '--project', ProjectPath, '--db', DbPath, '--no-compile', '--library-db', pLibrary]);
end;

procedure TDLV231renamelib23BareInWithTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v231renamelib23');
  if not TFile.Exists(LIBRARY_DB) then
    Assert.Pass('SKIP: no platform library (' + LIBRARY_DB + ')');
  FFx.CopyFixture(FIXTURE, SUB);
end;

procedure TDLV231renamelib23BareInWithTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV231renamelib23BareInWithTest.PlanWithLibraryDecidesBareCallInWith;
begin
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  var R: TC4Res:= Plan(LIBRARY_DB);
  Assert.DoesNotContain(R.Out, 'Report.pas:39:40: refused', 'the bare call in the with is decided: ' + R.Out);
  Assert.Contains(R.Out, SITE_EDIT, 'the bare call in the with is an edit: ' + R.Out);
  Assert.Contains(R.Out, UNDECIDED_NONE, R.Out);
end;

procedure TDLV231renamelib23BareInWithTest.PlanWithoutLibraryNamesMissingEvidence;
begin
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  var R: TC4Res:= Plan('none');
  Assert.Contains(R.Out, 'Report.pas:39:40: refused [bare-unbound]', 'control: no library, still refused: ' + R.Out);
  Assert.Contains(R.Out, 'with C', 'the reason names the with: ' + R.Out);
  Assert.Contains(R.Out, 'TInterfacedObject', 'the reason names the ancestor that leaves the index: ' + R.Out);
  Assert.Contains(R.Out, '--library-db', 'the reason names the missing evidence: ' + R.Out);
  Assert.DoesNotContain(R.Out, SITE_EDIT, R.Out);
end;

procedure TDLV231renamelib23BareInWithTest.ControlIndexWithLibraryBinds;
begin
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', LIBRARY_DB]);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  var R: TC4Res:= Plan(LIBRARY_DB);
  Assert.Contains(R.Out, SITE_EDIT, R.Out);
  Assert.Contains(R.Out, UNDECIDED_NONE, R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV231renamelib23BareInWithTest);

end.
