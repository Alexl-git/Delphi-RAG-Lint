unit DLT.Explframe.Start;

/// <summary>What the tour says first about a project: its README, also from a folder above, and its main window.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Explorer.Types;

type
  /// <summary>README and main window of the explorer verb, on an indexed project.</summary>
  [TestFixture]
  [Category('explframe')]
  TDLExplorerStartTest = class
  strict private
    FFx: TT4e7Fx;
    function Tour(const pBody: string = ''): TExplorerModel;
    function Step(const pModel: TExplorerModel; const pKind: string): string;
  public
    /// <summary>Copies the shop project to repo\app\src of the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The README beside the project file wins over one further up.</summary>
    [Test] procedure NearestReadmeWins;
    /// <summary>Without one there, the next folder up to the version-control root counts, and the step names the file.</summary>
    [Test] procedure ReadmeAboveTheProject;
    /// <summary>A README above the version-control root, or above a project without one, belongs to something else.</summary>
    [Test] procedure ReadmeOutsideTheRootIsIgnored;
    /// <summary>No README: the step stands without a README line.</summary>
    [Test] procedure ProjectWithoutReadme;
    /// <summary>Badges, pictures, quoted notices, code, lists, tables and comments are no first paragraph.</summary>
    [Test] procedure FirstRealParagraph;
    /// <summary>A form the project file shows itself is the main window, however it is written.</summary>
    [Test] procedure ShownFormIsTheMainWindow;
    /// <summary>A created data module is no window, a created form comes before a shown one.</summary>
    [Test] procedure CreatedFormsComeFirst;
    /// <summary>No form for certain: the step says so; a program without forms has no such step.</summary>
    [Test] procedure MainWindowNotFound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common,
  DRagLint.Explorer.Readme,
  DRagLint.CLI.Explorer;

const
  SRC = 'repo\app\src\';
  SHOP_TEXT = 'Keeps the stock and the orders of a small shop.';
  USES_FORMS = 'program Shop;'#10'uses'#10'  Vcl.Forms,'#10'  Shop.Login in ''ui\Shop.Login.pas'' {LoginForm},'#10 +
    '  Shop.Main in ''ui\Shop.Main.pas'' {MainForm};'#10;

procedure TDLExplorerStartTest.Setup;
begin
  FFx:= TT4e7Fx.Create('explstart');
  FFx.CopyFixture('tests\fixtures\explorer', SRC);
end;

procedure TDLExplorerStartTest.TearDown;
begin
  FFx.Free;
end;

{ indexes the project, with another project file when pBody is given, and plans its tour }
function TDLExplorerStartTest.Tour(const pBody: string): TExplorerModel;
begin
  if pBody <> '' then
    FFx.Put(SRC + 'Shop.dpr', USES_FORMS + pBody);
  var Res:= FFx.IndexProj(FFx.P(SRC + 'Shop.dpr'), FFx.P('Shop.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Result:= BuildExplorerModel(FFx.P('Shop.sqlite'), True);
end;

function TDLExplorerStartTest.Step(const pModel: TExplorerModel; const pKind: string): string;
begin
  for var S in pModel.Tour do
    if S.Kind = pKind then
      Exit(S.Title + '|' + S.Why + '|' + string.Join('|', S.Facts));
  Result:= '';
end;

procedure TDLExplorerStartTest.NearestReadmeWins;
begin
  TDirectory.CreateDirectory(FFx.P('repo\.git'));
  FFx.Put('repo\README.md', '# Whole repository'#10#10'All the tools of the house.'#10);
  Assert.Contains(Step(Tour, 'about'), '|README.md, Corner Shop: ' + SHOP_TEXT);
end;

procedure TDLExplorerStartTest.ReadmeAboveTheProject;
begin
  TFile.Delete(FFx.P(SRC + 'README.md'));
  TDirectory.CreateDirectory(FFx.P('repo\.hg'));
  FFx.Put('repo\README.md', '# Whole repository'#10#10'All the tools of the house.'#10);
  Assert.Contains(Step(Tour, 'about'), '|../../README.md, Whole repository: All the tools of the house.');
  FFx.Put('repo\app\README.txt', 'The shop application, with its tests.'#10);
  Assert.Contains(Step(Tour, 'about'), '|../README.txt: The shop application, with its tests.', 'the nearer one, without a heading');
end;

procedure TDLExplorerStartTest.ReadmeOutsideTheRootIsIgnored;
begin
  TFile.Delete(FFx.P(SRC + 'README.md'));
  FFx.Put('repo\README.md', '# Something else'#10#10'Not about the shop at all.'#10);
  Assert.AreEqual('', Tour.Facts.ReadmeFile, 'no version-control root');
  FFx.Put('repo\app\.git', 'gitdir: elsewhere'#10);
  Assert.AreEqual('', Tour.Facts.ReadmeFile, 'above the root');
  TFile.Delete(FFx.P('repo\app\.git'));
  FFx.Put('repo\.git', 'gitdir: elsewhere'#10);
  Assert.AreEqual('../../README.md', Tour.Facts.ReadmeFile, 'control: in the root');
end;

procedure TDLExplorerStartTest.ProjectWithoutReadme;
begin
  TFile.Delete(FFx.P(SRC + 'README.md'));
  TDirectory.CreateDirectory(FFx.P('repo\.git'));
  var About:= Step(Tour, 'about');
  Assert.StartsWith('What Shop is|', About);
  Assert.DoesNotContain(About, 'README');
end;

procedure TDLExplorerStartTest.FirstRealParagraph;

  procedure Check(const pTitle, pText, pReadme, pWhat: string);
  begin
    var Got:= ParseReadme(pReadme);
    Assert.AreEqual(pTitle, Got.Title, pWhat);
    Assert.AreEqual(pText, Got.Text, pWhat);
  end;

const
  PROSE = 'The **first** [real](https://example.org) line'#10'of `text`.'#10;
  PLAIN = 'The first real line of text.';
begin
  Check('Tool', PLAIN, '# Tool'#10#10 + PROSE, 'control');
  Check('Tool', PLAIN, '# Tool'#10'[![build](a.svg)](b) ![x](y.png)'#10#10 + PROSE, 'badges');
  Check('Tool', PLAIN, '[![many words in badge][a]][b]'#10#10'# Tool #'#10#10'<p align="center"><img src="a.png" alt="one two three"></p>'#10#10 + PROSE, 'pictures');
  Check('Tool', PLAIN, '# Tool'#10#10'> [!NOTE]'#10'> This project has moved away.'#10#10 + PROSE, 'quoted notice');
  Check('Tool', PLAIN, '# Tool'#10#10'```'#10'run this command now'#10#10'and then this one'#10'```'#10#10 + PROSE, 'code');
  Check('Tool', PLAIN, '# Tool'#10#10'- one two three'#10'- four five six'#10#10'| a b c | d |'#10'|---|---|'#10#10 + PROSE, 'list and table');
  Check('Tool', PLAIN, '<!-- a comment of words'#10#10'# No -->'#10'Tool'#10'===='#10#10 + PROSE, 'comment, underlined title');
  Check('Tool', PLAIN, '<h1 align="center">Tool</h1>'#13#10#13#10 + PROSE, 'HTML title');
  Check('Tool', PLAIN, '# Tool'#10#10'## Overview'#10 + PROSE, 'under the second heading');
  Check('Tool', '', '# Tool'#10#10'![x](y.png)'#10, 'no prose');
  Check('', '', '', 'empty');
end;

procedure TDLExplorerStartTest.ShownFormIsTheMainWindow;
const
  WHY = 'The main window: TMainForm|The project file creates no form with Application.CreateForm; this is the first one it shows or runs.|';
  BODIES: array[0..5] of string = (
    'begin'#10'  MainForm:= TMainForm.Create(nil);'#10'  MainForm.ShowModal;'#10'end.'#10,
    'var F: TMainForm;'#10'begin'#10'  F:= TMainForm.Create(Application);'#10'  F.Show;'#10'  Application.Run;'#10'end.'#10,
    'begin'#10'  TMainForm.Create(nil).ShowModal;'#10'end.'#10,
    'begin'#10'  MainForm:= TMainForm.Create(nil);'#10'  MainForm.Visible:= True;'#10'  Application.Run;'#10'end.'#10,
    'begin'#10'  TMainForm.Execute;'#10'  Application.Run;'#10'end.'#10,
    'begin'#10'  MainForm:= TMainForm.Create(nil);'#10'  MainForm.ShowModal;'#10'  LoginForm:= TLoginForm.Create(nil);'#10'  LoginForm.ShowModal;'#10'end.'#10);
begin
  for var Body in BODIES do
    Assert.StartsWith(WHY, Step(Tour(Body), 'main'), Body);
end;

procedure TDLExplorerStartTest.CreatedFormsComeFirst;
begin
  var Model:= Tour('begin'#10'  LoginForm:= TLoginForm.Create(nil);'#10'  LoginForm.ShowModal;'#10 +
    '  Application.CreateForm(TMainForm, MainForm);'#10'  Application.Run;'#10'end.'#10);
  Assert.AreEqual('TLoginForm', Model.Facts.ShownForms[0].Name);
  Assert.StartsWith('The main window: TMainForm|It is the only form the project file creates.|', Step(Model, 'main'));
  { the form with most events becomes a data module, through an own base class }
  FFx.Put(SRC + 'ui\Shop.Main.pas', FFx.Text(SRC + 'ui\Shop.Main.pas').Replace('TMainForm = class(TForm)',
    'TBaseModule = class(TDataModule)'#10'  end;'#10#10'  TMainForm = class(TBaseModule)'));
  Model:= Tour('begin'#10'  Application.CreateForm(TMainForm, MainForm);'#10'  LoginForm:= TLoginForm.Create(nil);'#10 +
    '  LoginForm.ShowModal;'#10'end.'#10);
  Assert.IsTrue(Model.Facts.CreatedForms[0].IsDataModule, 'data module');
  Assert.StartsWith('The main window: TLoginForm|', Step(Model, 'main'));
end;

procedure TDLExplorerStartTest.MainWindowNotFound;
const
  TEXT = 'Which window opens first|The project has forms, but Shop.dpr does not show which one opens first. To find it, follow the calls from there.|';
begin
  Assert.AreEqual(TEXT, Step(Tour('begin'#10'end.'#10), 'main'), 'nothing shown');
  Assert.AreEqual(TEXT, Step(Tour('begin'#10'  with TLoginForm.Create(nil) do'#10'    ShowModal;'#10'  MainForm.ShowModal;'#10'end.'#10), 'main'),
    'the first dialog has no name');
  FFx.Put(SRC + 'Shop.dpr', 'program Shop;'#10'uses'#10'  Shop.Types in ''Shop.Types.pas'';'#10'begin'#10'end.'#10);
  Assert.AreEqual('', Step(Tour, 'main'), 'a program without forms');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerStartTest);

end.
