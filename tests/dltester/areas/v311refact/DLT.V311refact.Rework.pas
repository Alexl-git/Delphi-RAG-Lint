unit DLT.V311refact.Rework;

/// <summary>2.11 REFACT311: a backup never replaces an older one, a renamed parameter is renamed in its documentation, and
/// `rules disable --scope line` asks lint as `allow` does.</summary>
/// <remarks>Category v311refact.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test has files of its own in a folder of its own.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311ReworkTest = class
  strict private
    FWork: string;
    function Put(const pName, pText: string): string;
    procedure Rename(const pFile, pPlace: string);
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The backup gets a free name with the next number; every older backup keeps its bytes.</summary>
    /// <param name="pThere">The backups that are there, as the parts between the name of the unit and `bak`.</param>
    /// <param name="pNew">The part of the new one.</param>
    [Test]
    [TestCase('none is there', '-;.', ';')]
    [TestCase('one is there', '.;.2.', ';')]
    [TestCase('a gap is not filled', '. .4.;.5.', ';')]
    [TestCase('a strange name does not count', '. .x.;.2.', ';')]
    procedure Backup_TakesAFreeName(const pThere, pNew: string);
    /// <summary>The newest backup with the same bytes is used again.</summary>
    [Test] procedure Backup_OfTheSameBytesIsOne;
    /// <summary>Verbs with a writer of their own keep an older backup too.</summary>
    /// <param name="pVerb">The verb with its arguments.</param>
    /// <param name="pFile">The file it rewrites.</param>
    [Test]
    [TestCase('doc-forget', 'doc-forget --scope @ --project Old --apply|Tagged.pas', '|')]
    [TestCase('reconcile-project', 'reconcile-project @\App.dpr --apply|App.dpr', '|')]
    procedure Backup_OtherVerbsKeepTheOlderOne(const pVerb, pFile: string);
    /// <summary>`param name` and `paramref name` above the declaration and above the implementation follow the parameter, whichever
    /// place the rename starts from; other names and the words of the text stay.</summary>
    /// <param name="pPlace">The place, with a bar before the name.</param>
    [Test]
    [TestCase('from the class', 'function Sum(|Left, Right: Integer): Integer;', '#')]
    [TestCase('from the implementation', 'TDocs.Sum(|Left, Right: Integer): Integer;', '#')]
    [TestCase('from the body', 'Result:= |Left + Right;', '#')]
    procedure RenamedParameter_IsRenamedInItsDocumentation(const pPlace: string);
    /// <summary>A local variable is no parameter: a `param` of its name above the routine stays.</summary>
    [Test] procedure RenamedLocal_LeavesTheDocumentation;
    /// <summary>A line without a finding is refused with exit 1 and stays as it is.</summary>
    [Test] procedure DisableLine_NeedsAFinding;
    /// <summary>Positive control: the line with the finding takes the marker, and lint is silent there.</summary>
    [Test] procedure DisableLine_TakesTheLineOfTheFinding;
    /// <summary>A marker that is there is renewed, whatever lint says about the line now.</summary>
    [Test] procedure DisableLine_RenewsAMarker;
    /// <summary>The rules see a name with a letter outside ASCII as they see any other name: the findings are the same.</summary>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('a field without F', 'field-name-prefix')]
    [TestCase('an index loop', 'index-loop-to-for-in')]
    [TestCase('a chain of ifs', 'string-if-chain')]
    [TestCase('code in a comment', 'commented-out-code')]
    [TestCase('a raise without the inner one', 'raise-in-except-without-inner')]
    procedure WideName_GivesTheSameFindings(const pRule: string);
    /// <summary>move-member --to-class writes a unit that compiles, or refuses and says why.</summary>
    /// <param name="pArgs">The member, the class and the field.</param>
    /// <param name="pRefusal">What the refusal says; empty: the move is written.</param>
    /// <param name="pText">A line the unit of the class has afterwards.</param>
    [Test]
    [TestCase('a unit name with a dot', 'Child.TChild.FList Base.TBase||uses Classes, Generics.Collections;', '|')]
    [TestCase('a var parameter on a line of its own', 'Child.TChild.Fill Base.TOther FOther||  FOther.Fill(A, B, C);', '|')]
    [TestCase('a type below the class', 'Child.TChild.FLate Child.TNear|FLate names TLate, declared below TNear|', '|')]
    [TestCase('a type below the class, declared forward', 'Child.TChild.FEarly Child.TNear||    FEarly: TEarly;', '|')]
    [TestCase('the last name of a declaration', 'Child.TChild.FTwo Child.TNear|shares its declaration with the name above it|', '|')]
    [TestCase('the first name of a declaration', 'Child.TChild.FOne Child.TNear|FOne uses FTwo|', '|')]
    procedure MoveToClass_IsWholeOrRefused(const pArgs, pRefusal, pText: string);
    /// <summary>A routine of a unit that links an object file is not deleted; the same unit without it loses the routine.</summary>
    /// <param name="pLink">The directive.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('an object file', '{$L part.obj},2')]
    [TestCase('the long form', '{$LINK part.obj},2')]
    [TestCase('another directive', '{$LONGSTRINGS ON},0')]
    procedure SafeDelete_AndObjectFiles(const pLink: string; pExit: Integer);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA     = 'v311refact';
  UNGATED  = 'DRAGLINT_RENAME_TEST_UNGATED'; { rename writes without a build }
  LINE_END = #13#10;
  OLDER    = 'the only copy of an earlier state: ';
  NO_BACKUP = '-';
  DOCS = 'unit Docs;~interface~type~  TDocs = class~    /// <summary>Adds left to <paramref name="Left"/>.</summary>~    /// <param name="Left">The Left one.</param>~' +
    '    /// <param name="Right">Not Left.</param>~    [Weak]~    function Sum(Left, Right: Integer): Integer;~    /// <param name="Left">Another routine.</param>~    procedure Other(Left: Integer);~' +
    '  end;~implementation~/// <param name=''left''>Here too.</param>~function TDocs.Sum(Left, Right: Integer): Integer;~begin~  Result:= Left + Right;~end;~' +
    'procedure TDocs.Other(Left: Integer);~begin~end;~/// <param name="Count">Stale.</param>~procedure Local;~var~  Count: Integer;~begin~  Count:= 1;~  if Count = 0 then Exit;~end;~end.~';
  MARKED = 'unit Marked;~interface~procedure P(var X: Integer);~implementation~procedure P(var X: Integer);~begin~  X:= 0;~  X:= 4711;~end;~end.~';
  LINE_PLAIN   = 7;
  LINE_FINDING = 8;
  EXIT_NOTHING = 1;

procedure TDLV311ReworkTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLV311ReworkTest.TearDown;
begin
  SetEnvironmentVariable(UNGATED, nil);
  TDLWorkDir.Drop(FWork);
end;

function TDLV311ReworkTest.Put(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Result, pText.Replace('~', LINE_END), TEncoding.ASCII);
end;

procedure TDLV311ReworkTest.Rename(const pFile, pPlace: string);
begin
  var Text: string:= TFile.ReadAllText(pFile);
  var At: Integer:= Pos(pPlace.Replace('|', ''), Text);
  Assert.IsTrue(At > 0, 'the fixture has no ' + pPlace);
  var Before: TArray<string>:= Copy(Text, 1, At + Pos('|', pPlace) - 2).Split([LINE_END]);
  var Run: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'param', '--in', pFile, '--line', IntToStr(Length(Before)),
    '--col', IntToStr(Length(Before[High(Before)]) + 1), '--to', 'Wanted', '--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

procedure TDLV311ReworkTest.Backup_TakesAFreeName(const pThere, pNew: string);
begin
  var Path: string:= Put('Docs.pas', DOCS);
  var There: TArray<string>:= if pThere = NO_BACKUP then nil else pThere.Split([' ']);
  for var Part: string in There do Put('Docs.pas' + Part + 'bak', OLDER + Part);
  Rename(Path, 'Result:= |Left + Right;');
  for var Part: string in There do Assert.AreEqual(OLDER + Part, TFile.ReadAllText(Path + Part + 'bak'));
  Assert.AreEqual(DOCS.Replace('~', LINE_END), TFile.ReadAllText(Path + pNew + 'bak'));
  Assert.AreEqual<Integer>(Length(There) + 1, Length(TDirectory.GetFiles(FWork, '*.bak')));
end;

procedure TDLV311ReworkTest.Backup_OfTheSameBytesIsOne;
begin
  var Path: string:= Put('Docs.pas', DOCS);
  Put('Docs.pas.bak', DOCS);
  Rename(Path, 'Result:= |Left + Right;');
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FWork, '*.bak')));
end;

procedure TDLV311ReworkTest.Backup_OtherVerbsKeepTheOlderOne(const pVerb, pFile: string);
begin
  Put('Tagged.pas', 'unit Tagged;~interface~/// <remarks>~/// <!-- drag-lint:auto BEGIN -->~/// <para>Called from: [Old]Main.Go (Main.pas)</para>~/// <!-- drag-lint:auto END -->~/// </remarks>~' +
    'procedure Go;~implementation~procedure Go;~begin~end;~end.~');
  Put('Used.pas', 'unit Used;~interface~implementation~end.~');
  Put('First.pas', 'unit First;~interface~uses Used;~implementation~end.~');
  Put('App.dpr', 'program App;~uses~  First in ''First.pas'';~begin~end.~');
  Put(pFile + '.bak', OLDER);
  var Path: string:= TPath.Combine(FWork, pFile);
  var Before: string:= TFile.ReadAllText(Path);
  var Run: TDLRunResult:= TDLEngine.Run(pVerb.Replace('@', FWork).Split([' ']), FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreNotEqual(Before, TFile.ReadAllText(Path), 'positive control: the verb has rewritten the file: ' + Run.Both);
  Assert.AreEqual(OLDER, TFile.ReadAllText(Path + '.bak'));
  Assert.AreEqual(Before, TFile.ReadAllText(Path + '.2.bak'));
  Assert.Contains(Run.StdErr, pFile + '.2.bak');
end;

procedure TDLV311ReworkTest.RenamedParameter_IsRenamedInItsDocumentation(const pPlace: string);
begin
  var Path: string:= Put('Docs.pas', DOCS);
  Rename(Path, pPlace);
  var Wanted: string:= DOCS.Replace('left to <paramref name="Left"/>', 'left to <paramref name="Wanted"/>').Replace('<param name="Left">The', '<param name="Wanted">The')
    .Replace('Sum(Left,', 'Sum(Wanted,').Replace('name=''left''', 'name=''Wanted''').Replace('Result:= Left', 'Result:= Wanted');
  Assert.AreEqual(Wanted.Replace('~', LINE_END), TFile.ReadAllText(Path));
end;

procedure TDLV311ReworkTest.RenamedLocal_LeavesTheDocumentation;
begin
  var Path: string:= Put('Docs.pas', DOCS);
  Rename(Path, '  |Count: Integer;');
  var After: string:= TFile.ReadAllText(Path);
  Assert.Contains(After, 'Wanted:= 1;');
  Assert.Contains(After, '<param name="Count">Stale.</param>');
end;

function DisableArgs(const pFile: string; pLine: Integer): TArray<string>;
begin
  Result:= ['rules', 'disable', '--rule', 'magic-literal', '--scope', 'line', '--in', pFile, '--line', IntToStr(pLine), '--reason', 'seen'];
end;

procedure TDLV311ReworkTest.DisableLine_NeedsAFinding;
begin
  var Path: string:= Put('Marked.pas', MARKED);
  var Run: TDLRunResult:= TDLEngine.Run(DisableArgs(Path, LINE_PLAIN), FWork);
  Assert.AreEqual(EXIT_NOTHING, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'at line ' + IntToStr(LINE_FINDING));
  Assert.AreEqual(MARKED.Replace('~', LINE_END), TFile.ReadAllText(Path));
end;

procedure TDLV311ReworkTest.DisableLine_TakesTheLineOfTheFinding;
begin
  var Path: string:= Put('Marked.pas', MARKED);
  var Run: TDLRunResult:= TDLEngine.Run(DisableArgs(Path, LINE_FINDING), FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(TFile.ReadAllLines(Path)[LINE_FINDING - 1], 'dl:ok magic-literal@');
  Run:= TDLEngine.Run(['lint', Path, '--rule', 'magic-literal'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

procedure TDLV311ReworkTest.DisableLine_RenewsAMarker;
begin
  var Path: string:= Put('Marked.pas', MARKED.Replace('X:= 0;', 'X:= 0; // dl:ok magic-literal@0000 -- old'));
  var Run: TDLRunResult:= TDLEngine.Run(DisableArgs(Path, LINE_PLAIN), FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.DoesNotContain(TFile.ReadAllText(Path), '@0000');
end;

{ The lines of the findings of the rule; every z of the source is written as pLetter. }
function FindingLines(const pPath, pRule: string; pLetter: Char): string;
const
  WIDE = 'unit Wide;~interface~uses System.SysUtils, System.Classes;~type~  TBozx = class~  private~    bozxes: Integer;~  public~    function Fizrst(Lizst: TStrings; const Kizy: string): Integer;~  end;~' +
    'implementation~function TBozx.Fizrst(Lizst: TStrings; const Kizy: string): Integer;~var~  Izx: Integer;~begin~  Result:= 0;~  for Izx:= 0 to Lizst.Count - 1 do~    if Lizst[Izx] <> '''' then Inc(bozxes);~' +
    '  if Kizy = ''a'' then~    Result:= 1~  else if Kizy = ''b'' then~    Result:= 2~  else if Kizy = ''c'' then~    Result:= 3~  else if Kizy = ''d'' then~    Result:= 4;~  //bozxes:= Lizst.Count;~' +
    '  try~    Inc(bozxes);~  except~    on Ezx: EConvertError do~      raise EAbort.Create(Ezx.Message);~  end;~end;~end.~';
begin
  TFile.WriteAllText(pPath, WIDE.Replace('z', pLetter).Replace('~', LINE_END), TEncoding.UTF8);
  var Run: TDLRunResult:= TDLEngine.Run(['lint', pPath, '--rule', pRule, '--json'], TPath.GetDirectoryName(pPath));
  var Lines: TArray<string>:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    Assert.IsTrue(Doc is TJSONArray, Run.Both);
    for var Item: TJSONValue in TJSONArray(Doc) do Lines:= Lines + [Item.GetValue<string>('start_line')];
    Result:= string.Join(' ', Lines);
  finally
    Doc.Free;
  end;
end;

procedure TDLV311ReworkTest.WideName_GivesTheSameFindings(const pRule: string);
begin
  var Path: string:= TPath.Combine(FWork, 'Wide.pas');
  var Plain: string:= FindingLines(Path, pRule, 'z');
  Assert.AreNotEqual('', Plain, 'positive control: the plain names have the finding');
  Assert.AreEqual(Plain, FindingLines(Path, pRule, #$00E4));
end;

procedure TDLV311ReworkTest.MoveToClass_IsWholeOrRefused(const pArgs, pRefusal, pText: string);
const
  BASE_UNIT  = 'unit Base;~interface~uses Classes;~type~  TBase = class~  private~    FOld: TStream;~  end;~  TOther = class~  end;~implementation~end.~';
  CHILD_UNIT = 'unit Child;~interface~uses Base, Generics.Collections;~type~  TEarly = class;~  TNear = class(TBase)~  end;~  TLate = class~  end;~  TEarly = class~  end;~' +
    '  TChild = class(TNear)~  public~    FList: TList<Integer>;~    FLate: TLate;~    FEarly: TEarly;~    FOne,~    FTwo: Integer;~    FOther: TOther;~    procedure Fill(A: Integer;~      const B: Integer;~      var C: Integer);~  end;~' +
    'implementation~procedure TChild.Fill(A: Integer;~      const B: Integer;~      var C: Integer);~begin~  C:= A + B;~end;~end.~';
begin
  Put('Base.pas', BASE_UNIT);
  Put('Child.pas', CHILD_UNIT);
  var Db: string:= TPath.Combine(FWork, 'm.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  var Parts: TArray<string>:= pArgs.Split([' ']);
  var Args: TArray<string>:= ['move-member', '--name', Parts[0], '--to-class', Parts[1], '--db', Db, '--library-db', 'none', '--apply', '--no-compile-gate'];
  if Length(Parts) > 2 then Args:= Args + ['--via', Parts[2]];
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  if pRefusal = '' then
  begin
    Assert.AreEqual(0, Run.ExitCode, Run.Both);
    Assert.Contains(TFile.ReadAllText(TPath.Combine(FWork, 'Base.pas')) + TFile.ReadAllText(TPath.Combine(FWork, 'Child.pas')), pText);
    Exit;
  end;
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, pRefusal);
  Assert.AreEqual(CHILD_UNIT.Replace('~', LINE_END), TFile.ReadAllText(TPath.Combine(FWork, 'Child.pas')));
end;

procedure TDLV311ReworkTest.SafeDelete_AndObjectFiles(const pLink: string; pExit: Integer);
begin
  var Path: string:= Put('Linked.pas', 'unit Linked;~interface~implementation~' + pLink + '~procedure Called;~begin~end;~end.~');
  var Db: string:= TPath.Combine(FWork, 'l.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  var Run: TDLRunResult:= TDLEngine.Run(['safe-delete', '--name', 'Linked.Called', '--db', Db, '--library-db', 'none', '--apply', '--no-compile-gate'], FWork);
  Assert.AreEqual(pExit, Run.ExitCode, Run.Both);
  Assert.AreEqual(pExit <> 0, TFile.ReadAllText(Path).Contains('procedure Called;'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311ReworkTest);

end.
