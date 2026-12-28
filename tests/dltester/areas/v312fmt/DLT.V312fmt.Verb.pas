unit DLT.V312fmt.Verb;

/// <summary>`format-method`: what it shows, what it refuses in plain words, and that a write changes the method and nothing else.</summary>
/// <remarks>Every test has a folder of its own, also for the backups. The formatter is third_party\yadf2\bin64\YADF2.exe. Category v312fmt.</remarks>

interface

uses
  System.JSON,
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Show, write, take back.</summary>
  [TestFixture]
  [Category('v312fmt')]
  TDLTV312FormatMethodTest = class
  strict private
    FWork: string;
    FUnit: string;
    FOptions: TArray<string>;
    function Ran(const pMore: TArray<string>; pExit: Integer): string;
    function Answer(const pMore: TArray<string>; pExit: Integer = 0): TJSONObject;
    procedure Store(const pText: string);
    procedure Refused(const pMore: TArray<string>; const pReason, pWords: string);
    function Backups: TArray<string>;
  public
    /// <summary>A folder with one unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Text and JSON preview: the new text is shown, the unit keeps its bytes and there is no backup.</summary>
    [Test] procedure PreviewWritesNothing;
    /// <summary>--apply changes the bytes of the method and no other byte; the backup has the old ones.</summary>
    [Test] procedure WritesOnlyTheMethod;
    /// <summary>Characters of Windows-1252, LF line ends, a UTF-8 mark and a missing last line end stay as they are.</summary>
    [Test]
    [TestCase('Ansi', 'ansi')]
    [TestCase('LineFeed', 'lf')]
    [TestCase('Utf8Mark', 'bom')]
    procedure KeepsEncodingAndLineEnds(const pKind: string);
    /// <summary>Two writes have two backups with different names; two times --undo gives back first the one, then the other.</summary>
    [Test] procedure BackupsAndUndo;
    /// <summary>--undo refuses a unit that was changed since, and names the backup. The unit keeps the change.</summary>
    [Test] procedure UndoRefusesAChangedUnit;
    /// <summary>Without a yadf.ini: no comment behind the end of a long method, names and variable lists as written. A yadf.ini beside the unit wins.</summary>
    [Test] procedure Options;
    /// <summary>A copy of an editor buffer takes the yadf.ini of the unit it stands for.</summary>
    [Test] procedure RealName;
    /// <summary>Every refusal is exit 1, has its reason and says in plain words what helps. Nothing is written, also with --apply.</summary>
    [Test] procedure Refusals;
    /// <summary>A method that has its form already is no refusal and no write.</summary>
    [Test] procedure NothingToChange;
    /// <summary>A write-protected unit keeps its bytes, and no run is remembered.</summary>
    [Test] procedure ReadOnlyUnit;
    /// <summary>Wrong command lines, and a formatter that is not there.</summary>
    [Test] procedure Usage;
  end;

implementation

uses
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v312fmt';
  FORMATTER = 'third_party\yadf2\bin64\YADF2.exe';
  BACKUP_FOLDER = 'backup';
  EOL = #13#10;
  ANSI_PAGE = 1252;
  LINE_A = '9';
  LINE_B = '14';
  HEAD = 'unit Unit1;' + EOL + EOL + 'interface' + EOL + EOL + 'implementation' + EOL + EOL;
  { lines 7 to 11 and 13 to 16; the lines around them are untidy on purpose }
  METHOD_A = 'procedure A;' + EOL + 'var I,J:Integer;' + EOL + 'begin' + EOL + 'if I=1 then J := 2; // say' + EOL + 'end;';
  METHOD_B = 'procedure B;' + EOL + 'BEGIN' + EOL + 'A;' + EOL + 'END;';
  BETWEEN = '   ' + EOL + EOL;
  TAIL = EOL + EOL + ' end.' + EOL;
  SOURCE = HEAD + METHOD_A + BETWEEN + METHOD_B + TAIL;
  PRETTY_A = 'procedure A;' + EOL + 'var' + EOL + '  I,J:Integer;' + EOL + 'begin' + EOL + '  if I = 1 then' + EOL + '    J := 2; // say' + EOL + 'end;';
  PRETTY_B = 'procedure B;' + EOL + 'begin' + EOL + '  A;' + EOL + 'end;';

procedure TDLTV312FormatMethodTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FUnit:= TPath.Combine(FWork, 'Unit1.pas');
  { the YADF profile of whoever runs the tests stays out }
  FOptions:= ['--no-ini'];
  Store(SOURCE);
end;

procedure TDLTV312FormatMethodTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312FormatMethodTest.Store(const pText: string);
begin
  TFile.WriteAllText(FUnit, pText, TEncoding.ASCII);
end;

function TDLTV312FormatMethodTest.Ran(const pMore: TArray<string>; pExit: Integer): string;
begin
  var Args: TArray<string>:= ['format-method', '--in', FUnit, '--formatter', TDLPaths.Repo(FORMATTER), '--backup-dir', TPath.Combine(FWork, BACKUP_FOLDER)];
  Args:= Args + FOptions + pMore;
  var Run:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(pExit, Run.ExitCode, Run.Both);
  Result:= Run.StdOut;
end;

function TDLTV312FormatMethodTest.Answer(const pMore: TArray<string>; pExit: Integer): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(Ran(pMore + ['--json'], pExit)) as TJSONObject;
  Assert.IsNotNull(Result, 'the answer is JSON');
end;

function TDLTV312FormatMethodTest.Backups: TArray<string>;
begin
  var Folder:= TPath.Combine(FWork, BACKUP_FOLDER);
  Result:= if TDirectory.Exists(Folder) then TDirectory.GetFiles(Folder, '*.pas', TSearchOption.soAllDirectories) else nil;
end;

procedure TDLTV312FormatMethodTest.PreviewWritesNothing;
begin
  var Root:= Answer(['--line', LINE_A]);
  try
    Assert.AreEqual('change', Root.GetValue<string>('result'));
    Assert.AreEqual(METHOD_A, Root.GetValue<string>('before'));
    Assert.AreEqual(PRETTY_A, Root.GetValue<string>('after'));
    Assert.AreEqual(7, Root.GetValue<Integer>('line_start'));
    Assert.AreEqual(11, Root.GetValue<Integer>('line_end'));
    Assert.IsFalse(Root.GetValue<Boolean>('applied'));
  finally
    Root.Free;
  end;
  var Text:= Ran(['--qname', 'A'], 0);
  Assert.Contains(Text, '-if I=1 then J := 2; // say');
  Assert.Contains(Text, '+  if I = 1 then');
  Assert.Contains(Text, 'nothing written');
  Assert.AreEqual(SOURCE, TFile.ReadAllText(FUnit));
  Assert.AreEqual<Integer>(0, Length(Backups));
end;

procedure TDLTV312FormatMethodTest.WritesOnlyTheMethod;
begin
  var Root:= Answer(['--line', LINE_A, '--apply']);
  try
    Assert.IsTrue(Root.GetValue<Boolean>('applied'));
    Assert.AreEqual(SOURCE, TFile.ReadAllText(Root.GetValue<string>('backup')));
  finally
    Root.Free;
  end;
  Assert.AreEqual(HEAD + PRETTY_A + BETWEEN + METHOD_B + TAIL, TFile.ReadAllText(FUnit));
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FWork)), 'nothing is left beside the unit');
end;

procedure TDLTV312FormatMethodTest.KeepsEncodingAndLineEnds(const pKind: string);
begin
  var Ansi:= TEncoding.GetEncoding(ANSI_PAGE);
  try
    var Encoding:= if pKind = 'bom' then TEncoding.UTF8 else Ansi;
    var Mark: TBytes:= if pKind = 'bom' then TEncoding.UTF8.GetPreamble else nil;
    var Comment:= '// ' + #$E4#$F6#$20AC;
    var Old:= (HEAD + METHOD_A.Replace('// say', Comment) + BETWEEN + '{ ' + #$FC + ' }' + EOL + METHOD_B + ' end.').Replace(EOL, if pKind = 'lf' then #10 else EOL);
    var Expected:= Old.Replace(METHOD_A.Replace('// say', Comment).Replace(EOL, if pKind = 'lf' then #10 else EOL),
      PRETTY_A.Replace('// say', Comment).Replace(EOL, if pKind = 'lf' then #10 else EOL));
    Assert.AreNotEqual(Old, Expected, 'the expected text is another one');
    TFile.WriteAllBytes(FUnit, Mark + Encoding.GetBytes(Old));
    Ran(['--line', LINE_A, '--apply'], 0);
    Assert.AreEqual(Expected, Encoding.GetString(TFile.ReadAllBytes(FUnit), Length(Mark), TFile.GetSize(FUnit) - Length(Mark)));
    Assert.AreEqual<Int64>(Length(Mark) + Length(Encoding.GetBytes(Expected)), TFile.GetSize(FUnit));
  finally
    Ansi.Free;
  end;
end;

procedure TDLTV312FormatMethodTest.BackupsAndUndo;
begin
  Ran(['--line', LINE_A, '--apply'], 0);
  var AfterFirst:= TFile.ReadAllText(FUnit);
  Ran(['--qname', 'B', '--apply'], 0);
  Assert.AreEqual(HEAD + PRETTY_A + BETWEEN + PRETTY_B + TAIL, TFile.ReadAllText(FUnit));
  Assert.AreEqual<Integer>(2, Length(Backups), 'each write has a backup of its own');
  Assert.Contains(Ran(['--undo'], 0), 'taken back');
  Assert.AreEqual(AfterFirst, TFile.ReadAllText(FUnit));
  Ran(['--line', LINE_B, '--apply'], 0);
  Assert.AreEqual<Integer>(3, Length(Backups), 'a backup is never used again');
  Ran(['--undo'], 0);
  Ran(['--undo'], 0);
  Assert.AreEqual(SOURCE, TFile.ReadAllText(FUnit));
  Ran(['--undo'], 1);
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FWork)), 'nothing is left beside the unit');
end;

procedure TDLTV312FormatMethodTest.UndoRefusesAChangedUnit;
begin
  Ran(['--line', LINE_A, '--apply'], 0);
  var Changed:= TFile.ReadAllText(FUnit) + '// mine' + EOL;
  Store(Changed);
  var Root:= Answer(['--undo'], 1);
  try
    Assert.AreEqual('failed', Root.GetValue<string>('result'));
    Assert.Contains(Root.GetValue<string>('message'), Backups[0]);
  finally
    Root.Free;
  end;
  Assert.AreEqual(Changed, TFile.ReadAllText(FUnit));
end;

procedure TDLTV312FormatMethodTest.Options;
const
  STATEMENTS = 20;
begin
  var Body:= '';
  for var I:= 1 to STATEMENTS do
    Body:= Body + 'ShowMessage(''x''); showmessage(''y'');' + EOL;
  Store(HEAD + 'procedure Long;' + EOL + 'var I, J: Integer;' + EOL + 'begin' + EOL + Body + 'end;' + TAIL);
  var Root:= Answer(['--qname', 'Long']);
  try
    var After:= Root.GetValue<string>('after');
    Assert.EndsWith('  showmessage(''y'');' + EOL + 'end;', After);
    Assert.Contains(After, '  I, J: Integer;');
  finally
    Root.Free;
  end;
  FOptions:= nil;
  TFile.WriteAllText(TPath.Combine(FWork, 'yadf.ini'), '[Format]' + EOL + 'Indent=4' + EOL + 'LabelLongBlocks=true' + EOL);
  Root:= Answer(['--qname', 'Long']);
  try
    var After:= Root.GetValue<string>('after');
    Assert.Contains(After, EOL + '    ShowMessage(''x'');');
    Assert.EndsWith('end; // procedure', After);
  finally
    Root.Free;
  end;
end;

procedure TDLTV312FormatMethodTest.RealName;
begin
  FOptions:= nil;
  var Folder:= TPath.Combine(FWork, 'project');
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'yadf.ini'), '[Format]' + EOL + 'Indent=5' + EOL);
  Assert.Contains(Ran(['--qname', 'B', '--file-name', TPath.Combine(Folder, 'Unit1.pas')], 0), '+     A;');
end;

procedure TDLTV312FormatMethodTest.Refused(const pMore: TArray<string>; const pReason, pWords: string);
begin
  var Before:= TFile.ReadAllText(FUnit);
  var Root:= Answer(pMore + ['--apply'], 1);
  try
    Assert.AreEqual('refused', Root.GetValue<string>('result'));
    Assert.AreEqual(pReason, Root.GetValue<string>('reason'));
    Assert.Contains(Root.GetValue<string>('message'), pWords);
    Assert.IsFalse(Root.GetValue<Boolean>('applied'));
  finally
    Root.Free;
  end;
  Assert.AreEqual(Before, TFile.ReadAllText(FUnit));
  Assert.AreEqual<Integer>(0, Length(Backups));
end;

procedure TDLTV312FormatMethodTest.Refusals;
begin
  Refused(['--line', '3'], 'not-found', 'Put the cursor between the header of a method and its last end');
  Refused(['--range', '9-14'], 'range-spans-routines', 'Choose lines of one method');
  Store(HEAD + METHOD_A + BETWEEN + METHOD_A.Replace('A;', 'A(X: Integer);') + TAIL);
  Refused(['--qname', 'A'], 'ambiguous-qname', 'Choose one by a line inside it');
  Store(HEAD + 'procedure A;' + EOL + 'begin' + EOL + '  if (x then begin' + EOL + '  :=;' + EOL + 'end;' + TAIL);
  Refused(['--line', LINE_A], 'parse-error-in-range', 'Compile the unit');
  Assert.StartsWith('not formatted: The method has a syntax error', Ran(['--line', LINE_A], 1));
end;

procedure TDLTV312FormatMethodTest.NothingToChange;
begin
  Store(HEAD + PRETTY_B + TAIL);
  var Root:= Answer(['--qname', 'B', '--apply']);
  try
    Assert.AreEqual('same', Root.GetValue<string>('result'));
    Assert.IsFalse(Root.GetValue<Boolean>('applied'));
  finally
    Root.Free;
  end;
  Assert.AreEqual<Integer>(0, Length(Backups));
end;

procedure TDLTV312FormatMethodTest.ReadOnlyUnit;
begin
  TFile.SetAttributes(FUnit, [TFileAttribute.faReadOnly]);
  try
    Ran(['--line', LINE_A, '--apply'], 1);
    Assert.AreEqual(SOURCE, TFile.ReadAllText(FUnit));
  finally
    TFile.SetAttributes(FUnit, [TFileAttribute.faNormal]);
  end;
  Ran(['--undo'], 1);
end;

procedure TDLTV312FormatMethodTest.Usage;
begin
  Ran([], 2);
  Ran(['--line', '0'], 2);
  Ran(['--line', '$ROW'], 2);
  Ran(['--line', LINE_A, '--qname', 'A'], 2);
  Ran(['--undo', '--line', LINE_A], 2);
  Ran(['--line', LINE_A, '--nonsense'], 3);
  Assert.AreEqual(2, TDLEngine.Run(['format-method', '--in', TPath.Combine(FWork, 'None.pas'), '--line', LINE_A], FWork).ExitCode);
  var Missing:= TDLEngine.Run(['format-method', '--in', FUnit, '--line', LINE_A, '--formatter', TPath.Combine(FWork, 'none.exe')], FWork);
  Assert.AreEqual(1, Missing.ExitCode);
  Assert.Contains(Missing.StdErr, 'install drag-lint again');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312FormatMethodTest);

end.
