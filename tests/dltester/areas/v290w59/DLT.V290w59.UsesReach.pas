unit DLT.V290w59.UsesReach;

/// <summary>2.9 W5-9: unit-not-in-dpr on a project with a library folder that the compile closure does not search. A unit that a uses
/// clause names is reached, whatever the closure found; a project without a .dproj gets no advice about units outside its folder.</summary>
/// <remarks>Category v290w59.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>One small program with a form, a library folder beside it, and one own unit that no file lists.</summary>
  [TestFixture]
  [Category('v290w59')]
  TDLV290W59Test = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    function Lint(const pProject: string): TDLFindings;
    function LintAllWide(const pProject: string): TDLFindings;
  public
    /// <summary>Writes the project and the library folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A .dpr alone: classes of units in the interface or implementation uses clause, or behind one, are silent. The
    /// own unit nobody lists and the unit nobody names are reported.</summary>
    [Test] procedure ProgramOnly_NamedUnitsAreReached;
    /// <summary>The same with a .dproj.</summary>
    [Test] procedure WithDproj_NamedUnitsAreReached;
    /// <summary>The rule does not read a binary form: it says nothing about its classes, and the own unit stays.</summary>
    [Test] procedure BinaryForm_OnlyTheOwnUnit;
    /// <summary>A short name reaches a unit of the default unit scopes.</summary>
    [Test] procedure ShortName_ReachesScopedUnit;
    /// <summary>A name in a branch no configuration compiles does not count; a define of the .cfg turns it on.</summary>
    [Test] procedure Branch_CountsOnlyWhenCompiled;
    /// <summary>An index that holds the library folder too: no advice about its units, the own unit stays.</summary>
    [Test] procedure ProgramOnly_NoAdviceOutsideItsFolder;
    /// <summary>A class that a named library unit declares belongs to that unit, not to a file beside the project that declares the
    /// same name. Without the library folder the file is reported.</summary>
    [Test] procedure LibraryClass_IsNotTheFileBeside;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DRagLint.Core.Model,
  DRagLint.Lint.ProjectChecks,
  DLT.Engine,
  DLT.WorkDir;

// positive-control: unit-not-in-dpr
const
  AREA = 'v290w59';
  RULE = 'unit-not-in-dpr';
  PROGRAM_FILE = 'app\App.dpr';
  PROJECT_FILE = 'app\App.dproj';
  FORM_UNIT = 'app\UMain.pas';
  FORM_FILE = 'app\UMain.dfm';
  PROGRAM_TEXT = 'program App;~uses~  Forms,~  UMain in ''UMain.pas'' {frmMain},~  StBase in ''..\lib\stbase.pas'';~begin~' +
    '  Application.CreateForm(TfrmMain, frmMain);~end.~';
  PROJECT_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~<PropertyGroup><MainSource>App.dpr</MainSource>' +
    '</PropertyGroup>~<ItemGroup><DCCReference Include="UMain.pas"/><DCCReference Include="..\lib\stbase.pas"/></ItemGroup>~</Project>~';
  UNIT_TEXT = 'unit UMain;~interface~uses~  Windows, Classes, Forms, DBGrids, StBase, UOwn;~type~  TfrmMain = class(TForm)~' +
    '    Grid: TDBGrid;~    Socket: TClientSocket;~    Gone: TGone;~  end;~var frmMain: TfrmMain;~implementation~' +
    'uses~  ScktComp%s;~{$R *.DFM}~end.~';
  FORM_TEXT = 'object frmMain: TfrmMain~  Left = 1~  object Grid: TDBGrid~    Left = 1~  end~  object Socket: TClientSocket~' +
    '    Left = 1~  end~  object Gone: TGone~    Left = 1~  end~  object Deep: TDeep~    Left = 1~  end~end~';
  COMPONENT_UNIT = 'unit %s;~interface~uses Classes%s;~type~  %s = class(TComponent)~  end;~implementation~end.~';
  PLAIN_UNIT = 'unit %s;~interface~const Limit = 1;~implementation~end.~';
  GONE_BRANCH = '{$IFDEF WITH_GONE}, UGone{$ENDIF}';
  WORD_GONE = '"UGone"';
  WORD_OWN  = '"UOwn"';

procedure TDLV290W59Test.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  Put(PROGRAM_FILE, PROGRAM_TEXT);
  Put(FORM_UNIT, Format(UNIT_TEXT, ['']));
  Put(FORM_FILE, FORM_TEXT);
  Put('app\UOwn.pas', Format(PLAIN_UNIT, ['UOwn']));
  Put('app\UGone.pas', Format(COMPONENT_UNIT, ['UGone', '', 'TGone']));
  Put('lib\stbase.pas', Format(PLAIN_UNIT, ['StBase']));
  Put('lib\dbgrids.pas', Format(COMPONENT_UNIT, ['DBGrids', ', Deep', 'TDBGrid']));
  Put('lib\scktcomp.pas', Format(COMPONENT_UNIT, ['ScktComp', '', 'TClientSocket']));
  Put('lib\deep.pas', Format(COMPONENT_UNIT, ['Deep', '', 'TDeep']));
end;

procedure TDLV290W59Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV290W59Test.Put(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Path));
  TFile.WriteAllText(Path, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLV290W59Test.Lint(const pProject: string): TDLFindings;
begin
  Result:= TDLJson.Findings(TDLEngine.Run(['lint', '--project', TPath.Combine(FWork, pProject), '--target-compiler', '5',
    '--rule', RULE, '--json'], FWork).StdOut);
end;

function TDLV290W59Test.LintAllWide(const pProject: string): TDLFindings;
begin
  var Db: string:= TPath.Combine(FWork, 'wide.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', FWork, '--db', Db], FWork).ExitCode, 'the folder is indexed');
  Result:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--project', TPath.Combine(FWork, pProject), '--db', Db, '--no-reindex',
    '--target-compiler', '5', '--rule', RULE, '--json'], FWork).StdOut);
end;

function Messages(const pFound: TDLFindings): string;
begin
  var Texts: TArray<string>:= nil;
  for var Finding: TDLFinding in pFound.Items do Texts:= Texts + [Finding.Message];
  Result:= string.Join(sLineBreak, Texts);
end;

procedure CheckOnlyOwn(const pFound: TDLFindings);
begin
  Assert.AreEqual(1, pFound.CountOf(RULE), Messages(pFound));
  Assert.Contains(Messages(pFound), WORD_OWN);
end;

procedure CheckOnlyTrueOnes(const pFound: TDLFindings);
begin
  Assert.AreEqual(2, pFound.CountOf(RULE), pFound.Summary);
  Assert.Contains(Messages(pFound), WORD_OWN);
  Assert.Contains(Messages(pFound), WORD_GONE);
end;

procedure TDLV290W59Test.ProgramOnly_NamedUnitsAreReached;
begin
  CheckOnlyTrueOnes(Lint(PROGRAM_FILE));
end;

procedure TDLV290W59Test.WithDproj_NamedUnitsAreReached;
begin
  Put(PROJECT_FILE, PROJECT_TEXT);
  CheckOnlyTrueOnes(Lint(PROJECT_FILE));
end;

procedure TDLV290W59Test.BinaryForm_OnlyTheOwnUnit;
begin
  var Source: TStringStream:= TStringStream.Create(FORM_TEXT.Replace('~', #13#10), TEncoding.ASCII);
  try
    var Target: TFileStream:= TFileStream.Create(TPath.Combine(FWork, FORM_FILE), fmCreate);
    try
      ObjectTextToResource(Source, Target);
    finally
      Target.Free;
    end;
  finally
    Source.Free;
  end;
  CheckOnlyOwn(Lint(PROGRAM_FILE));
end;

procedure TDLV290W59Test.ShortName_ReachesScopedUnit;
begin
  Put(PROJECT_FILE, PROJECT_TEXT);
  TFile.Delete(TPath.Combine(FWork, 'lib\dbgrids.pas'));
  Put('lib\Vcl.DBGrids.pas', Format(COMPONENT_UNIT, ['Vcl.DBGrids', ', Deep', 'TDBGrid']));
  CheckOnlyTrueOnes(Lint(PROJECT_FILE));
end;

procedure TDLV290W59Test.Branch_CountsOnlyWhenCompiled;
begin
  TFile.Delete(TPath.Combine(FWork, 'app\UGone.pas'));
  Put('app\sub\Part.pas', Format(PLAIN_UNIT, ['Part']));
  Put('app\sub\UGone.pas', Format(COMPONENT_UNIT, ['UGone', '', 'TGone']));
  Put(PROGRAM_FILE, PROGRAM_TEXT.Replace('StBase in', 'Part in ''sub\Part.pas'',~  StBase in'));
  Put(FORM_UNIT, Format(UNIT_TEXT, [GONE_BRANCH]));
  CheckOnlyTrueOnes(Lint(PROGRAM_FILE));
  Put('app\App.cfg', '-DWITH_GONE~');
  CheckOnlyOwn(Lint(PROGRAM_FILE));
end;

procedure TDLV290W59Test.ProgramOnly_NoAdviceOutsideItsFolder;
begin
  { the listed library unit pulls a second one into the closure }
  Put('lib\stbase.pas', 'unit StBase;~interface~uses Buttons;~const Limit = 1;~implementation~end.~');
  Put('lib\buttons.pas', Format(COMPONENT_UNIT, ['Buttons', '', 'TBitBtn']));
  CheckOnlyTrueOnes(Lint(PROGRAM_FILE));
  CheckOnlyTrueOnes(LintAllWide(PROGRAM_FILE));
end;

procedure TDLV290W59Test.LibraryClass_IsNotTheFileBeside;

  function Told(const pLibrary: TArray<string>): Boolean;
  begin
    Result:= False;
    for var Finding: TLintFinding in TProjectChecks.CheckUnitsInDpr(TPath.Combine(FWork, PROGRAM_FILE),
      [TPath.Combine(FWork, FORM_UNIT)], True, pLibrary) do
      if Finding.Message.Contains(WORD_GONE) then Result:= True;
  end;

begin
  Put('vcl\Vcl.Comps.pas', Format(COMPONENT_UNIT, ['Vcl.Comps', '', 'TGone']));
  Put(FORM_UNIT, Format(UNIT_TEXT, [', Comps']));
  Assert.IsTrue(Told(nil), 'no library folder: the file beside the project is the only one');
  Assert.IsFalse(Told([TPath.Combine(FWork, 'vcl')]), 'the library unit declares the class');
end;

initialization  TDUnitX.RegisterTestFixture(TDLV290W59Test);

end.
