unit DLT.V240lintcfgcwd24.CwdConfig;

/// <summary>A drag-lint-lint.json in the CURRENT folder never beats the config of the project an index was built
/// from: `lint-all --db &lt;copy&gt;` takes, in order, --config, the nearest config above --project / the file / the
/// --db, the nearest config above the project the --db was indexed from, and only then the CWD.</summary>
/// <remarks>Root cause (2.3.0): the walk-up in FindConfigAbove (and the LSP's DiscoverLintConfig) stepped from 'C:\'
/// to 'C:' because ExtractFilePath splits on ':' too, and then tested 'C:drag-lint-lint.json' -- a DRIVE-RELATIVE
/// name, i.e. the CWD of drive C:. So every walk that reached the drive root answered with the CWD's config before
/// the indexed-project step ran. The fixture is written per test into a scratch folder on the system drive: project
/// proj\PCfg.dpr (UCfg.pas holds a TODO comment) whose own config disables todo-comment, indexed, the DB copied to
/// copy\ (no config at or above it), and a run folder cwd\ with its own config. Category v240lintcfgcwd24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Lint-config precedence of a run whose CWD holds a different config.</summary>
  [TestFixture]
  [Category('v240lintcfgcwd24')]
  TDLV240lintcfgcwd24CwdConfigTest = class
  strict private
    FFx: TC4Fx;
    FOldDir: string;
    function CopyDb: string;
    function LintAll(const pExtra: array of string): TC4Res;
  public
    /// <summary>Writes and indexes the fixture project, copies its DB away from the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the process CWD and deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The walk-up stops at the drive root: from a folder with no config at or above it, it answers ''
    /// even when the process CWD holds a drag-lint-lint.json.</summary>
    [Test] procedure WalkUpNeverAnswersTheCwd;
    /// <summary>lint-all --db &lt;copy&gt; run from a folder holding a different config applies the INDEXED
    /// project's config (todo-comment disabled there: no todo-comment finding).</summary>
    [Test] procedure IndexedProjectConfigBeatsCwdConfig;
    /// <summary>Control: an explicit --config naming the CWD's config wins over the indexed project's.</summary>
    [Test] procedure ExplicitConfigBeatsIndexedProject;
    /// <summary>A project without a config of its own has the default rules wherever the command is started: the CWD's config is not
    /// used, and one line of lint-all names it (2.12).</summary>
    [Test] procedure ProjectWithoutConfigHasDefaults;
    /// <summary>The line of lint-all names the config it took, and the profile with the one who named it.</summary>
    [Test] procedure LineNamesConfigAndProfile;
    /// <summary>A project file without an index is walked up: the config above its folder counts.</summary>
    [Test] procedure ConfigAboveProjectFileIsFound;
    /// <summary>Control: an index of a folder belongs to no project, so the CWD's config still applies.</summary>
    [Test] procedure FolderIndexFallsBackToCwd;
    /// <summary>The LSP's config discovery walks up from the file only: a CWD config is never its answer.</summary>
    [Test] procedure LspDiscoveryNeverAnswersTheCwd;
    /// <summary>ParentDirOrEmpty ends a walk at a drive root and a UNC share root and never answers a bare drive.</summary>
    [Test] procedure ParentDirStopsAtDriveAndUncRoots;
    /// <summary>The file-header template walk (lint `file-header`) never takes a drag-lint-header.txt from the CWD.</summary>
    [Test] procedure HeaderTemplateNeverFromCwd;
    /// <summary>The project-settings anchor walk never answers the CWD's _D-RAG folder for a file outside any project.</summary>
    [Test] procedure SettingsAnchorNeverFromCwd;
    /// <summary>DIRWALK24: the owner-project search of a unit (ProjectFilesNear) never lists a project file of the CWD
    /// when it climbs to the drive root.</summary>
    [Test] procedure OwnerProjectSearchNeverListsCwd;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.DirWalk,
  DRagLint.CLI.RuleScope,
  DRagLint.CLI.UnitContext,
  DRagLint.LSP.Completion,
  DRagLint.V151.TXT.Support,
  DRagLint.Project.Settings;

const
  CFG_NAME = 'drag-lint-lint.json';
  RULE = 'todo-comment';
  PROJ_CFG = '{ "disabled": ["todo-comment"] }';
  CWD_CFG_EMPTY = '{ }';
  CWD_CFG_DISABLES = '{ "disabled": ["todo-comment"], "target_compiler": "cwd-marker" }';

function TDLV240lintcfgcwd24CwdConfigTest.CopyDb: string;
begin
  Result:= FFx.P('copy\PCfg.sqlite');
end;

function TDLV240lintcfgcwd24CwdConfigTest.LintAll(const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['lint-all', '--db', CopyDb, '--library-db', 'none', '--enable', RULE];
  for var X: string in pExtra do
  begin
    A:= A + [X];
  end;
  Result:= FFx.Run(A);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.Setup;
begin
  FOldDir:= GetCurrentDir;
  FFx:= TC4Fx.Create('v240lintcfgcwd24');
  FFx.Put('proj\PCfg.dpr', 'program PCfg;'#13#10#13#10'uses'#13#10'  UCfg in ''UCfg.pas'';'#13#10#13#10 +
    'begin'#13#10'  Foo(1);'#13#10'end.'#13#10);
  FFx.Put('proj\UCfg.pas', 'unit UCfg;'#13#10#13#10'interface'#13#10#13#10'procedure Foo(Value: Integer);'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Foo(Value: Integer);'#13#10'begin'#13#10'  // TODO tidy this'#13#10 +
    '  if Value > 0 then Exit;'#13#10'end;'#13#10#13#10'end.'#13#10);
  FFx.Put('proj\' + CFG_NAME, PROJ_CFG);
  FFx.Put('neutral\keep.txt', 'a run folder with no config');
  var Ix: TC4Res:= FFx.IndexProject(FFx.P('proj\PCfg.dpr'), FFx.P('proj\_D-RAG\PCfg.sqlite'));
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  TDirectory.CreateDirectory(FFx.P('copy'));
  TFile.Copy(FFx.P('proj\_D-RAG\PCfg.sqlite'), CopyDb);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.TearDown;
begin
  var Restored: Boolean:= SetCurrentDir(FOldDir);
  FreeAndNil(FFx);
  Assert.IsTrue(Restored, 'restore the process CWD ' + FOldDir);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.WalkUpNeverAnswersTheCwd;
begin
  FFx.Put('cwd\' + CFG_NAME, CWD_CFG_EMPTY);
  Assert.IsTrue(SetCurrentDir(FFx.P('cwd')), 'cd into the run folder');
  Assert.AreEqual('', FindConfigAbove(FFx.P('copy')), 'no config at or above copy\: the CWD''s is not an answer');
  { positive control: the walk does find a config that IS above the folder }
  Assert.AreEqual(FFx.P('proj\' + CFG_NAME), FindConfigAbove(FFx.P('proj\_D-RAG')), 'the walk finds the project config');
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.IndexedProjectConfigBeatsCwdConfig;
begin
  FFx.Put('cwd\' + CFG_NAME, CWD_CFG_EMPTY);
  FFx.Cwd:= FFx.P('cwd');
  var R: TC4Res:= LintAll([]);
  Assert.DoesNotContain(R.Out, RULE + ':', 'the indexed project disables ' + RULE + '; the CWD config must not win: ' + R.Out);
  Assert.Contains(R.Out, 'finding(s)', 'lint-all ran: ' + R.Out);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.ExplicitConfigBeatsIndexedProject;
begin
  FFx.Put('cwd\' + CFG_NAME, CWD_CFG_EMPTY);
  FFx.Cwd:= FFx.P('neutral');
  var R: TC4Res:= LintAll(['--config', FFx.P('cwd\' + CFG_NAME)]);
  Assert.Contains(R.Out, RULE + ':', '--config names a config that leaves ' + RULE + ' on: ' + R.Out);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.ProjectWithoutConfigHasDefaults;
begin
  TFile.Delete(FFx.P('proj\' + CFG_NAME));
  FFx.Put('cwd\' + CFG_NAME, CWD_CFG_DISABLES);
  FFx.Cwd:= FFx.P('neutral');
  var Neutral: TC4Res:= LintAll([]);
  Assert.Contains(Neutral.Out, RULE + ':', 'positive control: ' + RULE + ' fires: ' + Neutral.Out);
  Assert.Contains(Neutral.Out, 'lint-all: settings: the default rules', 'the line: ' + Neutral.Out);
  FFx.Cwd:= FFx.P('cwd');
  var R: TC4Res:= LintAll([]);
  Assert.Contains(R.Out, RULE + ':', 'the config of the CWD is not the project''s: ' + R.Out);
  Assert.Contains(R.Out, 'Not used: ' + FFx.P('cwd\' + CFG_NAME), 'the config left aside is named: ' + R.Out);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.LineNamesConfigAndProfile;
begin
  FFx.Put('proj\' + CFG_NAME, '{ "profiles": { "mine": { "disabled": ["todo-comment"] } } }');
  FFx.Cwd:= FFx.P('neutral');
  var R: TC4Res:= LintAll(['--profile', 'mine']);
  Assert.Contains(R.Out, 'lint-all: settings: ' + FFx.P('proj\' + CFG_NAME) + ', profile mine (--profile)', R.Out);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.ConfigAboveProjectFileIsFound;
begin
  TFile.Delete(FFx.P('proj\' + CFG_NAME));
  FFx.Put(CFG_NAME, PROJ_CFG);
  FFx.Cwd:= FFx.P('neutral');
  var R: TC4Res:= LintAll(['--project', FFx.P('proj\PCfg.dpr')]);
  Assert.Contains(R.Out, 'settings: ' + FFx.P(CFG_NAME), R.Out);
  Assert.DoesNotContain(R.Out, RULE + ':', 'the config above the project disables ' + RULE + ': ' + R.Out);
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.FolderIndexFallsBackToCwd;
begin
  FFx.Put('folder\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'// TODO tidy this'#13#10'end.'#13#10);
  var Ix: TC4Res:= FFx.Run(['index', FFx.P('folder'), '--db', FFx.P('copy\Folder.sqlite')]);
  Assert.AreEqual(0, Ix.Code, 'index of the folder: ' + Ix.Out);
  FFx.Put('cwd\' + CFG_NAME, PROJ_CFG);
  FFx.Cwd:= FFx.P('cwd');
  var R: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P('copy\Folder.sqlite'), '--library-db', 'none', '--enable', RULE]);
  Assert.Contains(R.Out, 'settings: ' + FFx.P('cwd\' + CFG_NAME), R.Out);
  Assert.DoesNotContain(R.Out, RULE + ':', 'and it is applied: ' + R.Out);
  FFx.Cwd:= FFx.P('neutral');
  R:= FFx.Run(['lint-all', '--db', FFx.P('copy\Folder.sqlite'), '--library-db', 'none', '--enable', RULE]);
  Assert.Contains(R.Out, RULE + ':', 'positive control, a folder without a config: ' + R.Out);
end;
procedure TDLV240lintcfgcwd24CwdConfigTest.LspDiscoveryNeverAnswersTheCwd;
begin
  FFx.Put('cwd\' + CFG_NAME, CWD_CFG_DISABLES);
  FFx.Put('copy\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Assert.IsTrue(SetCurrentDir(FFx.P('cwd')), 'cd into the run folder');
  Assert.AreEqual('', TLspCompletion.LintConfigTargetCompiler(FFx.P('copy\Lone.pas')),
    'no config above copy\Lone.pas: the CWD''s target_compiler must not apply');
  { positive control: a config above the file is found }
  Assert.IsTrue(SetCurrentDir(FOldDir), 'cd back');
  Assert.AreEqual('cwd-marker', TLspCompletion.LintConfigTargetCompiler(FFx.P('cwd\Here.pas')),
    'the config beside the file is found');
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.ParentDirStopsAtDriveAndUncRoots;
begin
  { built from parts: these are inputs to a pure string function, not paths on this machine }
  var Drive: string:= 'C' + DriveDelim;
  var Root: string:= Drive + PathDelim;
  var Share: string:= PathDelim + PathDelim + 'srv' + PathDelim + 'share';
  Assert.AreEqual('', ParentDirOrEmpty(Root), 'drive root');
  Assert.AreEqual('', ParentDirOrEmpty(Drive), 'bare drive');
  Assert.AreEqual('', ParentDirOrEmpty(Share + PathDelim), 'UNC share root');
  Assert.AreEqual('', ParentDirOrEmpty(Share), 'UNC share root, no delimiter');
  Assert.AreEqual('', ParentDirOrEmpty(''), 'empty');
  Assert.AreEqual(Root, ParentDirOrEmpty(Root + 'a' + PathDelim), 'one level below the drive root');
  Assert.AreEqual(Root + 'a' + PathDelim, ParentDirOrEmpty(Root + 'a' + PathDelim + 'b'), 'no trailing delimiter');
  Assert.AreEqual(Share + PathDelim, ParentDirOrEmpty(Share + PathDelim + 'a' + PathDelim), 'one level below a UNC root');
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.HeaderTemplateNeverFromCwd;
const
  HEADER_FILE = 'drag-lint-header.txt';
  SRC = 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
begin
  FFx.Put('cwd\' + HEADER_FILE, '// DECOY HEADER FROM THE CWD'#13#10);
  FFx.Put('copy\Lone.pas', SRC);
  var L: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    Assert.IsTrue(SetCurrentDir(FFx.P('cwd')), 'cd into the run folder');
    TxtCheckHeader(SRC, FFx.P('copy\Lone.pas'), '', '', L);
    Assert.AreEqual<Integer>(0, L.Count, 'no template at or above copy\: the CWD''s decoy must not be the template');
    { positive control: a template beside the file is used and the unit fails it }
    FFx.Put('copy\' + HEADER_FILE, '// REAL HEADER'#13#10);
    TxtCheckHeader(SRC, FFx.P('copy\Lone.pas'), '', '', L);
    Assert.IsTrue(L.Count > 0, 'the template beside the file is found and the unit lacks it');
  finally
    L.Free;
  end;
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.SettingsAnchorNeverFromCwd;
begin
  TDirectory.CreateDirectory(FFx.P('cwd\_D-RAG'));
  FFx.Put('copy\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Assert.IsTrue(SetCurrentDir(FFx.P('cwd')), 'cd into the run folder');
  var A: string:= TProjectSettings.ResolveAnchor('', FFx.P('copy\Lone.pas'), '', '');
  Assert.AreEqual('', A, 'no _D-RAG at or above copy\: the CWD''s _D-RAG must not be the anchor');
  { positive control: the project's own _D-RAG (made by the index in Setup) anchors a file of that project }
  Assert.AreEqual(ExcludeTrailingPathDelimiter(FFx.P('proj')),
    TProjectSettings.ResolveAnchor('', FFx.P('proj\UCfg.pas'), '', ''), 'the project folder anchors its own file');
end;

procedure TDLV240lintcfgcwd24CwdConfigTest.OwnerProjectSearchNeverListsCwd;
begin
  FFx.Put('cwd\Decoy.dproj', '<Project/>'#13#10);
  Assert.IsTrue(SetCurrentDir(FFx.P('cwd')), 'cd into the run folder');
  { a unit in a folder that does not exist directly under the drive root: the walk steps to the root without a write there }
  var Missing: string:= 'C' + DriveDelim + PathDelim + 'dl-dirwalk24-none' + PathDelim + 'Lone.pas';
  for var F: string in ProjectFilesNear(Missing) do
    Assert.IsFalse(SameText(ExtractFileName(F), 'Decoy.dproj'), 'the CWD''s Decoy.dproj must not be an owner: ' + F);
  { positive control: a project file beside the unit is listed }
  Assert.IsTrue(Length(ProjectFilesNear(FFx.P('proj\UCfg.pas'))) > 0, 'the project beside the unit is listed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240lintcfgcwd24CwdConfigTest);

end.
