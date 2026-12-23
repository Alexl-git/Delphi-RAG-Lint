unit DLT.V250ambighint25.Hint;

/// <summary>change-signature on the ShapeKit fixture refuses ambiguous-caller (Report.pas:39 is a call in a with that an
/// index without the platform library cannot bind); the refusal then carries one hint line, in the text and in the
/// --json `hint` field, that names the re-index with the library. An index built WITH the library, and every refusal
/// of another kind, carry none.</summary>
/// <remarks>Fixture tests\fixtures\refactor\unwithlib, copied per test. The platform library is opened read-only; the
/// control that needs it skips on a machine without it. Category v250ambighint25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The hint on an index-caused ambiguity refusal.</summary>
  [TestFixture]
  [Category('v250ambighint25')]
  TDLV250ambighint25HintTest = class
  strict private
    FFx: TT4e7Fx;
    function ProjectPath: string;
    function DbPath: string;
    function Refuse(const pName: string; const pExtra: array of string): TC4Res;
    procedure IndexWithoutLibrary;
  public
    /// <summary>Copies the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>No-library index: the text refusal ends with the hint line naming index --project ... --library-db.</summary>
    [Test] procedure TextRefusalCarriesHint;
    /// <summary>No-library index: --json has the hint field and the refusal code ambiguous-caller.</summary>
    [Test] procedure JsonRefusalCarriesHintField;
    /// <summary>No-library index: --preview-json (what the plugin shows) carries the hint in the refusal reason.</summary>
    [Test] procedure PreviewRefusalCarriesHint;
    /// <summary>Control: a refusal of another kind (no-target) on the same no-library index has no hint.</summary>
    [Test] procedure ControlOtherRefusalHasNoHint;
    /// <summary>Control: an index built WITH the library whose ambiguity is real (a call on an undeclared name)
    /// refuses ambiguous-caller and carries no hint; skips without the library.</summary>
    [Test] procedure ControlLibraryIndexRealAmbiguityHasNoHint;
    /// <summary>Pure: only the four index-caused codes take the hint, and only when there is one.</summary>
    [Test] procedure HintForRefusalFollowsTheCode;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.CLI.AmbigHint;

const
  FIXTURE = 'tests\fixtures\refactor\unwithlib';
  SUB = 'ah';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@3270 -- REVIEWED 2026-12-23 AMBIGHINT25: the machine's platform library, opened read-only; the control skips when it is absent
  HINT_TEXT = 'hint: re-index with the platform library: drag-lint index --project ';
  AMBIGUOUS = 'REFUSED (ambiguous-caller)';

function TDLV250ambighint25HintTest.ProjectPath: string;
begin
  Result:= FFx.P(SUB + '\ShapeKit.dproj');
end;

function TDLV250ambighint25HintTest.DbPath: string;
begin
  Result:= FFx.P('ah.sqlite');
end;

function TDLV250ambighint25HintTest.Refuse(const pName: string; const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['change-signature', '--db', DbPath, '--name', pName, '--add', 'pX: Integer=0', '--plan',
    '--project', ProjectPath, '--library-db', 'none'];
  for var E in pExtra do A:= A + [E];
  Result:= FFx.Run(A);
end;

procedure TDLV250ambighint25HintTest.IndexWithoutLibrary;
begin
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
end;

procedure TDLV250ambighint25HintTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v250ambighint25');
  FFx.CopyFixture(FIXTURE, SUB);
end;

procedure TDLV250ambighint25HintTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250ambighint25HintTest.TextRefusalCarriesHint;
begin
  IndexWithoutLibrary;
  var R: TC4Res:= Refuse('Shapes.FormatArea', []);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, AMBIGUOUS, R.Out);
  Assert.Contains(R.Out, HINT_TEXT, 'the refusal ends with the re-index hint: ' + R.Out);
  Assert.Contains(R.Out, '--library-db', R.Out);
end;

procedure TDLV250ambighint25HintTest.JsonRefusalCarriesHintField;
begin
  IndexWithoutLibrary;
  var R: TC4Res:= Refuse('Shapes.FormatArea', ['--json']);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual('ambiguous-caller', (R.J as TJSONObject).GetValue<string>('refusal'), R.Out);
  Assert.Contains((R.J as TJSONObject).GetValue<string>(AMBIG_HINT_FIELD), 'drag-lint index --project', R.Out);
end;

procedure TDLV250ambighint25HintTest.PreviewRefusalCarriesHint;
begin
  IndexWithoutLibrary;
  var R: TC4Res:= Refuse('Shapes.FormatArea', ['--preview-json']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 're-index with the platform library', 'the plugin shows the preview reason: ' + R.Out);
end;

procedure TDLV250ambighint25HintTest.ControlOtherRefusalHasNoHint;
begin
  IndexWithoutLibrary;
  var R: TC4Res:= Refuse('Shapes.NoSuch', []);
  Assert.Contains(R.Out, 'REFUSED (no-target)', R.Out);
  Assert.DoesNotContain(R.Out, 're-index with the platform library', R.Out);
end;

procedure TDLV250ambighint25HintTest.ControlLibraryIndexRealAmbiguityHasNoHint;
begin
  if not TFile.Exists(LIBRARY_DB) then
    Assert.Pass('SKIP: no platform library (' + LIBRARY_DB + ')');
  var Rep: string:= FFx.P(SUB + '\Report.pas');
  var Src: string:= TFile.ReadAllText(Rep);
  var Old: string:= 'WriteLn(FormatArea(Total, 2));';
  Assert.IsTrue(Src.Contains(Old), 'fixture line moved');
  TFile.WriteAllText(Rep, Src.Replace(Old, Old + ' Mystery.FormatArea(1, 2);'), TEncoding.ASCII);
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', LIBRARY_DB]);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  var R: TC4Res:= Refuse('Shapes.FormatArea', []);
  Assert.Contains(R.Out, AMBIGUOUS, 'the ambiguity is real, the library does not remove it: ' + R.Out);
  Assert.DoesNotContain(R.Out, 're-index with the platform library', 'the index already has the library: ' + R.Out);
end;

procedure TDLV250ambighint25HintTest.HintForRefusalFollowsTheCode;
begin
  Assert.AreEqual('h', HintForRefusal('ambiguous-caller', 'h'));
  Assert.AreEqual('h', HintForRefusal('ambiguous-call', 'h'));
  Assert.AreEqual('h', HintForRefusal('ambiguous-reference', 'h'));
  Assert.AreEqual('h', HintForRefusal('unresolved-caller', 'h'));
  Assert.AreEqual('', HintForRefusal('no-target', 'h'), 'another kind of refusal');
  Assert.AreEqual('', HintForRefusal('ambiguous-caller', ''), 'no hint to give');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ambighint25HintTest);

end.