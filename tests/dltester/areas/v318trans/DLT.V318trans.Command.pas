unit DLT.V318trans.Command;

/// <summary>2.18 TRANSSTEP2: the whole way with the program itself: export with a language, a translator fills the table, import-texts shows
/// and writes, the program changes, check-texts and the next export say what is out of date.</summary>
/// <remarks>Spec: docs\wiki\import-texts.md. Category v318trans. Every test works on a private project made here.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>export-texts --language, import-texts and check-texts.</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318CommandTest = class
  private
    FWork: string;
    function P(const pName: string): string;
    function Kept: string;
    function Run(const pVerb: string; const pMore: TArray<string>; pExitCode: Integer): TDLRunResult;
    procedure Export(const pMore: TArray<string> = nil);
    function Sheet: string;
    procedure Fill(const pKeyPart, pTranslation: string; const pState: string = '');
    function RowOf(const pKeyPart: string): string;
    procedure WriteProject(const pCaption, pStatement: string);
    procedure Translate;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>Without --apply nothing is written; with it only the file of the language and its undo file, and no source changes.</summary>
    [Test] procedure PreviewThenApply;
    /// <summary>A refused row has row, reason and text on the console and in the report; the good rows are written.</summary>
    [Test] procedure RefusedRow;
    /// <summary>Export, import without a change: nothing to write.</summary>
    [Test] procedure UnchangedTable;
    /// <summary>A changed caption is outdated, a changed statement gets its old translation offered, and neither is taken as it is.</summary>
    [Test] procedure ProgramChanges;
    /// <summary>The import can be undone, after a preview.</summary>
    [Test] procedure Undo;
    /// <summary>A password in a translation reaches no file and no answer.</summary>
    [Test] procedure NoPassword;
    /// <summary>--only-open leaves out what is valid or no text for the user.</summary>
    [Test] procedure OnlyOpen;
    /// <summary>Wrong arguments and unreadable tables are refused, and nothing is written.</summary>
    [Test] procedure Refusals;
    /// <summary>A damaged language file is named with its line and stays as it is.</summary>
    [Test] procedure DamagedLanguageFile;
    /// <summary>An import that fails when it replaces the language file leaves every byte of it, and no half file beside it; the same
    /// import runs when the file can be written again.</summary>
    [Test] procedure FailedWriteKeepsTheFile;
    /// <summary>What a person wrote into the language file comes back as it was: a remark with letters outside ASCII, the line ends.</summary>
    [Test] procedure HandWorkStays;
    /// <summary>A language file that an editor saved in a code page of Windows is refused; its letters are not written back as lost ones.</summary>
    [Test] procedure LanguageFileInACodePage;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.SysUtils, DLT.WorkDir;

const
  TABLE_FILE = 'texts.csv';
  CAPTION_KEY = 'form:uA/btnSave/Caption';
  SENT = 'Order was sent';
  NOT_SENT = 'Order was not sent';

function TDLV318CommandTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLV318CommandTest.Kept: string;
begin
  Result:= P('_DL-REPO\App.de.po');
end;

procedure TDLV318CommandTest.WriteProject(const pCaption, pStatement: string);
begin
  TDLWorkDir.WriteAsciiCrlf(P('App.dpr'), 'program App;'#10'uses'#10'  uA in ''uA.pas'' {FormA};'#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uA.pas'), 'unit uA;'#10'interface'#10'uses Forms, StdCtrls, Dialogs;'#10'type'#10'  TFormA = class(TForm)'#10'    btnSave: TButton;'#10'    procedure Go;'#10'  end;'#10 +
    'resourcestring'#10'  SCount = ''%s of %d'';'#10'implementation'#10'{$R *.dfm}'#10'procedure TFormA.Go;'#10'begin'#10'  ShowMessage(''' + pStatement + ''');'#10'end;'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uA.dfm'), 'object FormA: TFormA'#10'  Caption = ''Orders'''#10'  Font.Name = ''Tahoma'''#10'  object btnSave: TButton'#10'    Caption = ''' + pCaption + ''''#10'  end'#10'end'#10);
end;

procedure TDLV318CommandTest.Setup;
begin
  FWork:= TDLWorkDir.New('v318trans');
  WriteProject('&Save', SENT);
end;

procedure TDLV318CommandTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV318CommandTest.Run(const pVerb: string; const pMore: TArray<string>; pExitCode: Integer): TDLRunResult;
var
  Args: TArray<string>;
begin
  Args:= [pVerb, '--project', P('App.dpr')];
  Args:= Args + pMore;
  Result:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(pExitCode, Result.ExitCode, string.Join(' ', Args) + ': ' + Result.StdErr + Result.StdOut);
end;

procedure TDLV318CommandTest.Export(const pMore: TArray<string>);
var
  Args: TArray<string>;
begin
  Args:= ['--language', 'de', '--output', P(TABLE_FILE)];
  Run('export-texts', Args + pMore, 0);
end;

function TDLV318CommandTest.Sheet: string;
begin
  Result:= TFile.ReadAllText(P(TABLE_FILE), TEncoding.UTF8);
end;

{ The one line whose key begins like this. No text of this project has a comma or a line end. }
function TDLV318CommandTest.RowOf(const pKeyPart: string): string;
begin
  Result:= '';
  for var Line: string in Sheet.Split([#13#10]) do
    if Line.StartsWith(pKeyPart) then
    begin
      Assert.AreEqual('', Result, 'two rows of ' + pKeyPart);
      Result:= Line;
    end;
  Assert.AreNotEqual('', Result, 'no row ' + pKeyPart + ' in ' + Sheet);
end;

{ What a translator does: the last three cells are translation, state and the old words. }
procedure TDLV318CommandTest.Fill(const pKeyPart, pTranslation, pState: string);
begin
  var Line: string:= RowOf(pKeyPart);
  var Cells: TArray<string>:= Line.Split([',']);
  Cells[High(Cells) - 2]:= pTranslation;
  if pState <> '' then Cells[High(Cells) - 1]:= pState;
  TFile.WriteAllText(P(TABLE_FILE), Sheet.Replace(Line + #13#10, string.Join(',', Cells) + #13#10), TEncoding.UTF8);
end;

procedure TDLV318CommandTest.Translate;
begin
  Export;
  Fill(CAPTION_KEY, '&Sichern');
  Fill('code:uA/TFormA.Go/', 'Auftrag gesendet');
  Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0);
end;

procedure TDLV318CommandTest.PreviewThenApply;
begin
  Export;
  Assert.IsTrue(Sheet.Split([#13#10])[0].EndsWith('text_hash,translation_de,state_de,was_de'), Sheet);
  Assert.IsTrue(RowOf(CAPTION_KEY).EndsWith(',,new,'), RowOf(CAPTION_KEY));
  Fill(CAPTION_KEY, '&Sichern');
  var Before: string:= TFile.ReadAllText(P('uA.dfm')) + TFile.ReadAllText(P('uA.pas'));
  var Answer: string:= Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE)], 0).StdOut;
  Assert.Contains(Answer, '1 translation(s) can be taken');
  Assert.Contains(Answer, '--apply');
  Assert.IsFalse(TDirectory.Exists(P('_DL-REPO')), 'a preview writes nothing');
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0).StdOut, '1 translation(s) taken');
  Assert.Contains(TFile.ReadAllText(Kept), 'msgctxt "' + CAPTION_KEY + '"'#10'msgid "&Save"'#10'msgstr "&Sichern"');
  Assert.AreEqual<Integer>(2, Length(TDirectory.GetFiles(P('_DL-REPO'))));
  Assert.AreEqual(Before, TFile.ReadAllText(P('uA.dfm')) + TFile.ReadAllText(P('uA.pas')));
  Export;
  Assert.IsTrue(RowOf(CAPTION_KEY).EndsWith(',&Sichern,ok,'), RowOf(CAPTION_KEY));
end;

procedure TDLV318CommandTest.RefusedRow;
begin
  Export;
  Fill(CAPTION_KEY, '&Sichern');
  Fill('res:uA/SCount', '%d von %s');
  var Answer: string:= Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--output', P('refused.csv'), '--apply'], 1).StdOut;
  Assert.Contains(Answer, 'REFUSED: the placeholders stand in another order: write %1:d von %0:s');
  Assert.Contains(Answer, '"%s of %d"');
  Assert.Contains(Answer, '1 refused');
  var Report: string:= TFile.ReadAllText(P('refused.csv'), TEncoding.UTF8);
  Assert.IsTrue(Report.StartsWith('row,result,reason,key,text,translation'#13#10), Report);
  Assert.Contains(Report, ',res:uA/SCount,%s of %d,%d von %s');
  Assert.Contains(TFile.ReadAllText(Kept), '&Sichern');
  Assert.DoesNotContain(TFile.ReadAllText(Kept), 'von');
end;

procedure TDLV318CommandTest.UnchangedTable;
begin
  Translate;
  Export;
  var Before: TDateTime:= TFile.GetLastWriteTime(Kept);
  var Answer: string:= Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0).StdOut;
  Assert.Contains(Answer, '0 translation(s) taken');
  Assert.Contains(Answer, '2 there already');
  Assert.Contains(Answer, 'nothing to write');
  Assert.AreEqual(Before, TFile.GetLastWriteTime(Kept), 0, 'not written again');
end;

procedure TDLV318CommandTest.ProgramChanges;
begin
  Assert.Contains(Run('check-texts', ['--language', 'de'], 1).StdOut, 'no translations yet');
  Translate;
  WriteProject('&Save all', NOT_SENT);
  var Answer: string:= Run('check-texts', ['--language', 'de'], 1).StdOut;
  Assert.Contains(Answer, 'OUTDATED  ' + CAPTION_KEY);
  Assert.Contains(Answer, '"&Save all"');
  Assert.Contains(Answer, 'was          "&Save"');
  Assert.Contains(Answer, 'OFFERED  code:uA/TFormA.Go/');
  Assert.Contains(Answer, 'was          "' + SENT + '"');
  Assert.Contains(Answer, '1 outdated, 1 offered, 1 gone');
  Export;
  Assert.IsTrue(RowOf(CAPTION_KEY).EndsWith(',&Sichern,outdated,&Save'), RowOf(CAPTION_KEY));
  Assert.IsTrue(RowOf('code:uA/TFormA.Go/').EndsWith(',Auftrag gesendet,offered,' + SENT));
  Answer:= Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0).StdOut;
  Assert.Contains(Answer, '2 not confirmed');
  Fill(CAPTION_KEY, '&Alles sichern');
  Fill('code:uA/TFormA.Go/', 'Auftrag gesendet', 'ok');
  Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--remove-gone', '--apply'], 0);
  Assert.Contains(Run('check-texts', ['--language', 'de'], 1).StdOut, '2 valid, 0 renamed, 2 new, 0 outdated, 0 offered, 0 gone');
  Export;
  Fill('form:uA/(form)/Caption', 'Auftr'#$E4'ge');
  Fill('res:uA/SCount', '%1:d von %0:s');
  Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0);
  Run('check-texts', ['--language', 'de'], 0);
  Assert.Contains(TFile.ReadAllText(Kept, TEncoding.UTF8), 'msgstr "Auftr'#$E4'ge"');
end;

procedure TDLV318CommandTest.Undo;
begin
  Translate;
  Assert.Contains(Run('import-texts', ['--language', 'de', '--undo'], 0).StdOut, 'add --apply');
  Assert.IsTrue(TFile.Exists(Kept));
  Assert.Contains(Run('import-texts', ['--language', 'de', '--undo', '--apply'], 0).StdOut, 'undone');
  Assert.IsFalse(TFile.Exists(Kept));
  Assert.Contains(Run('import-texts', ['--language', 'de', '--undo', '--apply'], 1).StdErr, 'no import to undo');
end;

procedure TDLV318CommandTest.NoPassword;
begin
  Export;
  Fill(CAPTION_KEY, 'User=bob;Password=geheim99');
  var Answer: TDLRunResult:= Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--output', P('refused.csv'), '--apply'], 1);
  Assert.Contains(Answer.StdOut, 'password');
  Assert.Contains(Answer.StdOut, '"&Save"', 'the text is named');
  Assert.DoesNotContain(Answer.StdOut + Answer.StdErr, 'geheim99');
  Assert.DoesNotContain(TFile.ReadAllText(P('refused.csv')), 'geheim99');
  Assert.IsFalse(TFile.Exists(Kept), 'there was nothing to write');
end;

procedure TDLV318CommandTest.OnlyOpen;
begin
  Export;
  Assert.Contains(Sheet, 'Tahoma', 'control');
  Translate;
  Assert.Contains(Run('export-texts', ['--language', 'de', '--only-open', '--output', P(TABLE_FILE)], 0).StdErr, 'de: 2 of them new');
  Assert.DoesNotContain(Sheet, CAPTION_KEY);
  Assert.DoesNotContain(Sheet, 'Tahoma');
  Assert.Contains(Sheet, 'res:uA/SCount');
end;

procedure TDLV318CommandTest.Refusals;
begin
  Assert.Contains(Run('import-texts', ['--from', P('uA.pas')], 2).StdErr, '--language is missing');
  Assert.Contains(Run('import-texts', ['--language', 'd:\x', '--from', P('uA.pas')], 2).StdErr, 'code like de');
  Assert.Contains(Run('import-texts', ['--language', 'de'], 2).StdErr, '--undo');
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P('nothing.csv')], 2).StdErr, 'not found');
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P('uA.pas'), '--apply'], 2).StdErr, 'no column "key"');
  Export;
  Assert.Contains(Run('import-texts', ['--language', 'fr', '--from', P(TABLE_FILE)], 2).StdErr, 'translation_de');
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--output', P('uA.pas')], 2).StdErr, '--output');
  Assert.Contains(Run('export-texts', ['--only-open'], 2).StdErr, '--language');
  Run('import-texts', ['--nonsense'], 3);
  Run('check-texts', ['--apply'], 3);
  Assert.IsFalse(TDirectory.Exists(P('_DL-REPO')));
end;

procedure TDLV318CommandTest.DamagedLanguageFile;
const
  DAMAGED = '<<<<<<< HEAD'#10'msgctxt "a"'#10;
begin
  Export;
  Fill(CAPTION_KEY, '&Sichern');
  TDirectory.CreateDirectory(P('_DL-REPO'));
  TFile.WriteAllText(Kept, DAMAGED, TEncoding.ASCII);
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 1).StdErr, 'line 1');
  Assert.AreEqual(DAMAGED, TFile.ReadAllText(Kept));
end;

procedure TDLV318CommandTest.FailedWriteKeepsTheFile;
begin
  Translate;
  Export;
  Fill(CAPTION_KEY, '&Speichern');
  var Before: TBytes:= TFile.ReadAllBytes(Kept);
  TFile.SetAttributes(Kept, [TFileAttribute.faReadOnly]);
  try
    Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 1).StdErr, 'ERROR: import-texts');
    Assert.AreEqual(Before, TFile.ReadAllBytes(Kept));
    Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(P('_DL-REPO'), '*.tmp')), 'a half file stays');
  finally
    TFile.SetAttributes(Kept, [TFileAttribute.faNormal]);
  end;
  Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0);
  Assert.Contains(TFile.ReadAllText(Kept, TEncoding.UTF8), 'msgstr "&Speichern"', 'control: the same import writes');
end;

procedure TDLV318CommandTest.HandWorkStays;
const
  PLACE = '#. TFormA > btnSave'; { a remark of a person stands before the one of the program, as in every PO file }
  REMARK = '# gepr'#$FC'ft: '#$416#$D83D#$DE00;
begin
  Translate;
  TFile.WriteAllBytes(Kept, TEncoding.UTF8.GetBytes(TFile.ReadAllText(Kept, TEncoding.UTF8).Replace(PLACE, REMARK + #10 + PLACE).Replace(#10, #13#10)));
  var Before: string:= TFile.ReadAllText(Kept, TEncoding.UTF8);
  Export;
  Fill(CAPTION_KEY, '&Speichern');
  Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 0);
  Assert.AreEqual(Before.Replace('&Sichern', '&Speichern'), TFile.ReadAllText(Kept, TEncoding.UTF8));
end;

procedure TDLV318CommandTest.LanguageFileInACodePage;
begin
  Translate;
  Export;
  Fill('res:uA/SCount', '%1:d von %0:s');
  var Ansi: TBytes:= TEncoding.ANSI.GetBytes(TFile.ReadAllText(Kept, TEncoding.UTF8).Replace('Auftrag', 'Auftr'#$E4'ge'));
  TFile.WriteAllBytes(Kept, Ansi);
  Assert.Contains(Run('import-texts', ['--language', 'de', '--from', P(TABLE_FILE), '--apply'], 1).StdErr, 'ERROR: import-texts');
  Assert.AreEqual(Ansi, TFile.ReadAllBytes(Kept));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318CommandTest);

end.
