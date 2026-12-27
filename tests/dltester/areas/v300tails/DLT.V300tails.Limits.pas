unit DLT.V300tails.Limits;

/// <summary>2.10 TAILS300: the known limits of 2.9: names outside ASCII in the refactorings, disabled rules that two programs change
/// at the same moment, the indentation of a new CreateForm line, callers in inactive code of a UTF-16 file.</summary>
/// <remarks>Category v300tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test writes its files into a folder of its own.</summary>
  [TestFixture]
  [Category('v300tails')]
  TDLV300TailsTest = class
  strict private
    FWork: string;
    function PathOf(const pName: string): string;
    procedure PutProject(const pEncoding: string);
    function AllText: string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A refactoring of a class, a method and a unit whose names have letters outside ASCII writes every place, in a UTF-8,
    /// an ANSI and a UTF-16 project.</summary>
    /// <param name="pEncoding">Encoding of the sources.</param>
    [Test]
    [TestCase('UTF-8', 'utf8')]
    [TestCase('ANSI', 'ansi')]
    [TestCase('UTF-16', 'utf16')]
    procedure Names_AreWritten(const pEncoding: string);
    /// <summary>A name that is part of a longer name outside ASCII is not that name.</summary>
    [Test] procedure Names_WholeWordsOnly;
    /// <summary>The compiler takes a name in capital and small letters outside ASCII as one, the index does not: rename refuses.</summary>
    [Test] procedure Rename_OtherCaseIsRefused;
    /// <summary>A name in letters the ANSI code page of the machine lacks is found in the index.</summary>
    [Test] procedure Names_OfAnotherAlphabet;
    /// <summary>move-member finds names that end with a letter outside ASCII: in the heading it rewrites, and in the body, where a field that
    /// stays behind refuses the move.</summary>
    [Test] procedure MoveMember_NamesThatEndOutsideAscii;
    /// <summary>NamePattern: what \w, \b and the ASCII classes become.</summary>
    [Test]
    [TestCase('a word', '^\w+$,Gr\u00F6\u00DFe,True')]
    [TestCase('a word with a blank', '^\w+$,Gr\u00F6 \u00DFe,False')]
    [TestCase('an edge', '\bGr\b,Gr\u00F6\u00DFe,False')]
    [TestCase('an edge at a blank', '\bGr\u00F6\b,x Gr\u00F6 y,True')]
    [TestCase('a class', '^[A-Za-z_][A-Za-z0-9_]*$,\u00C4b1,True')]
    [TestCase('a digit first', '^[A-Za-z_][A-Za-z0-9_]*$,1\u00C4,False')]
    procedure NamePattern_KnowsLetters(const pPattern, pText: string; pMatches: Boolean);
    /// <summary>A 2.9 program that holds the settings file under its own name of the lock is waited for.</summary>
    [Test] procedure Lock_HoldsOffTheReleaseBefore;
    /// <summary>A program that makes the folder of the file under its lock and then writes is not held up by one that asks for the lock in
    /// between.</summary>
    [Test] procedure Lock_FolderMadeUnderIt;
    /// <summary>`rules disable` waits for a program that changes the file and keeps what that one wrote.</summary>
    [Test] procedure RulesDisable_KeepsTheOtherEntry;
    /// <summary>A settings page writes its own changes of the two lists and keeps those of another program.</summary>
    [Test] procedure SaveToFile_MergesTheLists;
    /// <summary>The new CreateForm line starts with the blanks of the line it follows, whatever comment stands there.</summary>
    [Test]
    [TestCase('no comment', ',DmMain')]
    [TestCase('a comment', '{ab} ,DmMain')]
    [TestCase('letters outside ASCII', '{\u041D\u00E9} ,DmMain')]
    [TestCase('after the last one', '{\u041D\u00E9} ,')]
    procedure CreateForm_KeepsTheIndent(const pComment, pAfter: string);
    /// <summary>`document --strip` takes out of a UTF-16 unit what `document` wrote, and leaves the file UTF-16.</summary>
    [Test] procedure Strip_WritesUtf16;
    /// <summary>A caller in code that this build leaves out keeps its entry when the unit is UTF-16.</summary>
    [Test]
    [TestCase('ANSI', 'ansi')]
    [TestCase('UTF-16', 'utf16')]
    procedure InactiveCaller_KeepsItsEntry(const pEncoding: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
  System.SyncObjs,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter,
  DRagLint.Refactor.ExtractInterface.Units,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300tails';
  ENV_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  BUSY_MS = 700;
  WAIT_MS = 60000;
  UNIT_NAME = 'Gr'#$F6#$DF'e';           { a unit, a class and members in German }
  CLASS_NAME = 'TGr'#$F6#$DF'er';
  LIB_TEXT = 'unit Gr'#$F6#$DF'e;~interface~type~  TGr'#$F6#$DF'er = class~  private~    F'#$C4'nder: Integer;~  public~' +
    '    procedure '#$D6'ffne('#$E4': Integer; '#$DF': string);~    function Z'#$E4'hle: Integer;~    procedure '#$D6'ffneSp'#$E4'ter;~    procedure '#$DC'be;~  end;~' +
    'implementation~procedure TGr'#$F6#$DF'er.'#$D6'ffne('#$E4': Integer; '#$DF': string);~begin~  F'#$C4'nder:= '#$E4' + Length('#$DF');~end;~' +
    'function TGr'#$F6#$DF'er.Z'#$E4'hle: Integer;~begin~  Result:= F'#$C4'nder;~end;~procedure TGr'#$F6#$DF'er.'#$D6'ffneSp'#$E4'ter;~begin~  ' +
    #$D6'ffne(1, ''x'');~end;~procedure TGr'#$F6#$DF'er.'#$DC'be;~begin~end;~end.~';
  USE_TEXT = 'unit Nutzer;~interface~procedure Fahre;~implementation~uses~  Gr'#$F6#$DF'e;~procedure Fahre;~begin~' +
    '  var G:= TGr'#$F6#$DF'er.Create;~  try~    G.'#$D6'ffne(G.Z'#$E4'hle, '''#$E9''');~  finally~    G.Free;~  end;~end;~end.~';
  DPR_TEXT = 'program App;~uses~  Gr'#$F6#$DF'e in ''Gr'#$F6#$DF'e.pas'',~  Nutzer in ''Nutzer.pas'';~begin~  Fahre;~end.~';
  DPROJ_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~<PropertyGroup><MainSource>App.dpr</MainSource>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>~<ItemGroup>~' +
    '<DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>~' +
    '<DCCReference Include="Gr'#$F6#$DF'e.pas"/>~<DCCReference Include="Nutzer.pas"/>~</ItemGroup>~</Project>~';

{ The ANSI code page of the file is the one of Western Europe, whatever the machine has. }
function EncodingOf(const pName: string): TEncoding;
const
  CP_WESTERN = 1252;
begin
  if pName = 'utf16' then Exit(TUnicodeEncoding.Create);
  if pName = 'utf8' then Exit(TUTF8Encoding.Create);
  Result:= TMBCSEncoding.Create(CP_WESTERN);
end;

procedure WriteAs(const pPath, pText, pEncoding: string);
begin
  var Encoding: TEncoding:= EncodingOf(pEncoding);
  try
    TFile.WriteAllText(pPath, pText.Replace('~', #13#10), Encoding);
  finally
    Encoding.Free;
  end;
end;

{ \uXXXX in the text of a TestCase and in the output of the engine }
function Letters(const pText: string): string;
begin
  Result:= pText;
  for var Found: TMatch in TRegEx.Matches(pText, '\\u([0-9A-Fa-f]{4})') do
    Result:= Result.Replace(Found.Value, Char(StrToInt('$' + Found.Groups[1].Value)));
end;

procedure TDLV300TailsTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV300TailsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV300TailsTest.PathOf(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

{ The project on disk and its index; both are made anew. }
procedure TDLV300TailsTest.PutProject(const pEncoding: string);
begin
  for var Path: string in TDirectory.GetFiles(FWork) do TFile.Delete(Path);
  WriteAs(PathOf(UNIT_NAME + '.pas'), LIB_TEXT, pEncoding);
  WriteAs(PathOf('Nutzer.pas'), USE_TEXT, pEncoding);
  WriteAs(PathOf('App.dpr'), DPR_TEXT, pEncoding);
  WriteAs(PathOf('App.dproj'), DPROJ_TEXT, 'utf8');
  var Run: TDLRunResult:= TDLEngine.Run(['index', '--project', PathOf('App.dproj'), '--db', PathOf('a.sqlite'), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut);
end;

{ The units of the project after a run, in one line each run of blanks. }
function TDLV300TailsTest.AllText: string;
begin
  Result:= '';
  for var Path: string in TDirectory.GetFiles(FWork, '*.pas') do
    Result:= Result + TRegEx.Replace(TSourceFile.ReadAllText(Path), '\s+', ' ') + sLineBreak;  // dl:ok concat-in-loop@f871, regex-created-in-loop@f871 -- REVIEWED 2026-12-27 TAILS300: the few units of a fixture
end;

procedure TDLV300TailsTest.Names_AreWritten(const pEncoding: string);

const
  OPEN_NAME = #$D6'ffne';
  COUNT_NAME = 'Z'#$E4'hle';
  NO_GATE = '--no-compile-gate';
  PLAN = '--plan'; { extract-interface never writes without a build }
  FULL_NAME = UNIT_NAME + '.' + CLASS_NAME;

  { Runs the refactoring on a fresh project; every text of pWanted must be there and pGone must not. }
  procedure Check(const pArgs, pWanted: TArray<string>; const pGone: string);
  begin
    PutProject(pEncoding);
    var IsPlan: Boolean:= pArgs[High(pArgs)] = PLAN;
    var Args: TArray<string>:= pArgs + ['--db', PathOf('a.sqlite'), '--project', PathOf('App.dproj'), '--library-db', 'none'];
    if not IsPlan then Args:= Args + ['--apply', '--no-backup'];
    var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
    var Text: string:= if IsPlan then Letters(Run.StdOut) else AllText;
    Assert.AreEqual(0, Run.ExitCode, pArgs[0] + ': ' + Run.Both);
    for var Wanted: string in pWanted do Assert.Contains(Text, Wanted, False, pArgs[0] + ': ' + Run.Both);
    if pGone <> '' then Assert.DoesNotContain(Text, pGone, False, pArgs[0]);
  end;

begin
  SetEnvironmentVariable(ENV_UNGATED, '1');
  try
    Check(['change-signature', '--name', FULL_NAME + '.' + OPEN_NAME, '--add', 'Neu: Integer=7', NO_GATE],
      [OPEN_NAME + '(1, ''x'', 7)', 'G.' + OPEN_NAME + '(G.' + COUNT_NAME + ', '''#$E9''', 7)'], '');
    Check(['extract-superclass', '--class', FULL_NAME, '--name', 'TB'#$E4'se', '--members', #$DC'be', NO_GATE],
      ['TB'#$E4'se = class', CLASS_NAME + ' = class(TB'#$E4'se)', 'procedure TB'#$E4'se.'#$DC'be'], '');
    Check(['extract-interface', '--class', CLASS_NAME, '--members', OPEN_NAME + ',' + COUNT_NAME, '--reparent-interfaced', PLAN],
      ['IGr'#$F6#$DF'er = interface', CLASS_NAME + ' = class(TInterfacedObject, IGr'#$F6#$DF'er)'], '');
    Check(['extract-interface', '--class', CLASS_NAME, '--members', OPEN_NAME, '--name', 'I'#$C4'rger', '--own-unit', #$C4'rger.Intf', '--reparent-interfaced', PLAN],
      ['unit '#$C4'rger.Intf;', 'I'#$C4'rger = interface'], '');
    Check(['rename', '--kind', 'symbol', '--name', FULL_NAME + '.' + OPEN_NAME, '--to', 'Schlie'#$DF'e'],
      ['.Schlie'#$DF'e('#$E4': Integer', 'G.Schlie'#$DF'e(', OPEN_NAME + 'Sp'#$E4'ter'], OPEN_NAME + '(');
    Check(['rename', '--kind', 'symbol', '--name', FULL_NAME, '--to', 'T'#$C4'rger'], ['T'#$C4'rger = class', 'T'#$C4'rger.Create'], CLASS_NAME);
  finally
    SetEnvironmentVariable(ENV_UNGATED, nil);
  end;
end;

procedure TDLV300TailsTest.Names_WholeWordsOnly;
begin
  PutProject('utf8');
  var Run: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', UNIT_NAME + '.' + CLASS_NAME + '.'#$D6'ffne', '--to', #$C4'ndere',
    '--db', PathOf('a.sqlite'), '--project', PathOf('App.dproj'), '--library-db', 'none'], FWork);
  Assert.DoesNotContain(Run.Both, #$C4'ndereSp', False, 'a dry run');
end;

procedure TDLV300TailsTest.Rename_OtherCaseIsRefused;
begin
  PutProject('utf8');
  WriteAs(PathOf('Nutzer.pas'), USE_TEXT.Replace('G.'#$D6'ffne', 'G.'#$F6'ffne'), 'utf8');
  TDLEngine.Run(['index', '--project', PathOf('App.dproj'), '--db', PathOf('a.sqlite'), '--library-db', 'none'], FWork);
  SetEnvironmentVariable(ENV_UNGATED, '1');
  try
    var Run: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', UNIT_NAME + '.' + CLASS_NAME + '.'#$D6'ffne', '--to', 'Weit',
      '--db', PathOf('a.sqlite'), '--project', PathOf('App.dproj'), '--apply', '--no-backup', '--library-db', 'none'], FWork);
    Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
    Assert.Contains(Run.Both, 'REFUSED');
    Assert.DoesNotContain(AllText, 'Weit');
  finally
    SetEnvironmentVariable(ENV_UNGATED, nil);
  end;
end;

procedure TDLV300TailsTest.Names_OfAnotherAlphabet;
const
  NAME = #$041D#$0441#$0418#$0440#$044E;
  SOURCE = 'unit DemoU;~interface~type~  TBox%s = class~  public~    function Sum%0:s(A: Integer): Integer;~  end;~implementation~' +
    'function TBox%0:s.Sum%0:s(A: Integer): Integer;~begin~  Result:= A;~end;~end.~';
begin
  WriteAs(PathOf('DemoU.pas'), Format(SOURCE, [NAME]), 'utf8');
  TDLEngine.Run(['index', FWork, '--db', PathOf('d.sqlite')], FWork);
  var Signature: TDLRunResult:= TDLEngine.Run(['change-signature', '--name', Format('DemoU.TBox%s.Sum%0:s', [NAME]), '--add', 'B: Integer=7',
    '--db', PathOf('d.sqlite'), '--library-db', 'none'], FWork);
  Assert.DoesNotContain(Signature.Both, 'no-target');
  var Super: TDLRunResult:= TDLEngine.Run(['extract-superclass', '--class', Format('DemoU.TBox%s', [NAME]), '--name', 'TBase', '--members', 'Sum' + NAME,
    '--db', PathOf('d.sqlite'), '--library-db', 'none'], FWork);
  Assert.DoesNotContain(Super.Both, 'no-target');
end;

procedure TDLV300TailsTest.MoveMember_NamesThatEndOutsideAscii;
const
  SOURCE = 'unit DemoU;~interface~type~  TBase = class~  public~    procedure Go;~  end;~  '#$D6'Men'#$FC' = class(TBase)~  private~    Feld'#$DC': Integer;~' +
    '  public~    function Weit'#$C4': Integer;~    function Nah: Integer;~  end;~implementation~procedure TBase.Go;~begin~end;~' +
    'function '#$D6'Men'#$FC'.Weit'#$C4': Integer;~begin~  Result:= 1;~end;~function '#$D6'Men'#$FC'.Nah: Integer;~begin~  Result:= Feld'#$DC';~end;~end.~';

  function Move(const pMember: string): TDLRunResult;
  begin
    Result:= TDLEngine.Run(['move-member', '--plan', '--name', 'DemoU.'#$D6'Men'#$FC'.' + pMember, '--to-class', 'TBase', '--db', PathOf('d.sqlite'),
      '--library-db', 'none'], FWork);
  end;

begin
  WriteAs(PathOf('DemoU.pas'), SOURCE, 'utf8');
  TDLEngine.Run(['index', FWork, '--db', PathOf('d.sqlite')], FWork);
  var Moved: TDLRunResult:= Move('Weit'#$C4);
  Assert.AreEqual(0, Moved.ExitCode, Moved.Both);
  Assert.Contains(Letters(Moved.StdOut), 'function TBase.Weit'#$C4': Integer;');
  var Refused: TDLRunResult:= Move('Nah');
  Assert.AreNotEqual(0, Refused.ExitCode, Refused.Both);
  Assert.Contains(Refused.Both, 'self-use');
end;

procedure TDLV300TailsTest.NamePattern_KnowsLetters(const pPattern, pText: string; pMatches: Boolean);
begin
  Assert.AreEqual(pMatches, TRegEx.IsMatch(Letters(pText), NamePattern(Letters(pPattern))));
end;

{ A thread that holds a mutex of this name until pGo is set, then runs pLast, still holding it. The caller frees it. }
function HolderOf(const pMutex: string; pGo: TEvent; const pLast: TProc): TThread;
begin
  var Taken: TEvent:= TEvent.Create(nil, True, False, '');
  try
    Result:= TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-27 TAILS300: a test thread; the assertions after the wait fail
      begin
        var Mutex: TMutex:= TMutex.Create(nil, True, pMutex);
        try
          Taken.SetEvent;
          Assert.IsTrue(pGo.WaitFor(WAIT_MS) = wrSignaled, 'the holder was told to go on');
          if Assigned(pLast) then pLast();
          Mutex.Release;
        finally
          Mutex.Free;
        end;
      end);
    Result.FreeOnTerminate:= False;
    Result.Start;
    Assert.IsTrue(Taken.WaitFor(WAIT_MS) = wrSignaled, 'the other one holds it');
  finally
    Taken.Free;
  end;
end;

{ The name the lock of a settings file has in 2.9: made of the path as it is written, in lower case. }
function LockNameOf29(const pPath: string): string;
begin
  Result:= 'Global\drag-lint-file-' + THashSHA2.GetHashString(ExpandFileName(pPath).ToLowerInvariant);
end;

procedure TDLV300TailsTest.Lock_HoldsOffTheReleaseBefore;
begin
  var Target: string:= PathOf('drag-lint-lint.json');
  TFile.WriteAllText(Target, '{}', TEncoding.ASCII);
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Other: TThread:= HolderOf(LockNameOf29(Target), Go, nil);
  try
    var Own: TThread:= TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-27 TAILS300: a test thread; the assertions after the wait fail
      begin
        Sleep(BUSY_MS);
        Go.SetEvent;
      end);
    Own.FreeOnTerminate:= False;
    try
      Own.Start;
      var Since: UInt64:= GetTickCount64;
      var Held: IInterface:= LockForUpdate(Target);  // dl:ok write-only-local@b02d -- REVIEWED 2026-12-27 TAILS300: the lock is what the test measures
      Assert.IsTrue(GetTickCount64 - Since >= BUSY_MS div 2, 'the lock was free while a 2.9 program held it');
      Held:= nil;
    finally
      Own.Free; { waits for it: it uses Go }
    end;
  finally
    Go.SetEvent;
    Other.WaitFor;
    Other.Free;
    Go.Free;
  end;
end;

procedure TDLV300TailsTest.Lock_FolderMadeUnderIt;
const
  LIMIT_MS = 10000; { a lock gives up after 30 s }
begin
  var Target: string:= PathOf('new\drag-lint-project.json');
  var First: IInterface:= LockForUpdate(Target);  // dl:ok write-only-local@0d76 -- REVIEWED 2026-12-27 TAILS300: the held lock is what the test measures
  TDirectory.CreateDirectory(PathOf('new'));
  var Second: TThread:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-27 TAILS300: a test thread; FatalException is asserted
    begin
      LockForUpdate(Target);
    end);
  Second.FreeOnTerminate:= False;
  try
    Second.Start;
    Sleep(BUSY_MS); { it waits for First by now }
    var Since: UInt64:= GetTickCount64;
    WriteFileAtomic(Target, TEncoding.ASCII.GetBytes('{}'));
    Assert.IsTrue(GetTickCount64 - Since < LIMIT_MS, 'the two wait for each other');
    First:= nil;
    Second.WaitFor;
    Assert.IsNull(Second.FatalException, 'the second one gets the lock');
  finally
    First:= nil;
    Second.Free;
  end;
end;

procedure TDLV300TailsTest.RulesDisable_KeepsTheOtherEntry;
begin
  var Target: string:= PathOf('drag-lint-lint.json');
  TFile.WriteAllText(Target, '{ "disabled": [] }', TEncoding.ASCII);
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Other: TThread:= HolderOf(LockNameOf29(Target), Go,
    procedure
    begin
      TFile.WriteAllText(Target, '{ "disabled": ["with-statement"] }', TEncoding.ASCII);
    end);
  var Timer: TThread:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-27 TAILS300: a test thread; the assertions after the wait fail
    begin
      Sleep(4 * BUSY_MS); { the engine has read the file by now unless it waits }
      Go.SetEvent;
    end);
  Timer.FreeOnTerminate:= False;
  try
    Timer.Start;
    var Run: TDLRunResult:= TDLEngine.Run(['rules', 'disable', '--rule', 'magic-literal', '--scope', 'project', '--reason', 'a test', '--config', Target], FWork);
    Timer.WaitFor;
    Other.WaitFor;
    Assert.AreEqual(0, Run.ExitCode, Run.Both);
    var Text: string:= TFile.ReadAllText(Target);
    Assert.Contains(Text, 'magic-literal');
    Assert.Contains(Text, 'with-statement');
  finally
    Go.SetEvent;
    Timer.Free;
    Other.Free;
    Go.Free;
  end;
end;

procedure TDLV300TailsTest.SaveToFile_MergesTheLists;
begin
  var Target: string:= PathOf('drag-lint-lint.json');
  TFile.WriteAllText(Target, '{ "disabled": ["rule-a", "rule-b"], "enabled": ["rule-c"] }', TEncoding.ASCII);
  var Seen: TRuleLists:= TLintConfigWriter.ReadRuleLists(Target);
  var Mine: TLintConfig:= TLintConfig.Load(Target, '');
  TLintConfigWriter.SetRuleDisabled(Mine, 'rule-mine', True);
  TLintConfigWriter.SetRuleDisabled(Mine, 'rule-a', False);
  { another program meanwhile }
  TFile.WriteAllText(Target, '{ "disabled": ["rule-a", "rule-b", "rule-other"], "enabled": [] }', TEncoding.ASCII);
  TLintConfigWriter.SaveToFile(Target, Mine, Seen);
  var Now: TRuleLists:= TLintConfigWriter.ReadRuleLists(Target);
  Assert.AreEqual('rule-b,rule-other,rule-mine', string.Join(',', Now.Disabled));
  Assert.AreEqual('', string.Join(',', Now.Enabled), 'the other program took rule-c out');
end;

procedure TDLV300TailsTest.CreateForm_KeepsTheIndent(const pComment, pAfter: string);
const
  CREATE_LINE = '  %sApplication.CreateForm(TDmMain, DmMain);';
begin
  var Line: string:= Format(CREATE_LINE, [Letters(pComment)]);
  var Text: string:= 'program P;'#13#10'begin'#13#10'  Application.Initialize;'#13#10 + Line + #13#10'  Application.Run;'#13#10'end.'#13#10;
  var Changed: string;
  Assert.IsTrue(AddDprCreateForm(Text, 'TDmTwo', 'DmTwo', pAfter, #13#10, Changed));
  Assert.AreEqual(Text.Replace(Line, Line + #13#10'  Application.CreateForm(TDmTwo, DmTwo);'), Changed);
end;

procedure TDLV300TailsTest.Strip_WritesUtf16;
const
  MARK = 'drag-lint:auto';
begin
  PutProject('utf16');
  var Path: string:= PathOf(UNIT_NAME + '.pas');
  var Before: TBytes:= TFile.ReadAllBytes(Path);
  TDLEngine.Run(['document', '--unit', Path, '--db', PathOf('a.sqlite'), '--apply', '--no-backup'], FWork);
  Assert.Contains(TSourceFile.ReadAllText(Path), MARK, False, 'control: something was written');
  TDLEngine.Run(['index', '--project', PathOf('App.dproj'), '--db', PathOf('a.sqlite'), '--library-db', 'none'], FWork);
  var Run: TDLRunResult:= TDLEngine.Run(['document', '--unit', Path, '--db', PathOf('a.sqlite'), '--strip', '--apply', '--no-backup'], FWork);
  Assert.DoesNotContain(TSourceFile.ReadAllText(Path), MARK, False, Run.Both);
  var After: TBytes:= TFile.ReadAllBytes(Path);
  Assert.IsTrue((After[0] = Before[0]) and (After[1] = Before[1]), 'the byte order mark');
end;

procedure TDLV300TailsTest.InactiveCaller_KeepsItsEntry(const pEncoding: string);
const
  FIXTURE = 'tests\fixtures\doc_reap_xproj';
  SHARED = 'fx\shared\SharedUnit.pas';
  PROJECTS: array[0..1] of string = ('ProjA', 'ProjB');

  function ProjectFile(const pProject: string): string;
  begin
    Result:= PathOf(Format('fx\%s\%0:s.dproj', [pProject]));
  end;

begin
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), PathOf('fx'));
  WriteAs(PathOf(SHARED), TFile.ReadAllText(PathOf(SHARED)), pEncoding);
  TDLEngine.Run(['index', PathOf('fx\lib'), '--db', PathOf('lib.sqlite')], FWork);
  for var Documented: string in PROJECTS do
  begin
    for var Each: string in PROJECTS do
      TDLEngine.Run(['index', '--project', ProjectFile(Each), '--db', PathOf(Each + '.sqlite'), '--library-db', PathOf('lib.sqlite')], FWork);
    var Run: TDLRunResult:= TDLEngine.Run(['document', '--project', ProjectFile(Documented), '--db', PathOf(Documented + '.sqlite'), '--apply', '--no-backup',
      '--document-third-party'], FWork);
    var Text: string:= TSourceFile.ReadAllText(PathOf(SHARED));
    { XWork calls in code that only ProjA compiles }
    Assert.IsTrue(TRegEx.IsMatch(Text, 'Called from: [^\r\n]*SharedUnit\.TShared\.XWork'), Documented + ': ' + Run.Both);  // dl:ok regex-created-in-loop@cd69 -- REVIEWED 2026-12-27 TAILS300: two passes
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300TailsTest);

end.