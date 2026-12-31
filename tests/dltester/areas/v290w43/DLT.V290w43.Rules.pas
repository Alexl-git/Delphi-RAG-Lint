unit DLT.V290w43.Rules;

/// <summary>2.9 W4-3: gettickcount-wraparound reports only what goes wrong at the restart of the counter; a wait on a thread that frees
/// itself is reported once; two rules compare the form marks of a program file with the form files; manual-min-max and
/// new-object-read-and-dropped keep the shapes that were once missing.</summary>
/// <remarks>Each case is a source and the lines the rule must report; '-' stands for none. Category v290w43.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test.</summary>
  [TestFixture]
  [Category('v290w43')]
  TDLTV290W43Test = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    function Lines(const pVerb: TArray<string>; const pRule: string): string;
    function InBody(const pBody, pRule: string; const pArguments: TArray<string> = nil): string;
    function InProgram(const pMark, pMember, pRule: string): string;
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A sum, a comparison of two readings, a 64-bit store; silent for differences, seeds and code that handles the restart.</summary>
    /// <param name="pText">The routine, ~ for a line break; line 1 of it is line 5 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Deadline', 'procedure P;~var D: Cardinal;~begin~  D := GetTickCount + 200;~  while GetTickCount < D do Sleep(1);~end;|8', '|')]
    [TestCase('DeadlineOfAnotherObject', 'procedure P(F: TBox);~begin~  F.CloseAt := GetTickCount + F.Wait;~end;|7', '|')]
    [TestCase('StartPlusWait', 'procedure P(Wait: Cardinal);~var S: Cardinal;~begin~  S := GetTickCount;~  while GetTickCount < S + Wait do Sleep(1);~end;|9', '|')]
    [TestCase('ParameterDeadline', 'procedure P(D: Cardinal);~begin~  while D > Windows.GetTickCount() do Sleep(1);~end;|7', '|')]
    [TestCase('TwoVariables', 'procedure P;~var A, B: Cardinal;~begin~  A := GetTickCount;~  Sleep(1);~  B := GetTickCount;~  if B > A then Beep;~end;|11', '|')]
    [TestCase('InlineVariable', 'procedure P;~begin~  var D := GetTickCount + 200;~  while GetTickCount < D do Sleep(1);~end;|7', '|')]
    [TestCase('WideStore', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Beep;~end;|8', '|')]
    [TestCase('Store', 'procedure P;~var S: Cardinal;~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Beep;~end;|-', '|')]
    [TestCase('Accumulates', 'procedure P;~var S: Cardinal;~begin~  S := GetTickCount;~  S := GetTickCount - S;~  if S > 5 then Beep;~end;|-', '|')]
    [TestCase('SignedDifference', 'procedure P;~var D: Cardinal;~begin~  D := GetTickCount + 200;~  while Integer(GetTickCount - D) < 0 do Sleep(1);~end;|-', '|')]
    [TestCase('Seed', 'procedure P;~begin~  RandSeed := GetTickCount + 7;~end;|-', '|')]
    [TestCase('NotCompared', 'procedure P;~var R: Cardinal;~begin~  R := GetTickCount + 7;~  Sleep(R);~end;|-', '|')]
    [TestCase('Constant', 'procedure P;~begin~  if GetTickCount > 60000 then Beep;~end;|-', '|')]
    [TestCase('RestartTested', 'procedure P(Wait: Cardinal);~var S, N: Cardinal;~begin~  S := GetTickCount;~  repeat~    N := GetTickCount;~  until (N - S >= Wait) or (N < S);~end;|-', '|')]
    [TestCase('RestartComputed', 'procedure P;~var S, N, E: Cardinal;~begin~  S := GetTickCount;~  N := GetTickCount;~  if N >= S then E := N - S else E := High(Cardinal) - S + N;~  Sleep(E);~end;|-', '|')]
    [TestCase('Tick64', 'procedure P;~var D: UInt64;~begin~  D := GetTickCount64 + 200;~  while GetTickCount64 < D do Sleep(1);~end;|-', '|')]
    [TestCase('OwnRoutine', 'function GetTickCount: Int64;~begin~  Result := 1;~end;~procedure P(D: Int64);~begin~  if GetTickCount > D then Beep;~end;|-', '|')]
    procedure Ticks(const pText, pLines: string);
    /// <summary>A difference raises EIntOverflow only where overflow checks are on: by directive, else by the project.
    /// With an Integer reading it is computed in 64 bits: nothing is raised, but the result is wrong after 24.8 days, a finding too.</summary>
    /// <param name="pDirective">Directive above the routine.</param>
    /// <param name="pProject">Value of DCC_IntegerOverflowCheck in the project beside the unit; empty = no project.</param>
    /// <param name="pType">Type of the stored reading.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('DirectiveOn', '{$Q+},,Cardinal,10')]
    [TestCase('LongDirectiveOn', '{$OVERFLOWCHECKS ON},,DWORD,10')]
    [TestCase('Nothing', '// none,,Cardinal,-')]
    [TestCase('ProjectOn', '// none,true,Cardinal,10')]
    [TestCase('ProjectOff', '// none,false,Cardinal,-')]
    [TestCase('DirectiveWins', '{$Q-},true,Cardinal,-')]
    [TestCase('WideArithmetic', '{$Q+},,Integer,10')]
    procedure Difference(const pDirective, pProject, pType, pLines: string);
    /// <summary>The wall clock: elapsed time measured with Now stays a finding of this rule.</summary>
    /// <param name="pStatement">The statement on line 9 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Limit', 'while (Now - S) < 0.004 do Sleep(1);|9', '|')]
    [TestCase('Scaled', 'if Trunc((Now - S) * 86400) > 5 then Beep;|9', '|')]
    [TestCase('Mirrored', 'if 0.004 < Now - S then Beep;|9', '|')]
    [TestCase('Between', 'if SecondsBetween(Now, S) >= 5 then Beep;|9', '|')]
    [TestCase('Shown', 'Writeln(FormatDateTime(''nn:ss'', Now - S));|9', '|')]
    procedure WallClock(const pStatement, pLines: string);
    /// <summary>WaitFor, Free and DisposeOf on a thread that frees itself: one finding, under freeonterminate-then-wait.</summary>
    [Test] procedure OneReportPerWait;
    /// <summary>With freeonterminate-then-wait off, or asked for alone, thread-use-after-free-on-terminate reports the wait.</summary>
    [Test] procedure OtherRuleOff;
    /// <summary>form-unit-not-marked: the mark is missing in the .dpr, the .dproj, or both.</summary>
    /// <param name="pMark">What stands behind the file name.</param>
    /// <param name="pMember">What stands inside the DCCReference; '-' = the .dproj does not list the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Marked', '{OrderForm}|<Form>OrderForm</Form>|-', '|')]
    [TestCase('NoneAtAll', '|<x/>|5', '|')]
    [TestCase('ProgramOnly', '|<Form>OrderForm</Form>|5', '|')]
    [TestCase('ProjectOnlyOfOneForm', '{OrderForm}|<x/>|-', '|')]
    [TestCase('Frame', '{OrderFrame: TFrame}|<Form>OrderFrame</Form>|-', '|')]
    [TestCase('NamedType', '{OrderBox: frOrderBox}|-|-', '|')]
    [TestCase('Remark', '{ checked twice }|-|5', '|')]
    [TestCase('NotInTheProject', '{OrderForm}|-|-', '|')]
    procedure FormNotMarked(const pMark, pMember, pLines: string);
    /// <summary>A unit beside a form file that it does not link needs no mark; nor does a package.</summary>
    [Test] procedure FormNotMarkedStaysSilent;
    /// <summary>A .dproj without any mark beside a program that marks several forms, or its only one, is generated and silent; one lost
    /// mark is reported (2.17).</summary>
    [Test] procedure GeneratedProjectFile;
    /// <summary>form-mark-without-form-file: a mark in the .dpr or the .dproj, no form file beside the unit.</summary>
    /// <param name="pMark">What stands behind the file name.</param>
    /// <param name="pMember">What stands inside the DCCReference; '-' = the .dproj does not list the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Program', '{OrderForm}|-|5', '|')]
    [TestCase('Project', '|<Form>OrderForm</Form>|5', '|')]
    [TestCase('Automation', '{Query: CoClass}|-|-', '|')]
    [TestCase('Remark', '{ checked twice }|-|-', '|')]
    [TestCase('Plain', '|<x/>|-', '|')]
    procedure MarkWithoutForm(const pMark, pMember, pLines: string);
    /// <summary>A .xfm beside the unit is a form file; a unit that is not on disk proves nothing.</summary>
    [Test] procedure MarkWithoutFormStaysSilent;
    /// <summary>manual-min-max sees Result; closure-captures-loop-local sees every name of a declaration; new-object-read-and-dropped sees a class that inherits its constructor from a library class.</summary>
    [Test] procedure KeptShapes;
    /// <summary>param-type-mismatch judges a parameter of UPDATE, INSERT, DELETE and of a WHERE column that is not selected.</summary>
    [Test] procedure ParameterKinds;
    /// <summary>The repair of a reading in a 64-bit variable changes every reading and every variable it meets, or nothing; the result
    /// compiles.</summary>
    /// <param name="pText">The routine, ~ for a line break. The reading is reported in every case.</param>
    /// <param name="pFixed">The routine after the repair; '=' when the finding stays without a repair.</param>
    [Test]
    [TestCase('Direct', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Sleep(1);~end;|procedure P;~var S: Int64;~begin~  S := GetTickCount64;~  if GetTickCount64 - S > 5 then Sleep(1);~end;', '|')]
    [TestCase('CardinalToo', 'procedure P;~var S: Int64; N: Cardinal;~begin~  S := GetTickCount;~  N := GetTickCount;~  if N - S > 5 then Sleep(1);~end;|procedure P;~var S: Int64; N: Int64;~begin~  S := GetTickCount64;~  N := GetTickCount64;~  if N - S > 5 then Sleep(1);~end;', '|')]
    [TestCase('ReadingsOfBothKinds', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  if GetTickCount64 - S > 5 then Sleep(1);~end;|procedure P;~var S: Int64;~begin~  S := GetTickCount64;~  if GetTickCount64 - S > 5 then Sleep(1);~end;', '|')]
    [TestCase('Chain', 'procedure P;~var S: UInt64; N, M: DWORD;~begin~  S := 0;~  S := Winapi.Windows.GetTickCount();~  N := GetTickCount;~  M := N;~  if (N - S > 5) or (M = 0) then Sleep(1);~end;|procedure P;~var S: UInt64; N, M: UInt64;~begin~  S := 0;~  S := Winapi.Windows.GetTickCount64();~  N := GetTickCount64;~  M := N;~  if (N - S > 5) or (M = 0) then Sleep(1);~end;', '|')]
    [TestCase('Inline', 'procedure P;~begin~  var S: Int64 := GetTickCount;~  Sleep(1);~  var N: Cardinal := GetTickCount;~  if N - S > 5 then Sleep(1);~end;|procedure P;~begin~  var S: Int64 := GetTickCount64;~  Sleep(1);~  var N: Int64 := GetTickCount64;~  if N - S > 5 then Sleep(1);~end;', '|')]
    [TestCase('Loop', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  while GetTickCount - S < 5 do Sleep(1);~  S := GetTickCount;~  while GetTickCount - S < 5 do Sleep(1);~end;|procedure P;~var S: Int64;~begin~  S := GetTickCount64;~  while GetTickCount64 - S < 5 do Sleep(1);~  S := GetTickCount64;~  while GetTickCount64 - S < 5 do Sleep(1);~end;', '|')]
    [TestCase('SharedDeclaration', 'procedure P;~var S: Int64; N, E: Cardinal;~begin~  S := GetTickCount;~  N := GetTickCount;~  E := N - S;~  Sleep(E);~end;|=', '|')]
    [TestCase('Parameter', 'procedure P(N: Cardinal);~var S: Int64;~begin~  S := GetTickCount;~  if N - S > 5 then Sleep(1);~end;|=', '|')]
    [TestCase('Global', 'var S: Int64;~procedure P;~begin~  S := GetTickCount;~end;~procedure R(N: Cardinal);~begin~  if N - S > 5 then Sleep(1);~end;|=', '|')]
    [TestCase('PassedOn', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Sleep(Cardinal(S));~end;|=', '|')]
    [TestCase('OtherValue', 'procedure P(A: Cardinal);~var S: Int64; N: Cardinal;~begin~  S := GetTickCount;~  N := GetTickCount;~  if N - S > 5 then N := A;~end;|=', '|')]
    [TestCase('Conditional', 'procedure P;~var S: Int64;~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Sleep(1);~  {$IFDEF OTHER} Sleep(S); {$ENDIF}~end;|=', '|')]
    [TestCase('NestedSameName', 'procedure P;~var S: Int64;~  procedure Q;~  var S: Cardinal;~  begin~    S := 0;~    Sleep(S);~  end;~begin~  S := GetTickCount;~  Q;~  if GetTickCount - S > 5 then Sleep(1);~end;|=', '|')]
    [TestCase('SumOfIt', 'procedure P;~var S: Int64; D: Cardinal;~begin~  S := GetTickCount;~  D := S + 5;~  if GetTickCount - S > D then Sleep(1);~end;|=', '|')]
    procedure Repair(const pText, pFixed: string);  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Fix.Common,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: form-unit-not-marked
// positive-control: form-mark-without-form-file
const
  AREA = 'v290w43';
  NO_LINES = '-';
  HEAD = 'unit U;~interface~uses System.SysUtils, System.Classes, System.DateUtils, Winapi.Windows;~implementation~';
  RULE_TICK = 'gettickcount-wraparound';
  RULE_WAIT = 'freeonterminate-then-wait';
  RULE_USE  = 'thread-use-after-free-on-terminate';
  RULE_UNMARKED = 'form-unit-not-marked';
  RULE_NO_FORM  = 'form-mark-without-form-file';
  WAITS = 'procedure A(T: TThread);~begin~  T.FreeOnTerminate := True;~  T.Start;~  T.WaitFor;~end;~' +
    'procedure B(T: TThread);~begin~  T.FreeOnTerminate := True;~  T.Start;~  T.Free;~end;~' +
    'procedure C(T: TThread);~begin~  T.FreeOnTerminate := True;~  T.Start;~  if T.WaitFor = 0 then Beep;~end;~' +
    'procedure D(T: TThread);~begin~  T.FreeOnTerminate := True;~  T.Start;~  Sleep(T.ThreadID);~end;';
  PROGRAM_TEXT = 'program P;~uses~  Vcl.Forms,~  // Orders in ''Orders.pas'' {Old}~  Orders in ''Orders.pas''%s;~begin~end.~';
  PROJECT_TEXT = '<Project xmlns="x"><ItemGroup>~<DCCReference Include="Orders.pas">~%s~</DCCReference>~</ItemGroup></Project>~';
  FORM_UNIT = 'unit Orders;~interface~implementation~{$R *.dfm}~end.~';
  QUERY_TABLE = 'CREATE TABLE ORDERS (~  ID INTEGER NOT NULL,~  SHIPPED DATE,~  TOTAL NUMERIC(12,2),~  CONSTRAINT PK_ORDERS PRIMARY KEY (ID)~);~' +
    'CREATE TABLE ITEMS (~  ID INTEGER NOT NULL,~  SHIPPED VARCHAR(20),~  CONSTRAINT PK_ITEMS PRIMARY KEY (ID)~);~';
  { statement | parameter | accessor and value | fires }
  STATEMENTS: array[0..11] of string = (
    'UPDATE ORDERS SET SHIPPED = :D WHERE ID = :ID|D|AsString := AText|1',
    'UPDATE ORDERS SET SHIPPED = :D WHERE ID = :ID|D|AsInteger := 5|1',
    'UPDATE ORDERS SET SHIPPED = :D WHERE ID = :ID|D|AsDate := ADay|0',
    'UPDATE ORDERS SET SHIPPED = :D WHERE ID = :ID|D|Value := AText|0',
    'UPDATE ORDERS SET TOTAL = :D|D|AsInteger := 5|0',
    'UPDATE ORDERS SET TOTAL = :D|D|AsDate := ADay|1',
    'DELETE FROM ORDERS WHERE SHIPPED < :D|D|AsString := AText|1',
    'INSERT INTO ORDERS (ID, SHIPPED) VALUES (:ID, :D)|D|AsString := AText|1',
    'INSERT INTO ORDERS (ID, SHIPPED) VALUES (:D, NULL)|D|AsString := AText|0',
    'SELECT ID FROM ORDERS WHERE SHIPPED >= :D|D|AsString := AText|1',
    'UPDATE ITEMS SET SHIPPED = :D|D|AsString := AText|0',
    'UPDATE ORDERS SET TOTAL = 1 WHERE ID IN (SELECT ID FROM ITEMS WHERE SHIPPED = :D)|D|AsString := AText|0');
  FORM_FILE = 'object OrderForm: TOrderForm~end~';

procedure TDLTV290W43Test.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  Put('lint.json', '{}');
end;

procedure TDLTV290W43Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290W43Test.Put(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Path));
  TFile.WriteAllText(Path, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLTV290W43Test.Lines(const pVerb: TArray<string>; const pRule: string): string;
begin
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(pVerb + ['--json', '--config', TPath.Combine(FWork, 'lint.json'),
    '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  var Numbers: TArray<Integer>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Numbers:= Numbers + [Item.StartLine];
  TArray.Sort<Integer>(Numbers);
  Result:= '';
  for var Number: Integer in Numbers do Result:= Trim(Result + ' ' + Number.ToString);
  if Result = '' then Result:= NO_LINES;
end;

function TDLTV290W43Test.InBody(const pBody, pRule: string; const pArguments: TArray<string>): string;
begin
  Put('U.pas', HEAD + pBody + '~end.~');
  var Verb: TArray<string>:= ['lint', TPath.Combine(FWork, 'U.pas'), '--library-db', 'none'];
  if pArguments = nil then Verb:= Verb + ['--rule', pRule]
  else Verb:= Verb + pArguments;
  Result:= Lines(Verb, pRule);
end;

function TDLTV290W43Test.InProgram(const pMark, pMember, pRule: string): string;
begin
  Put('P.dpr', Format(PROGRAM_TEXT, [if pMark = '' then '' else ' ' + pMark]));
  if pMember <> NO_LINES then Put('P.dproj', Format(PROJECT_TEXT, [pMember]));
  Result:= Lines(['lint', TPath.Combine(FWork, 'P.dpr'), '--library-db', 'none', '--rule', pRule], pRule);
end;

procedure TDLTV290W43Test.Ticks(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, RULE_TICK));
end;

procedure TDLTV290W43Test.Difference(const pDirective, pProject, pType, pLines: string);
begin
  if pProject <> '' then
    Put('App.dproj', '<Project xmlns="x"><PropertyGroup Condition="''$(Base)''!=''''"><DCC_IntegerOverflowCheck>' + pProject +
      '</DCC_IntegerOverflowCheck></PropertyGroup></Project>');
  Assert.AreEqual(pLines, InBody(pDirective + '~procedure P;~var S: ' + pType + ';~begin~  S := GetTickCount;~  if GetTickCount - S > 5 then Beep;~end;', RULE_TICK));
end;

procedure TDLTV290W43Test.WallClock(const pStatement, pLines: string);
begin
  Assert.AreEqual(pLines, InBody('procedure P;~var S: TDateTime;~begin~  S := Now;~  ' + pStatement + '~end;', RULE_TICK));
end;

procedure TDLTV290W43Test.OneReportPerWait;
begin
  Assert.AreEqual('9 15', InBody(WAITS, RULE_WAIT, ['--quiet']), 'the waits belong to freeonterminate-then-wait');
  Assert.AreEqual('21 27', InBody(WAITS, RULE_USE, ['--quiet']), 'every other access belongs to the other rule');
end;

procedure TDLTV290W43Test.OtherRuleOff;
begin
  Assert.AreEqual('9 15 21 27', InBody(WAITS, RULE_USE), 'asked for alone');
  Put('lint.json', '{"disabled": ["' + RULE_WAIT + '"]}');
  Assert.AreEqual('9 15 21 27', InBody(WAITS, RULE_USE, ['--quiet']), 'the other rule is off');
end;

procedure TDLTV290W43Test.FormNotMarked(const pMark, pMember, pLines: string);
begin
  Put('Orders.pas', FORM_UNIT);
  Put('Orders.dfm', FORM_FILE);
  Assert.AreEqual(pLines, InProgram(pMark, pMember, RULE_UNMARKED));
end;

procedure TDLTV290W43Test.FormNotMarkedStaysSilent;
begin
  Put('Orders.pas', FORM_UNIT);
  Put('Orders.dfm', FORM_FILE);
  Assert.AreEqual('5', InProgram('', NO_LINES, RULE_UNMARKED), 'control');
  Put('K.dpk', 'package K;~contains~  Orders in ''Orders.pas'';~end.~');
  Assert.AreEqual(NO_LINES, Lines(['lint', TPath.Combine(FWork, 'K.dpk'), '--library-db', 'none', '--rule', RULE_UNMARKED], RULE_UNMARKED), 'package');
  Put('Orders.pas', 'unit Orders;~interface~implementation~end.~');
  Assert.AreEqual(NO_LINES, InProgram('', NO_LINES, RULE_UNMARKED), 'the unit does not link the form file');
end;

// positive-control: with one mark in the .dproj the other missing one is reported, and a mark missing in the .dpr always
procedure TDLTV290W43Test.GeneratedProjectFile;
const
  TWO_FORMS = 'program P;~uses~  Vcl.Forms,~  Orders in ''Orders.pas'' {OrderForm},~  Items in ''Items.pas''%s;~begin~end.~';
  TWO_MEMBERS = '<Project xmlns="x"><ItemGroup>~<DCCReference Include="Orders.pas">%s</DCCReference>~<DCCReference Include="Items.pas"><x/></DCCReference>~</ItemGroup></Project>~';
  MARK_OF_ITEMS = ' {ItemForm}';

  function Reported(const pMark, pMember: string): string;
  begin
    Put('P.dpr', Format(TWO_FORMS, [pMark]));
    Put('P.dproj', Format(TWO_MEMBERS, [pMember]));
    Result:= Lines(['lint', TPath.Combine(FWork, 'P.dpr'), '--library-db', 'none', '--rule', RULE_UNMARKED], RULE_UNMARKED);
  end;

begin
  for var Name: string in ['Orders', 'Items'] do
  begin
    Put(Name + '.pas', FORM_UNIT.Replace('Orders', Name));
    Put(Name + '.dfm', FORM_FILE);
  end;
  Assert.AreEqual(NO_LINES, Reported(MARK_OF_ITEMS, '<x/>'), 'no mark at all in the .dproj');
  Assert.AreEqual('5', Reported(MARK_OF_ITEMS, '<Form>OrderForm</Form>'), 'one of two marks lost');
  Assert.AreEqual('5', Reported('', '<Form>OrderForm</Form>'), 'missing in both files');
  Assert.AreEqual('4 5', Reported('', '<x/>'), 'two forms and only one marked in the program: not proven generated');
  Put('P.dpr', Format(TWO_FORMS, ['']).Replace(' {OrderForm}', ''));
  Put('P.dproj', Format(TWO_MEMBERS, ['<x/>']));
  Assert.AreEqual('4 5', Lines(['lint', TPath.Combine(FWork, 'P.dpr'), '--library-db', 'none', '--rule', RULE_UNMARKED], RULE_UNMARKED), 'no mark anywhere');
end;

procedure TDLTV290W43Test.MarkWithoutForm(const pMark, pMember, pLines: string);
begin
  Put('Orders.pas', FORM_UNIT);
  Assert.AreEqual(pLines, InProgram(pMark, pMember, RULE_NO_FORM));
end;

procedure TDLTV290W43Test.MarkWithoutFormStaysSilent;
begin
  Assert.AreEqual(NO_LINES, InProgram('{OrderForm}', NO_LINES, RULE_NO_FORM), 'no unit on disk');
  Put('Orders.pas', FORM_UNIT);
  Assert.AreEqual('5', InProgram('{OrderForm}', NO_LINES, RULE_NO_FORM), 'control');
  Put('Orders.xfm', FORM_FILE);
  Assert.AreEqual(NO_LINES, InProgram('{OrderForm}', NO_LINES, RULE_NO_FORM), 'a CLX form');
end;

procedure TDLTV290W43Test.KeptShapes;
begin
  Assert.AreEqual('8', InBody('function F(A, B: Integer): Integer;~begin~  Result := A;~  if Result > B then Result := B;~end;', 'manual-min-max'));
  Assert.AreEqual('11', InBody('procedure P(L: TList);~var I, Number: Integer;~begin~  for I := 1 to 3 do~  begin~    Number := I;~    L.Add(procedure begin Writeln(Number); end);~  end;~end;',
    'closure-captures-loop-local'), 'two names in one declaration');
  Put('lib\System.Classes.pas', 'unit System.Classes;~interface~type~  TStringList = class~  public~    constructor Create;~' +
    '    function Add(const S: string): Integer;~  end;~implementation~constructor TStringList.Create;~begin~end;~' +
    'function TStringList.Add(const S: string): Integer;~begin~  Result := 0;~end;~end.~');
  Put('src\Teams.pas', 'unit Teams;~interface~uses System.Classes;~type~  TNameList = class(TStringList)~  end;~  TTeam = class~  private~' +
    '    function GetNames: TNameList;~  public~    property Names: TNameList read GetNames;~  end;~implementation~' +
    'function TTeam.GetNames: TNameList;~begin~  Result := TNameList.Create;~end;~procedure Fill(ATeam: TTeam);~begin~  ATeam.Names.Add(''a'');~end;~end.~');
  var Lib: string:= TPath.Combine(FWork, 'lib.sqlite');
  var Db: string:= TPath.Combine(FWork, 'src.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', Lib, '--library-db', 'none'], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db, '--library-db', Lib], FWork);
  Assert.AreEqual('20', Lines(['lint-all', '--db', Db, '--library-db', Lib, '--no-reindex', '--rule', 'new-object-read-and-dropped'], 'new-object-read-and-dropped'));
end;

procedure TDLTV290W43Test.Repair(const pText, pFixed: string);
var
  Detail: string;
begin
  Assert.AreNotEqual(NO_LINES, InBody(pText, RULE_TICK), 'control: the reading is reported');
  var Run: TDLRunResult:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'U.pas'), '--library-db', 'none', '--rule', RULE_TICK, '--fix', '--fix-rule', RULE_TICK, '--apply',
    '--no-backup', '--no-compile-gate', '--config', TPath.Combine(FWork, 'lint.json')], FWork);
  var Wanted: string:= HEAD + (if pFixed = '=' then pText else pFixed) + '~end.~';
  Assert.AreEqual(Wanted, TFile.ReadAllText(TPath.Combine(FWork, 'U.pas')).Replace(#13#10, '~'), Run.Both);
  Assert.IsTrue(TFix.Compiles(FWork, 'U.pas', '-B', Detail), Detail);
end;

procedure TDLTV290W43Test.ParameterKinds;begin
  var Routines: TArray<string>:= nil;
  var Wanted: string:= '';
  for var I: Integer:= 0 to High(STATEMENTS) do
  begin
    var Parts: TArray<string>:= STATEMENTS[I].Split(['|']);
    Routines:= Routines + [Format('procedure P%d(const AText: string; ADay: TDate);~var Q: TFDQuery;~begin~  Q := TFDQuery.Create(nil);~  Q.SQL.Text := ''%s'';~  Q.ParamByName(''%s'').%s;~end;~', [I, Parts[0], Parts[1], Parts[2]])];
    { a unit head of 4 lines, 7 lines per routine, the parameter on the sixth }
    if Parts[3] = '1' then Wanted:= Trim(Wanted + ' ' + (7 * I + 10).ToString);
  end;
  Put('U.pas', 'unit U;~interface~uses FireDAC.Comp.Client;~implementation~' + string.Join('', Routines) + 'end.~');
  Put('P.dpr', 'program P;~uses~  U in ''U.pas'';~begin~end.~');
  Put('P.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="U.pas"/></ItemGroup></Project>');
  Put('db.ddl', QUERY_TABLE);
  Put('_D-RAG\drag-lint-project.json', '{"fieldRepository": "repo.sqlite"}');
  var Repo: string:= TPath.Combine(FWork, 'repo.sqlite');
  var Db: string:= TPath.Combine(FWork, '_D-RAG\P.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['repo', 'init', '--repo', Repo], FWork).ExitCode, 'repo init');
  Assert.AreEqual(0, TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(FWork, 'db.ddl'), '--repo', Repo, '--apply'], FWork).ExitCode, 'repo seed-fb');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'P.dproj'), '--db', Db, '--library-db', 'none'], FWork);
  Assert.AreEqual(Wanted, Lines(['lint-all', '--db', Db, '--library-db', 'none', '--no-reindex', '--rule', 'param-type-mismatch'], 'param-type-mismatch'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290W43Test);

end.
