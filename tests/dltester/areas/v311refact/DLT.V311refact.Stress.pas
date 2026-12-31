unit DLT.V311refact.Stress;

/// <summary>2.11 REFACT311: what a run of the refactoring verbs over five public code bases broke; each case is the smallest source of one cause.</summary>
/// <remarks>Category v311refact. A case with an expected text has to change the file that way; a refused one leaves every byte.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One small unit per cause.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311StressTest = class
  strict private
    FWork: string;
    FFile: string;
    FBefore: string;
    FUngated: string;
    procedure Put(const pName, pSource: string);
    procedure Apply(const pArgs: array of string; pExitCode: Integer; const pExpected: string);
    procedure ApplyIndexed(const pArgs: array of string; pExitCode: Integer; const pExpected: string);
    procedure Extract(const pFrom, pTo: string; pExitCode: Integer; const pExpected: string);
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A name above the declaration of the renamed routine is another routine: System.Delete.</summary>
    [Test] procedure Rename_LeavesTheNameAboveTheDeclaration;
    /// <summary>`property Level;` of a descendant is renamed with the property, from both ends.</summary>
    /// <param name="pName">The property to rename.</param>
    [Test]
    [TestCase('from the first', 'Props.TFirst.Level')]
    [TestCase('from the republished one', 'Props.TSecond.Level')]
    procedure Rename_TakesTheRepublishedPropertyAlong(const pName: string);
    /// <summary>A property of a library class keeps its name.</summary>
    [Test] procedure Rename_RefusesARepublishedLibraryProperty;
    /// <summary>A routine that an object file calls keeps its name; the same routine without `{$L ..}` is renamed.</summary>
    /// <param name="pLink">The directive.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('linked', '{$L x.obj},2')]
    [TestCase('not linked', '{ no link },0')]
    procedure Rename_RefusesANameOfAnObjectFile(const pLink: string; pExit: Integer);
    /// <summary>A local is renamed in every branch of a conditional.</summary>
    [Test] procedure RenameLocal_TakesEveryConditionalBranch;
    /// <summary>A selection with the `begin` or the `end` of the block is no list of statements.</summary>
    [Test] procedure Extract_RefusesTheBeginOfTheBlock;
    /// <summary>One half of a conditional is no selection.</summary>
    [Test] procedure Extract_RefusesHalfOfAConditional;
    /// <summary>The new routine would stand outside the conditional of the selection.</summary>
    [Test] procedure Extract_RefusesTheInsideOfAConditional;
    /// <summary>An in-process verb starts as a new process does: what a lint before it left in the parse cache does not count.</summary>
    [Test] procedure Extract_RefusesAfterALintLeftPreprocessingOn;
    /// <summary>The heading of a method stands in the interface section, which does not see what only the implementation has.</summary>
    /// <param name="pType">The type of the variable.</param>
    /// <param name="pExit">The exit code.</param>
    /// <param name="pExpected">The reason, or a part of the result.</param>
    [Test]
    [TestCase('of the implementation section', 'TInner,2,TInner is declared in the implementation section')]
    [TestCase('of a unit the implementation uses', 'TWalker,2,comes from Walker')]
    [TestCase('of a unit the interface uses', 'TShown,0,procedure Taken(')]
    [TestCase('of the interface section', 'TOuter,0,procedure Taken(')]
    procedure Extract_RefusesATypeTheInterfaceDoesNotSee(const pType: string; pExit: Integer; const pExpected: string);
    /// <summary>A `const` parameter and a loop variable that a call gets are no results of the selection.</summary>
    /// <param name="pStatement">The statement.</param>
    /// <param name="pExpected">The call that replaces it.</param>
    [Test]
    [TestCase('a const parameter', 'Log(Text);|  Taken(Text);~', '|')]
    [TestCase('raise with an object', 'raise EAbort.Create(''x'');|  Taken;~', '|')]
    [TestCase('a loop variable', 'Log(IntToStr(I));|    Taken(I);~', '|')]
    procedure Extract_CallChangesNoFixedVariable(const pStatement, pExpected: string);
    /// <summary>`inherited` and a constructor call on the object itself mean something else in a new method.</summary>
    /// <param name="pStatement">The statement.</param>
    /// <param name="pReason">Words of the answer.</param>
    [Test]
    [TestCase('inherited', '  inherited;|calls inherited', '|')]
    [TestCase('raise', '    raise;|exception handler', '|')]
    [TestCase('a constructor', '  Create;|only a constructor can do', '|')]
    procedure Extract_RefusesCallsOfThePlace(const pStatement, pReason: string);
    /// <summary>The Result of the new function is the Result of the old one.</summary>
    [Test] procedure Extract_ResultStaysResult;
    /// <summary>A type without a name cannot be the type of a parameter.</summary>
    [Test] procedure Extract_RefusesATypeWithoutAName;
    /// <summary>What the routine declares for itself is out of reach of a new routine.</summary>
    /// <param name="pStatement">The statement.</param>
    /// <param name="pName">The name in the answer.</param>
    [Test]
    [TestCase('a constant', 'Total:= Step;|step', '|')]
    [TestCase('a nested routine', 'Inner; // call|inner', '|')]
    [TestCase('an inline variable above', 'Total:= Above;|above', '|')]
    [TestCase('an inline variable used below', 'var Below: Integer:= 5;|below', '|')]
    procedure Extract_RefusesNamesOfTheRoutine(const pStatement, pName: string);
    /// <summary>An inline variable of the selection alone goes along with its own declaration.</summary>
    [Test] procedure Extract_InlineVariableGoesAlong;
    /// <summary>A class method gives a class method, a static one a static one.</summary>
    /// <param name="pStatement">The statement.</param>
    /// <param name="pHeading">The declaration of the new method.</param>
    [Test]
    [TestCase('of a class', 'Total:= 1;|class procedure Taken;~', '|')]
    [TestCase('a static one', 'Total:= 2;|class procedure Taken; static;~', '|')]
    [TestCase('of a record', 'Total:= 3;|class procedure Taken; static;~', '|')]
    procedure Extract_ClassMethodStaysOne(const pStatement, pHeading: string);
    /// <summary>The new method stands below the types of the class.</summary>
    [Test] procedure Extract_DeclaresBelowTheTypesOfTheClass;
    /// <summary>`overload` goes in front of `inline` and after `reintroduce`.</summary>
    /// <param name="pName">The method.</param>
    /// <param name="pHeading">Its heading afterwards.</param>
    [Test]
    [TestCase('inline', 'Calls.TCalls.Quick|function Quick(A: Integer): Integer; overload; inline;', '|')]
    [TestCase('reintroduce', 'Calls.TCalls.Again|function Again(A: Integer): Integer; reintroduce; overload; virtual;', '|')]
    procedure Overload_StandsInFront(const pName, pHeading: string);
    /// <summary>A routine that hides one of a used unit gets no `overload`: the compiler would then look at both.</summary>
    /// <param name="pUses">The uses clause.</param>
    /// <param name="pExit">The exit code.</param>
    /// <param name="pExpected">The reason, or a part of the result.</param>
    [Test]
    [TestCase('a used unit has the name too', 'uses Shared;|2|a routine of that name too', '|')]
    [TestCase('no used unit has it', '|0|procedure Trimmed(A: Integer); overload;', '|')]
    procedure Overload_RefusesTheNameOfAUsedUnit(const pUses: string; pExit: Integer; const pExpected: string);
    /// <summary>The members of a scoped enum are written with its name.</summary>
    [Test] procedure EnumHelper_QualifiesScopedMembers;
    /// <summary>The bodies of a helper for an enum of the implementation section stand below it.</summary>
    [Test] procedure EnumHelper_OfTheImplementationStandsBelow;
    /// <summary>`Controls` and `Vcl.Controls` are one unit: no second entry.</summary>
    [Test] procedure MoveMember_KnowsTheUnitScope;
    /// <summary>A routine whose text depends on a symbol of its unit, or on its object files, stays.</summary>
    /// <param name="pName">The routine.</param>
    [Test]
    [TestCase('a conditional', 'Origin.Depends')]
    [TestCase('an object file', 'Origin.Linked')]
    procedure MoveMember_RefusesTextOfTheUnitAlone(const pName: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Preprocess.Types,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v311refact';
  EXIT_REFUSED = 2;
  UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED'; { the rename proof without a compiler, for files of a test folder }
  LINE_BREAK = #13#10;
  EXTRACT_SOURCE = 'unit Cuts;~interface~type~  TCuts = class~  private~    FFirst: Integer;~  private type~    PMark = ^Integer;~  private~    FMark: PMark;~  public~' +
    '    procedure Mark;~    class procedure Plain;~    class procedure Fixed; static;~    function Give: Integer;~    procedure Many;~    procedure Pair;~  end;~' +
    '  TRec = record~    class procedure Fixed; static;~  end;~var~  Total: Integer;~implementation~' +
    'procedure TCuts.Mark;~var~  P: PMark;~begin~  P:= FMark;~  FMark:= P;~end;~' +
    'class procedure TCuts.Plain;~begin~  Total:= 1;~end;~class procedure TCuts.Fixed;~begin~  Total:= 2;~end;~' +
    'function TCuts.Give: Integer;~begin~  Result:= Total + 40;~  Total:= Result;~end;~' +
    'procedure TCuts.Many;~const~  Step = 3;~  procedure Inner;~  begin~    Total:= 9;~  end;~begin~  var Above: Integer;~  Above:= 4;~  Total:= Step;~  Inner; // call~  Total:= Above;~' +
    '  var Below: Integer:= 5;~  Total:= Below;~  if Total > 1 then~  begin~    var Own: Integer:= 6;~    Total:= Own + 7;~  end;~end;~' +
    'procedure TCuts.Pair;~var~  Two: array [0..1] of Integer;~begin~  Two[0]:= Total;~  Total:= Two[0] + 8;~end;~' +
    'class procedure TRec.Fixed;~begin~  Total:= 3;~end;~end.~';

procedure TDLV311StressTest.Setup;
begin
  FFile:= '';
  FWork:= TDLWorkDir.New(AREA);
  FUngated:= GetEnvironmentVariable(UNGATED);
  SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLV311StressTest.TearDown;
begin
  SetEnvironmentVariable(UNGATED, if FUngated = '' then nil else PChar(FUngated));
  TDLWorkDir.Drop(FWork);
end;

{ Writes a unit; the last one written is the one Apply looks at. }
procedure TDLV311StressTest.Put(const pName, pSource: string);
begin
  FFile:= TPath.Combine(FWork, pName + '.pas');
  FBefore:= pSource.Replace('~', LINE_BREAK);
  TFile.WriteAllText(FFile, FBefore, TEncoding.ASCII);
end;

procedure TDLV311StressTest.Apply(const pArgs: array of string; pExitCode: Integer; const pExpected: string);
begin
  var Args: TArray<string>:= nil;
  for var Arg: string in pArgs do Args:= Args + [Arg];
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  var After: string:= TFile.ReadAllText(FFile);
  Assert.AreEqual(pExitCode, Run.ExitCode, Run.Both);
  if pExitCode = 0 then Assert.Contains(After, pExpected.Replace('~', LINE_BREAK))
  else
  begin
    Assert.AreEqual(FBefore, After, 'a refused run writes nothing');
    Assert.Contains(Run.Both, pExpected);
  end;
end;

procedure TDLV311StressTest.ApplyIndexed(const pArgs: array of string; pExitCode: Integer; const pExpected: string);
begin
  var Db: string:= TPath.Combine(FWork, 's.sqlite');
  var Run: TDLRunResult:= TDLEngine.Run(['index', FWork, '--db', Db], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Args: TArray<string>:= nil;
  for var Arg: string in pArgs do Args:= Args + [Arg];
  Apply(Args + ['--db', Db, '--apply'], pExitCode, pExpected);
end;

procedure TDLV311StressTest.Extract(const pFrom, pTo: string; pExitCode: Integer; const pExpected: string);

  function LineOf(const pText: string): string;
  begin
    Assert.IsTrue(FBefore.Contains(pText), 'the fixture has no ' + pText);
    Result:= IntToStr(Length(Copy(FBefore, 1, Pos(pText, FBefore)).Split([LINE_BREAK])));
  end;

begin
  if FFile = '' then Put('Cuts', EXTRACT_SOURCE);
  Apply(['extract-method', '--in', FFile, '--from-line', LineOf(pFrom), '--to-line', LineOf(pTo), '--name', 'Taken', '--apply', '--no-compile-gate'], pExitCode, pExpected);
end;

procedure TDLV311StressTest.Rename_LeavesTheNameAboveTheDeclaration;
begin
  Put('Above', 'unit Above;~interface~procedure Go;~implementation~procedure Go;~var~  S: string;~begin~  S:= ''ab'';~  Delete(S, 1, 1);~end;~' +
    'procedure Delete(var S: string; A, B: Integer);~begin~  S:= '''';~end;~procedure Late;~var~  S: string;~begin~  Delete(S, 1, 1);~end;~end.~');
  ApplyIndexed(['rename', '--kind', 'symbol', '--name', 'Above.Delete', '--to', 'Remove'], 0,
    '  S:= ''ab'';~  Delete(S, 1, 1);~end;~procedure Remove(var S: string; A, B: Integer);~begin~  S:= '''';~end;~procedure Late;~var~  S: string;~begin~  Remove(S, 1, 1);~');
end;

procedure TDLV311StressTest.Rename_TakesTheRepublishedPropertyAlong(const pName: string);
begin
  Put('Props', 'unit Props;~interface~type~  TFirst = class~  private~    FLevel: Integer;~  protected~    property Level: Integer read FLevel write FLevel;~  end;~' +
    '  TMiddle = class(TFirst)~  end;~  TSecond = class(TMiddle)~  published~    property Level;~  end;~implementation~end.~');
  ApplyIndexed(['rename', '--kind', 'symbol', '--name', pName, '--to', 'Height'], 0,
    '    property Height: Integer read FLevel write FLevel;~  end;~  TMiddle = class(TFirst)~  end;~  TSecond = class(TMiddle)~  published~    property Height;~');
end;

procedure TDLV311StressTest.Rename_RefusesARepublishedLibraryProperty;
begin
  Put('Libs', 'unit Libs;~interface~uses Vcl.Controls;~type~  TMine = class(TCustomControl)~  published~    property Color;~  end;~implementation~end.~');
  ApplyIndexed(['rename', '--kind', 'symbol', '--name', 'Libs.TMine.Color', '--to', 'Tint'], EXIT_REFUSED, 'republishes a property');
end;

procedure TDLV311StressTest.Rename_RefusesANameOfAnObjectFile(const pLink: string; pExit: Integer);
begin
  Put('Links', 'unit Links;~interface~implementation~' + pLink + '~procedure memset; cdecl; external ''msvcrt.dll'' name ''memset'';~end.~');
  ApplyIndexed(['rename', '--kind', 'symbol', '--name', 'Links.memset', '--to', 'Fill'], pExit, if pExit = 0 then 'procedure Fill; cdecl;' else 'object files');
end;

procedure TDLV311StressTest.RenameLocal_TakesEveryConditionalBranch;
begin
  Put('Branch', 'unit Branch;~interface~implementation~procedure Go;~var~  Sign: Integer;~begin~  {$IFDEF ONE}~  try~    Sign:= 1;~  except~  end;~  {$ELSE}~' +
    '  Sign:= 2; // Sign~  {$ENDIF}~end;~end.~');
  Apply(['rename', '--kind', 'param', '--in', FFile, '--line', '6', '--col', '3', '--to', 'Mark', '--apply'], 0,
    '  Mark: Integer;~begin~  {$IFDEF ONE}~  try~    Mark:= 1;~  except~  end;~  {$ELSE}~  Mark:= 2; // Sign~');
end;

procedure TDLV311StressTest.Extract_RefusesTheBeginOfTheBlock;
begin
  Put('Starts', 'unit Starts;~interface~implementation~procedure Go;~begin~  Beep;~  Beep;~end;~procedure Beep;~begin~end;~end.~');
  Apply(['extract-method', '--in', FFile, '--from-line', '5', '--to-line', '6', '--name', 'Taken', '--apply', '--no-compile-gate'], EXIT_REFUSED, 'whole statements');
end;

procedure TDLV311StressTest.Extract_RefusesHalfOfAConditional;
begin
  Put('Halves', 'unit Halves;~interface~implementation~procedure Go;~begin~  Beep;~  {$IFDEF ONE}~  Beep;~  {$ENDIF}~  Beep;~end;~end.~');
  Apply(['extract-method', '--in', FFile, '--from-line', '6', '--to-line', '8', '--name', 'Taken', '--apply', '--no-compile-gate'], EXIT_REFUSED, 'conditional');
end;

procedure TDLV311StressTest.Extract_RefusesAfterALintLeftPreprocessingOn;
begin
  TAstParseCache.SetPreprocess(True, Default(TDefineProfile));  { what an in-process lint leaves behind }
  Extract_RefusesTheInsideOfAConditional;
end;

procedure TDLV311StressTest.Extract_RefusesTheInsideOfAConditional;
begin
  Put('Within', 'unit Within;~interface~implementation~procedure Go;~begin~  {$IFDEF ONE}~  Beep(1);~  {$ELSE}~  Beep(2);~  {$ENDIF}~  {$IFDEF TWO}~  Beep(3);~  {$ENDIF}~  Beep(4);~end;~end.~');
  Extract('Beep(3)', 'Beep(3)', EXIT_REFUSED, 'inside a conditional');
  Extract('Beep(4)', 'Beep(4)', 0, 'procedure Taken;');
end;

procedure TDLV311StressTest.Extract_RefusesATypeTheInterfaceDoesNotSee(const pType: string; pExit: Integer; const pExpected: string);
begin
  Put('Walker', 'unit Walker;~interface~type~  TWalker = class~  end;~implementation~end.~');
  Put('Shown', 'unit Shown;~interface~type~  TShown = class~  end;~implementation~end.~');
  Put('Heads', ('unit Heads;~interface~uses Shown;~type~  TOuter = class~  end;~  THeads = class~    procedure Go;~  end;~implementation~uses Walker;~type~  TInner = class~  end;~' +
    'procedure THeads.Go;~var~  Item: @;~begin~  Item:= @.Create;~  Item.Free;~end;~end.~').Replace('@', pType));
  ApplyIndexed(['extract-method', '--in', FFile, '--from-line', '20', '--to-line', '20', '--name', 'Taken', '--no-compile-gate'], pExit, pExpected);
end;
procedure TDLV311StressTest.Extract_CallChangesNoFixedVariable(const pStatement, pExpected: string);
begin
  Put('Fixed', 'unit Fixed;~interface~implementation~uses System.SysUtils;~procedure Log(const S: string);~begin~end;~procedure Go(const Text: string);~var~  I: Integer;~begin~  Log(Text);~' +
    '  Log(Text + ''2'');~  for I:= 1 to 3 do~  begin~    Log(IntToStr(I));~    Log(IntToStr(I + 1));~  end;~  raise EAbort.Create(''x'');~end;~end.~');
  Extract(pStatement, pStatement, 0, pExpected);
end;

procedure TDLV311StressTest.Extract_RefusesCallsOfThePlace(const pStatement, pReason: string);
begin
  Put('Ctors', 'unit Ctors;~interface~type~  TCtors = class~  private~    FLevel: Integer;~  public~    constructor Create; overload;~    constructor Create(Level: Integer); overload;~    destructor Destroy; override;~' +
    '  end;~implementation~constructor TCtors.Create;~begin~  FLevel:= 1;~end;~constructor TCtors.Create(Level: Integer);~begin~  Create;~  FLevel:= Level;~end;~' +
    'destructor TCtors.Destroy;~begin~  try~    FLevel:= 0;~  except~    FLevel:= 1;~    raise;~  end;~  inherited;~end;~end.~');
  Extract(pStatement, pStatement, EXIT_REFUSED, pReason);
end;

procedure TDLV311StressTest.Extract_ResultStaysResult;
begin
  Extract('Result:= Total + 40;', 'Result:= Total + 40;', 0, 'function TCuts.Taken: Integer;~begin~  Result:= Total + 40;~end;~');
end;

procedure TDLV311StressTest.Extract_RefusesATypeWithoutAName;
begin
  Extract('Total:= Two[0] + 8;', 'Total:= Two[0] + 8;', EXIT_REFUSED, 'has no name');
end;

procedure TDLV311StressTest.Extract_RefusesNamesOfTheRoutine(const pStatement, pName: string);
begin
  Extract(pStatement, pStatement, EXIT_REFUSED, '"' + pName + '"');
end;

procedure TDLV311StressTest.Extract_InlineVariableGoesAlong;
begin
  Extract('var Own: Integer:= 6;', 'Total:= Own + 7;', 0, 'procedure TCuts.Taken;~begin~    var Own: Integer:= 6;~    Total:= Own + 7;~end;~');
end;

procedure TDLV311StressTest.Extract_ClassMethodStaysOne(const pStatement, pHeading: string);
begin
  Extract(pStatement, pStatement, 0, '    ' + pHeading);
  Assert.Contains(TFile.ReadAllText(FFile), LINE_BREAK + 'class procedure T');
end;

procedure TDLV311StressTest.Extract_DeclaresBelowTheTypesOfTheClass;
begin
  Extract('FMark:= P;', 'FMark:= P;', 0, '    FMark: PMark;~    procedure Taken(P: PMark);~');
end;

procedure TDLV311StressTest.Overload_StandsInFront(const pName, pHeading: string);
begin
  Put('Calls', 'unit Calls;~interface~type~  TBase = class~    function Again: Integer; virtual;~  end;~  TCalls = class(TBase)~  public~    function Quick(A: Integer): Integer; inline;~' +
    '    function Again(A: Integer): Integer; reintroduce; virtual;~  end;~implementation~function TBase.Again: Integer;~begin~  Result:= 0;~end;~' +
    'function TCalls.Quick(A: Integer): Integer;~begin~  Result:= A;~end;~function TCalls.Again(A: Integer): Integer;~begin~  Result:= A;~end;~end.~');
  ApplyIndexed(['create-overload', '--name', pName, '--signature', 'A, B: Integer', '--body-args', 'A', '--no-compile-gate'], 0, '    ' + pHeading + '~');
end;

procedure TDLV311StressTest.Overload_RefusesTheNameOfAUsedUnit(const pUses: string; pExit: Integer; const pExpected: string);
begin
  Put('Shared', 'unit Shared;~interface~procedure Trimmed(A: Integer); overload;~implementation~procedure Trimmed(A: Integer);~begin~end;~end.~');
  Put('Hiding', 'unit Hiding;~interface~@~procedure Trimmed(A: Integer);~implementation~procedure Trimmed(A: Integer);~begin~end;~end.~'.Replace('@', pUses));
  ApplyIndexed(['create-overload', '--name', 'Hiding.Trimmed', '--signature', 'A, B: Integer', '--body-args', 'A', '--no-compile-gate'], pExit, pExpected);
end;

procedure TDLV311StressTest.EnumHelper_QualifiesScopedMembers;
begin
  Put('Scoped', 'unit Scoped;~interface~{$SCOPEDENUMS ON}~type~  TStyle = (Any, Block);~implementation~end.~');
  ApplyIndexed(['create-enum-helper', '--qname', 'Scoped.TStyle', '--no-compile-gate'], 0, '    Ord(TStyle.Any): Result := TStyle.Any;~');
end;

procedure TDLV311StressTest.EnumHelper_OfTheImplementationStandsBelow;
begin
  Put('Inside', 'unit Inside;~interface~procedure Go;~implementation~type~  TKind = (kiOne, kiTwo);~const~  LIMIT = 2;~procedure Go;~begin~end;~end.~');
  ApplyIndexed(['create-enum-helper', '--qname', 'Inside.TKind', '--no-compile-gate'], 0, '  LIMIT = 2;~~{ TKindHelper }~');
  Assert.Contains(TFile.ReadAllText(FFile), 'implementation' + LINE_BREAK + LINE_BREAK + 'uses System.TypInfo;');
end;

procedure TDLV311StressTest.MoveMember_KnowsTheUnitScope;
begin
  Put('Origin', 'unit Origin;~interface~uses Vcl.Controls;~procedure Show(C: TControl);~implementation~procedure Show(C: TControl);~begin~  C.Hide;~end;~end.~');
  Put('Goal', 'unit Goal;~interface~uses Controls;~procedure Other;~implementation~procedure Other;~begin~end;~end.~');
  ApplyIndexed(['move-member', '--name', 'Origin.Show', '--to-unit', 'Goal', '--no-compile-gate'], 0, 'uses Controls;~');
  Assert.IsFalse(TFile.ReadAllText(FFile).Contains('Vcl.Controls'), 'a second entry of one unit');
end;

procedure TDLV311StressTest.MoveMember_RefusesTextOfTheUnitAlone(const pName: string);
begin
  Put('Goal', 'unit Goal;~interface~procedure Other;~implementation~procedure Other;~begin~end;~end.~');
  Put('Origin', 'unit Origin;~interface~{$DEFINE OWN}~{$L x.obj}~procedure Depends;~procedure Linked; cdecl; external;~implementation~' +
    'procedure Depends;~begin~  {$IFDEF OWN}~  Halt;~  {$ENDIF}~end;~end.~');
  ApplyIndexed(['move-member', '--name', pName, '--to-unit', 'Goal', '--no-compile-gate'], EXIT_REFUSED, 'cannot move');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311StressTest);

end.
