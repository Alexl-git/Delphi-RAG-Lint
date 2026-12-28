unit DLT.V311forms.LeftOut;

/// <summary>An --apply of a form command that wrote its forms and could not read another one ends with exit code 2: the dialog of the RAD Studio plugin and the
/// DL Console say what was written and what was left out, not an error.</summary>
/// <remarks>The output comes from a real run of form-realign. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A form with a label that can be repaired beside a form file that is damaged.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311LeftOutTest = class
  strict private
    FWork, FText, FJson: string;
    FExit: Integer;
  public
    /// <summary>Writes and indexes the forms and applies form-realign twice, for the text and for the JSON.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The dialog says that one form was written and names the file that was left out.</summary>
    [Test] procedure DialogSaysBoth;
    /// <summary>Success alone, and a real failure, read as before.</summary>
    [Test] procedure OtherAnswersStay;
    /// <summary>More than three files: three are named and the rest is counted.</summary>
    [Test] procedure ManyFilesAreCounted;
    /// <summary>The DL Console names the file too.</summary>
    [Test] procedure ConsoleSaysBoth;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DragLint.Plugin.RefactorDialogModel,
  DRagLint.Console.FormCheckData;

const
  AREA = 'v311forms';
  EOL = #13#10;
  NOT_READ = 2;
  { the classes of the VCL with their declarations, made for the realign tests }
  LIBRARY_SOURCES = 'tests\lint-project\visualrealign\lib';
  FORM_TEXT = 'object %s: T%0:s' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 200' + EOL + '  ClientWidth = 300' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL +
    '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + '  object Note: TLabel' + EOL + '    Left = 8' + EOL + '    Top = 8' + EOL + '    Width = 80' + EOL + '    Height = 9' + EOL +
    '    AutoSize = False' + EOL + '    Caption = ''Angabe''' + EOL + '  end' + EOL + 'end' + EOL;
  UNIT_TEXT = 'unit u%s;' + EOL + 'interface' + EOL + 'uses Forms, StdCtrls;' + EOL + 'type' + EOL + '  T%0:s = class(TForm)' + EOL + '    Note: TLabel;' + EOL + '  end;' + EOL + 'implementation' + EOL + '{$R *.dfm}' + EOL + 'end.' + EOL;

procedure TDLTV311LeftOutTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  for var Name in ['Good', 'Again', 'Bad'] do
  begin
    var Form:= Format(FORM_TEXT, [Name]);
    TFile.WriteAllText(TPath.Combine(FWork, 'u' + Name + '.dfm'), if Name = 'Bad' then Form.Replace('Caption = ''Angabe''', 'Caption = ''Angabe') else Form);
    TFile.WriteAllText(TPath.Combine(FWork, 'u' + Name + '.pas'), Format(UNIT_TEXT, [Name]));
  end;
  var Db:= TPath.Combine(FWork, 'some.sqlite');
  var Lib:= TPath.Combine(FWork, 'lib.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', TDLPaths.Repo(LIBRARY_SOURCES), '--db', Lib, '--library-db', 'none'], FWork);
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, ['form-realign', '--db', Db, '--library-db', Lib, '--json'], FWork);
  FJson:= Answer.StdOut;
  Answer:= TDLProcess.Run(TDLPaths.EngineExe, ['form-realign', '--db', Db, '--library-db', Lib, '--apply'], FWork);
  FText:= Answer.StdOut;
  FExit:= Answer.ExitCode;
end;

procedure TDLTV311LeftOutTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV311LeftOutTest.DialogSaysBoth;
begin
  Assert.AreEqual(NOT_READ, FExit, FText);
  var Banner:= ApplyBanner(FExit, FText);
  Assert.StartsWith('Applied: 2 form(s) written. Take it back with --undo. 1 form file(s) could not be read, or not to the end: not read to its end: ', Banner);
  Assert.Contains(Banner, 'uBad.dfm: ');
  Assert.DoesNotContain(Banner, 'exit code');
end;

procedure TDLTV311LeftOutTest.OtherAnswersStay;
begin
  Assert.AreEqual('Applied.', ApplyBanner(0, FText));
  Assert.AreEqual('Apply ended with exit code 1 -- see the output.', ApplyBanner(1, FText));
  Assert.AreEqual('Apply ended with exit code 2 -- see the output.', ApplyBanner(NOT_READ, 'ERROR: form-realign: no index'));
  Assert.AreEqual('Apply ended with exit code 2 -- see the output.', ApplyBanner(NOT_READ, 'could not be read: a.dfm: damaged'));
end;

procedure TDLTV311LeftOutTest.ManyFilesAreCounted;
begin
  var Output:= 'applied: 1 form(s) written.' + EOL;
  for var I:= 1 to 5 do
    Output:= Output + Format('not read to its end: %d.dfm: damaged' + EOL, [I]);
  Assert.AreEqual('Applied: 1 form(s) written. 5 form file(s) could not be read, or not to the end: not read to its end: 1.dfm: damaged; not read to its end: 2.dfm: damaged; not read to its end: 3.dfm: damaged and 2 more.',
    ApplyBanner(NOT_READ, Output));
end;

procedure TDLTV311LeftOutTest.ConsoleSaysBoth;
begin
  Assert.AreEqual('; 1 form file(s) could not be read, or not to the end: uBad.dfm', LeftOutText(RepairAnswerOf(NOT_READ, FJson)));
  Assert.AreEqual('', LeftOutText(RepairAnswerOf(0, '{"schema":"x","forms":[]}')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311LeftOutTest);

end.
