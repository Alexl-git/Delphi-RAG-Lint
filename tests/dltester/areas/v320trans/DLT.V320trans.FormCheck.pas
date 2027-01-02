unit DLT.V320trans.FormCheck;

/// <summary>2.20 TRANS320: form-check --language de shows the forms with the translations import-texts keeps.</summary>
/// <remarks>Spec: docs\wiki\form-check.md "What if". Category v320trans.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Translated captions in the forms.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320FormCheckTest = class
  strict private
    FWork: string;
    function Check(const pMore: TArray<string>; pExit: Integer = 0): string;
    procedure Translate(const pText: string);
  public
    /// <summary>An indexed project with a label that has room for Save.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A long translation is a new finding, a short one is none.</summary>
    [Test] procedure LongTranslation;
    /// <summary>Captions without a translation are counted.</summary>
    [Test] procedure Untranslated;
    /// <summary>No project, no translations, a damaged file: a usage error that says it.</summary>
    [Test] procedure Refused;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.Paths, DLT.Process, DLT.WorkDir;

const
  LANGUAGE_FILE = '_DL-REPO\App.de.po';

procedure TDLV320FormCheckTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v320formcheck');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\formcheck\lib'), TPath.Combine(FWork, 'lib'));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), 'program App;'#10'uses'#10'  uMain in ''uMain.pas'' {Main};'#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uMain.pas'), 'unit uMain;'#10'interface'#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls;'#10'type'#10'  TMain = class(TForm)'#10 +
    '    lblSave: TLabel;'#10'    lblDone: TLabel;'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uMain.dfm'), 'object Main: TMain'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''Main form'''#10'  ClientHeight = 200'#10 +
    '  ClientWidth = 400'#10'  Font.Charset = DEFAULT_CHARSET'#10'  Font.Height = -11'#10'  Font.Name = ''Tahoma'''#10'  PixelsPerInch = 96'#10'  TextHeight = 13'#10 +
    '  object lblSave: TLabel'#10'    Left = 8'#10'    Top = 8'#10'    Width = 60'#10'    Height = 13'#10'    AutoSize = False'#10'    Caption = ''Save'''#10'  end'#10 +
    '  object lblDone: TLabel'#10'    Left = 8'#10'    Top = 40'#10'    Width = 60'#10'    Height = 13'#10'    AutoSize = False'#10'    Caption = ''Done'''#10'  end'#10'end'#10);
  var Lib:= TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, 'lib'), '--db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  Assert.AreEqual(0, Integer(Lib.ExitCode), Lib.StdOut + Lib.StdErr);
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(FWork, 'App.dpr')], FWork);
  Assert.AreEqual(0, Integer(Ran.ExitCode), Ran.StdOut + Ran.StdErr);
end;

procedure TDLV320FormCheckTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV320FormCheckTest.Check(const pMore: TArray<string>; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-check', '--project', TPath.Combine(FWork, 'App.dpr'), '--library-db', TPath.Combine(FWork, 'lib.sqlite')];
  { the program, not the engine in this process: form-check starts lint-all as a process of its own }
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork);
  Assert.AreEqual(pExit, Integer(Ran.ExitCode), Ran.StdOut + Ran.StdErr);
  Result:= Ran.StdOut + Ran.StdErr;
end;

{ The translations hold one entry, for the caption of lblSave. }
procedure TDLV320FormCheckTest.Translate(const pText: string);
begin
  TDirectory.CreateDirectory(TPath.Combine(FWork, '_DL-REPO'));
  TFile.WriteAllText(TPath.Combine(FWork, LANGUAGE_FILE), 'msgid ""'#10'msgstr ""'#10'"Language: de\n"'#10#10'msgctxt "form:uMain/lblSave/Caption"'#10'msgid "Save"'#10'msgstr "' +
    pText + '"'#10);
end;

procedure TDLV320FormCheckTest.LongTranslation;
begin
  Assert.DoesNotContain(Check([]), 'lblSave', 'control: it fits as it is');
  Translate('Alle Eingaben jetzt speichern');
  var Answer: string:= Check(['--language', 'de']);
  Assert.Contains(Answer, 'what if texts in de: 1 new');
  Assert.Contains(Answer, 'lblSave');
  Assert.DoesNotContain(Answer, 'lblDone', 'it has no translation and fits');
  Translate('Ja');
  Assert.Contains(Check(['--language', 'de']), 'what if texts in de: 0 new', 'control: a short translation');
end;

procedure TDLV320FormCheckTest.Untranslated;
begin
  Translate('Ja');
  Assert.Contains(Check(['--language', 'de']), '2 text(s) of the forms have no translation in de');
end;

procedure TDLV320FormCheckTest.Refused;
begin
  Translate('Ja');
  Assert.Contains(Check(['--language', 'fr'], 2), 'there are no translations in fr');
  Assert.Contains(Check(['--language', '../x'], 2), '--language takes a code');
  TFile.AppendAllText(TPath.Combine(FWork, LANGUAGE_FILE), '<<<<<<< mine'#10);
  Assert.Contains(Check(['--language', 'de'], 2), 'Was a merge not finished');
  var Alone:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', TPath.Combine(FWork, 'uMain.dfm'), '--language', 'de'], FWork);
  Assert.AreEqual(2, Integer(Alone.ExitCode));
  Assert.Contains(Alone.StdErr, '--language needs --project');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320FormCheckTest);
end.
