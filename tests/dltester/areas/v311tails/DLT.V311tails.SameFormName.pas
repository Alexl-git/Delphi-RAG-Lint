unit DLT.V311tails.SameFormName;

/// <summary>A rule about a form reads the code of that form, also when the project has other forms of the same class name.</summary>
/// <remarks>Old programs and collections of demos have a TForm1 in many units. Before 2.11 was released the first class of the name in the
/// index was read as well, and what it does with the Esc key silenced the rule for every other form of that name.
/// Fixture written by the test, over the small library of tests\lint-project\uiguide. Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>dfm-dialog-no-escape on forms whose class name is not unique.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsSameFormNameTest = class
  strict private
    FWork: string;
    /// <summary>A unit with one form class; pBody is the code of its only method.</summary>
    procedure WriteUnit(const pName, pClass, pParent, pUses, pBody: string);
    /// <summary>The form of a unit: a dialog with a Cancel button that does not react to Esc. pWithResult gives the button a ModalResult.</summary>
    procedure WriteForm(const pName, pClass: string; pWithResult: Boolean = True);
    /// <summary>The form files the rule reports, sorted, separated by a blank.</summary>
    function Reported: string;
  public
    /// <summary>Makes the work folder with the library.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two TForm1: the first one looks at the key, the second one does not and is reported.</summary>
    [Test] procedure TwoForms;
    /// <summary>The second TForm1 names the unit of the first one in its uses clause.</summary>
    [Test] procedure TwoForms_OneUsesTheOther;
    /// <summary>Two ancestors of one name: the one of the used unit counts, not the first one of the index.</summary>
    [Test] procedure TwoAncestors;
    /// <summary>The other way round: the ancestor of the used unit looks at the key, so the form is not reported.</summary>
    [Test] procedure TwoAncestors_UsedOneKnowsTheKey;
    /// <summary>Only the first TForm1 is shown with ShowModal, by a unit that uses its unit: the other one is no dialog.</summary>
    [Test] procedure TwoForms_OneIsShownModal;
    /// <summary>The first TForm1 is the main form of a program: the other one is still a dialog and is reported.</summary>
    [Test] procedure TwoForms_OneIsTheMainForm;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  RULE = 'dfm-dialog-no-escape';
  LOOKS_AT_KEY = 'if Key = #27 then Close;';
  DOES_NOT = 'if Key = #13 then Close;';

procedure TDLTV311tailsSameFormNameTest.WriteUnit(const pName, pClass, pParent, pUses, pBody: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'app\' + pName + '.pas'), string.Join(#13#10, ['unit ' + pName + ';', '', 'interface', '', 'uses',
    '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls' + pUses + ';', '', 'type', '  ' + pClass + ' = class(' + pParent + ')',
    '    procedure Pressed(Sender: TObject; var Key: Char);', '  end;', '', 'implementation', '', '{$R *.dfm}', '',
    'procedure ' + pClass + '.Pressed(Sender: TObject; var Key: Char);', 'begin', '  ' + pBody, 'end;', '', 'end.', '']), TEncoding.ASCII);
end;

procedure TDLTV311tailsSameFormNameTest.WriteForm(const pName, pClass: string; pWithResult: Boolean);
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'app\' + pName + '.dfm'), string.Join(#13#10, ['object ' + pClass.Substring(1) + ': ' + pClass,
    '  ClientHeight = 300', '  ClientWidth = 500', '  BorderStyle = bsDialog', '  object Cancel: TButton', '    Left = 90', '    Top = 8',
    '    Width = 75', '    Height = 25', '    Caption = ''Cancel''', (if pWithResult then '    ModalResult = 2' else '    Tag = 1'), '  end', 'end', '']),
    TEncoding.ASCII);
end;

procedure TDLTV311tailsSameFormNameTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311tails');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\uiguide\lib'), TPath.Combine(FWork, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'app'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
end;

procedure TDLTV311tailsSameFormNameTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311tailsSameFormNameTest.Reported: string;
begin
  for var Part in ['lib', 'app'] do
    TDLEngine.Run(['index', TPath.Combine(FWork, Part), '--db', TPath.Combine(FWork, Part + '.sqlite')], FWork);
  var Answer:= TDLEngine.Run(['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, 'lib.sqlite'), '--rule', RULE], FWork);
  var Names:= TList<string>.Create;
  try
    var Json:= TJSONObject.ParseJSONValue(Answer.StdOut);
    try
      Assert.IsTrue(Json is TJSONArray, Answer.StdOut + Answer.StdErr);
      for var Item in TJSONArray(Json) do
        if Item.GetValue<string>('rule') = RULE then
          Names.Add(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path')));
    finally
      Json.Free;
    end;
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
  end;
end;

procedure TDLTV311tailsSameFormNameTest.TwoForms;
begin
  WriteUnit('uFirst', 'TForm1', 'TForm', '', LOOKS_AT_KEY);
  WriteForm('uFirst', 'TForm1');
  WriteUnit('uSecond', 'TForm1', 'TForm', '', DOES_NOT);
  WriteForm('uSecond', 'TForm1');
  Assert.AreEqual('uSecond', Reported);
end;

procedure TDLTV311tailsSameFormNameTest.TwoForms_OneUsesTheOther;
begin
  WriteUnit('uFirst', 'TForm1', 'TForm', '', LOOKS_AT_KEY);
  WriteForm('uFirst', 'TForm1');
  WriteUnit('uSecond', 'TForm1', 'TForm', ', uFirst', DOES_NOT);
  WriteForm('uSecond', 'TForm1');
  Assert.AreEqual('uSecond', Reported);
end;

procedure TDLTV311tailsSameFormNameTest.TwoAncestors;
begin
  WriteUnit('uBaseA', 'TBaseForm', 'TForm', '', LOOKS_AT_KEY);
  WriteUnit('uBaseB', 'TBaseForm', 'TForm', '', DOES_NOT);
  WriteUnit('uChild', 'TChild', 'TBaseForm', ', uBaseB', DOES_NOT);
  WriteForm('uChild', 'TChild');
  Assert.AreEqual('uChild', Reported);
end;

procedure TDLTV311tailsSameFormNameTest.TwoAncestors_UsedOneKnowsTheKey;
begin
  WriteUnit('uBaseA', 'TBaseForm', 'TForm', '', DOES_NOT);
  WriteUnit('uBaseB', 'TBaseForm', 'TForm', '', LOOKS_AT_KEY);
  WriteUnit('uChild', 'TChild', 'TBaseForm', ', uBaseB', DOES_NOT);
  WriteForm('uChild', 'TChild');
  Assert.AreEqual('', Reported);
end;

procedure TDLTV311tailsSameFormNameTest.TwoForms_OneIsShownModal;
begin
  for var Name in ['uFirst', 'uSecond'] do
  begin
    WriteUnit(Name, 'TForm1', 'TForm', '', DOES_NOT);
    WriteForm(Name, 'TForm1', False);
  end;
  TFile.WriteAllText(TPath.Combine(FWork, 'app\uCaller.pas'), string.Join(#13#10, ['unit uCaller;', 'interface', 'procedure Ask;', 'implementation',
    'uses', '  uFirst;', 'procedure Ask;', 'begin', '  with TForm1.Create(nil) do', '    ShowModal;', 'end;', 'end.', '']), TEncoding.ASCII);
  Assert.AreEqual('uFirst', Reported);
end;

procedure TDLTV311tailsSameFormNameTest.TwoForms_OneIsTheMainForm;
begin
  for var Name in ['uFirst', 'uSecond'] do
  begin
    WriteUnit(Name, 'TForm1', 'TForm', '', DOES_NOT);
    WriteForm(Name, 'TForm1');
  end;
  TFile.WriteAllText(TPath.Combine(FWork, 'app\Tool.dpr'), string.Join(#13#10, ['program Tool;', 'uses', '  Vcl.Forms,', '  uFirst in ''uFirst.pas'' {Form1};',
    'var', '  Form1: TForm1;', 'begin', '  Application.CreateForm(TForm1, Form1);', '  Application.Run;', 'end.', '']), TEncoding.ASCII);
  Assert.AreEqual('uSecond', Reported);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsSameFormNameTest);

end.