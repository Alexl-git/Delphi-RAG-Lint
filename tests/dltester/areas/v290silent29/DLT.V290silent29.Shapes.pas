unit DLT.V290silent29.Shapes;

/// <summary>2.9: shapes that seven built-in rules did not see: a constructor that is not the first statement of its try, a while
/// loop up to List.Count, a Pos result compared with -1 through a local, a bit mask with a named constant, a 32-bit cast around a
/// NativeInt difference, a 32-bit variable read as an address, and an array bound that is a constant or has digit
/// separators.</summary>
/// <remarks>Each case is a source and the lines the rule must report; '-' stands for none. Category v290silent29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test.</summary>
  [TestFixture]
  [Category('v290silent29')]
  TDLTV290SilentTest = class
  strict private
    FWork: string;
    function LintedLines(const pBody, pRule: string): string;
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>create-inside-try: the object is created below another statement of the try and nothing sets the variable before.</summary>
    /// <param name="pText">The routine, ~ for a line break; line 1 of it is line 5 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('SecondStatement', 'procedure P;~var L: TStringList;~begin~  try~    Beep;~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|10', '|')]
    [TestCase('SecondObject', 'procedure P;~var A, B: TStringList;~begin~  A := nil;~  try~    A := TStringList.Create;~    B := TStringList.Create;~  finally~    B.Free;~    FreeAndNil(A);~  end;~end;|11', '|')]
    [TestCase('NilBefore', 'procedure P;~var L: TStringList;~begin~  L := nil;~  try~    Beep;~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('NilInTry', 'procedure P;~var L: TStringList;~begin~  try~    L := nil;~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('FlagTold', 'procedure P;~var L: TStringList; Made: Boolean;~begin~  Made := False;~  try~    Beep;~    L := TStringList.Create;~    Made := True;~  finally~    if Made then L.Free;~  end;~end;|-', '|')]
    [TestCase('Parameter', 'procedure P(var L: TStringList);~begin~  try~    Beep;~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('Captured', 'procedure P;~var L: TStringList; Show: TProc;~begin~  try~    Beep;~    L := TStringList.Create;~    Show := procedure begin L.Clear; end;~    Show();~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('OtherFreed', 'procedure P(A: TObject);~var L: TStringList;~begin~  try~    Beep;~    L := TStringList.Create;~    A := L;~  finally~    A.Free;~  end;~end;|-', '|')]
    [TestCase('OuterLocal', 'procedure P;~var L: TStringList;~  procedure Q;~  begin~    try~      Beep;~      L := TStringList.Create;~    finally~      L.Free;~    end;~  end;~begin~  L := nil;~  Q;~end;|-', '|')]
    procedure CreateBelowOtherStatement(const pText, pLines: string);
    /// <summary>loop-off-by-one: a while loop from 0 up to and including the count, that reads the item.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Count', 'procedure P(L: TStringList);~var I: Integer;~begin~  I := 0;~  while I <= L.Count do~  begin~    Writeln(L[I]);~    Inc(I);~  end;~end;|9', '|')]
    [TestCase('ItemsAndFlag', 'procedure P(L: TList; Go: Boolean);~var I: Integer;~begin~  I := 0;~  while Go and (I <= L.Count) do~  begin~    if L.Items[I] = nil then Break;~    I := I + 1;~  end;~end;|9', '|')]
    [TestCase('ArrayLength', 'procedure P(const A: TArray<Integer>);~var I: Integer;~begin~  I := 0;~  while I <= Length(A) do~  begin~    Writeln(A[I]);~    Inc(I);~  end;~end;|9', '|')]
    [TestCase('Right', 'procedure P(L: TStringList);~var I: Integer;~begin~  I := 0;~  while I < L.Count do~  begin~    Writeln(L[I]);~    Inc(I);~  end;~end;|-', '|')]
    [TestCase('FromOne', 'procedure P(L: TStringList);~var I: Integer;~begin~  I := 1;~  while I <= L.Count do~  begin~    Writeln(L[I - 1]);~    Inc(I);~  end;~end;|-', '|')]
    [TestCase('OneBasedItems', 'procedure P(L: OleVariant);~var I: Integer;~begin~  I := 1;~  while I <= L.Count do~  begin~    Writeln(L.Items[I]);~    Inc(I);~  end;~end;|-', '|')]
    [TestCase('LeavesInTime', 'procedure P(L: TStringList);~var I: Integer;~begin~  I := 0;~  while I <= L.Count do~  begin~    if I = L.Count then Break;~    Writeln(L[I]);~    Inc(I);~  end;~end;|-', '|')]
    [TestCase('StringPositions', 'procedure P(const S: string);~var I: Integer;~begin~  I := 0;~  while I <= Length(S) do~  begin~    Inc(I);~    Writeln(S[I]);~  end;~end;|-', '|')]
    procedure WhileUpToCount(const pText, pLines: string);
    /// <summary>string-index-base: a local that holds nothing but the result of Pos is compared with -1.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('ThroughLocal', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Result := P <> -1;~end;|9', '|')]
    [TestCase('Greater', 'procedure Q(const S: string);~var P: Integer;~begin~  P := Pos(''@'', S);~  if P > -1 then Writeln(Copy(S, P, 1));~end;|9', '|')]
    [TestCase('Zero', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Result := P <> 0;~end;|-', '|')]
    [TestCase('IndexOf', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := S.IndexOf(''@'');~  Result := P <> -1;~end;|-', '|')]
    [TestCase('StartValue', 'function F(const S: string; B: Boolean): Boolean;~var P: Integer;~begin~  P := -1;~  if B then P := Pos(''@'', S);~  Result := P <> -1;~end;|-', '|')]
    [TestCase('Lowered', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Dec(P);~  Result := P <> -1;~end;|-', '|')]
    [TestCase('ByReference', 'procedure Find(var P: Integer);~begin~  P := -1;~end;~function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Find(P);~  Result := P <> -1;~end;|-', '|')]
    [TestCase('OwnPos', 'function Pos(const A, B: string): Integer;~begin~  Result := B.IndexOf(A);~end;~function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Result := P <> -1;~end;|-', '|')]
    [TestCase('ZeroOrMore', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Result := P >= 0;~end;|9', '|')]
    [TestCase('BelowZero', 'function F(const S: string): Boolean;~var P: Integer;~begin~  P := Pos(''@'', S);~  Result := P < 0;~end;|9', '|')]
    [TestCase('CallZeroOrMore', 'function F(const S: string): Boolean;~begin~  Result := (Pos(''@'', S) >= 0) or (AnsiPos(''#'', S) < 0);~end;|7 7', '|')]
    [TestCase('CallMinusOneOnce', 'function F(const S: string): Boolean;~begin~  Result := Pos(''@'', S) > -1;~end;|7', '|')]
    [TestCase('CallRight', 'function F(const S: string): Boolean;~begin~  Result := (Pos(''@'', S) > 0) or (Pos(''#'', S) <= 0) or (S.IndexOf(''a'') >= 0);~end;|-', '|')]
    procedure PosThroughLocal(const pText, pLines: string);
    /// <summary>bad-bit-mask: the mask or the compared value is a named constant of the unit.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('OrNotZero', 'const LOCKED = 4;~function F(A: Integer): Boolean;~begin~  Result := (A or LOCKED) <> 0;~end;|8', '|')]
    [TestCase('AndOther', 'const LOCKED = 4; OPENED = 8;~function F(A: Integer): Boolean;~begin~  Result := (A and LOCKED) = OPENED;~end;|8', '|')]
    [TestCase('AndNotZero', 'const LOCKED = 4;~function F(A: Integer): Boolean;~begin~  Result := (A and LOCKED) <> 0;~end;|-', '|')]
    [TestCase('AndSame', 'const LOCKED = 4;~function F(A: Integer): Boolean;~begin~  Result := (A and LOCKED) = LOCKED;~end;|-', '|')]
    [TestCase('OrSame', 'const LOCKED = 4; ALL_BITS = 12;~function F(A: Integer): Boolean;~begin~  Result := (A or LOCKED) = ALL_BITS;~end;|-', '|')]
    [TestCase('ZeroMask', 'const NOTHING = 0;~function F(A: Integer): Boolean;~begin~  Result := (A or NOTHING) <> 0;~end;|-', '|')]
    [TestCase('ShadowedName', 'const LOCKED = 4;~function F(A, LOCKED: Integer): Boolean;~begin~  Result := (A or LOCKED) <> 0;~end;|-', '|')]
    procedure NamedMask(const pText, pLines: string);
    /// <summary>nativeint-truncation: the 32-bit cast stands around a sum or a difference of NativeInt values.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Difference', 'function F(AEnd, AStart: NativeInt): Integer;~begin~  Result := Integer(AEnd - AStart);~end;|7', '|')]
    [TestCase('Plain', 'function F(AEnd: NativeInt): Integer;~begin~  Result := Integer(AEnd);~end;|7', '|')]
    [TestCase('Sum', 'function F(P: Pointer): Integer;~begin~  Result := Integer(NativeInt(P) + 4);~end;|7', '|')]
    [TestCase('AddressDistance', 'function F(P, S: PChar): Integer;~begin~  Result := Integer(NativeUInt(P) - NativeUInt(S)) div 2;~end;|-', '|')]
    [TestCase('AddressDistanceAndMore', 'function F(P, S: PChar): Integer;~begin~  Result := Integer(NativeUInt(P) + SizeOf(Pointer) - NativeUInt(S));~end;|-', '|')]
    [TestCase('Int32', 'function F(AEnd, AStart: Integer): Integer;~begin~  Result := Integer(AEnd - AStart);~end;|-', '|')]
    [TestCase('Masked', 'function F(AEnd: NativeInt): Integer;~begin~  Result := Integer(AEnd and $FFFF);~end;|-', '|')]
    procedure NativeDifference(const pText, pLines: string);
    /// <summary>win64-pointer-cast: a 32-bit variable is cast to a pointer and read through.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Read', 'function F(N: Integer): Byte;~begin~  Result := PByte(N)^;~end;|7', '|')]
    [TestCase('Member', 'procedure Q(N: Integer);~begin~  TObject(N).Free;~end;|7', '|')]
    [TestCase('OncePerVariable', 'procedure Q(N, M: Integer);~begin~  PByte(N)^ := 1;~  PByte(N)^ := PByte(M)^;~end;~procedure R(N: Integer);~begin~  PByte(N)^ := 2;~end;|7 8 12', '|')]
    [TestCase('Stored', 'procedure Q(L: TStringList; N: Integer);~begin~  L.AddObject(''a'', TObject(N));~end;|-', '|')]
    [TestCase('Native', 'function F(N: NativeInt): Byte;~begin~  Result := PByte(N)^;~end;|-', '|')]
    [TestCase('Pointer', 'function F(N: Pointer): Byte;~begin~  Result := PByte(N)^;~end;|-', '|')]
    procedure NumberAsAddress(const pText, pLines: string);
    /// <summary>large-stack-local: a bound may be a constant of the unit, a sum of constants, or have digit separators.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Constant', 'const SIZE = 1999999;~procedure P;~var B: array[0..SIZE] of Byte;~begin~  B[0] := 1;~end;|7', '|')]
    [TestCase('ConstantMinusOne', 'const SIZE = 64 * 1024 * 2;~procedure P;~var B: array[0..SIZE - 1] of Byte;~begin~  B[0] := 1;~end;|7', '|')]
    [TestCase('Separators', 'procedure P;~var B: array[0..1_999_999] of Byte;~begin~  B[0] := 1;~end;|6', '|')]
    [TestCase('Literal', 'procedure P;~var B: array[0..1999999] of Byte;~begin~  B[0] := 1;~end;|6', '|')]
    [TestCase('SmallConstant', 'const SIZE = 255;~procedure P;~var B: array[0..SIZE] of Byte;~begin~  B[0] := 1;~end;|-', '|')]
    [TestCase('TwoValues', 'const SIZE = 1999999;~procedure P;~const SIZE = 15;~var B: array[0..SIZE] of Byte;~begin~  B[0] := 1;~end;|-', '|')]
    [TestCase('NamesItself', 'const SIZE = SIZE;~procedure P;~var B: array[0..SIZE] of Byte;~begin~  B[0] := 1;~end;|-', '|')]
    procedure StackBound(const pText, pLines: string);
    /// <summary>large-stack-local: the size of an element is what SizeOf says on Win64; one element above the limit of
    /// 65536 bytes is reported, one below is not.</summary>
    [Test] procedure StackElementSizes;
    /// <summary>create-inside-try, constructor first in the try: silent when the variable is nil there, because it was set to nil
    /// (also inline, or above an enclosing if or try) or because an anonymous method captures it.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Plain', 'procedure P;~var L: TStringList;~begin~  try~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|9', '|')]
    [TestCase('InlineNil', 'procedure P;~begin~  var L: TStringList := nil;~  try~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('NilAboveTry', 'procedure P;~var L: TStringList;~begin~  L := nil;~  try~    try~      L := TStringList.Create;~    finally~      L.Free;~    end;~  except~  end;~end;|-', '|')]
    [TestCase('NilAboveIf', 'procedure P(B: Boolean);~var L: TStringList;~begin~  L := nil;~  if B then~  begin~    try~      L := TStringList.Create;~    finally~      L.Free;~    end;~  end;~end;|-', '|')]
    [TestCase('NilAboveLoop', 'procedure P(N: Integer);~var L: TStringList;~begin~  L := nil;~  while N > 0 do~  begin~    try~      L := TStringList.Create;~    finally~      L.Free;~    end;~  end;~end;|12', '|')]
    [TestCase('SetAgain', 'procedure P(X: TStringList);~var L: TStringList;~begin~  L := nil;~  L := X;~  try~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;|11', '|')]
    [TestCase('Captured', 'procedure P;~var L: TStringList; Q: TProc;~begin~  try~    L := TStringList.Create;~    Q := procedure begin L.Clear; end;~    Q();~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('CapturedDestroy', 'procedure P;~var L: TStringList; Q: TProc;~begin~  try~    L := TStringList.Create;~    Q := procedure begin L.Clear; end;~    Q();~  finally~    L.Destroy;~  end;~end;|9', '|')]
    [TestCase('OtherCaptured', 'procedure P(X: TStringList);~var L: TStringList; Q: TProc;~begin~  try~    L := TStringList.Create;~    Q := procedure begin X.Clear; end;~    Q();~  finally~    L.Free;~  end;~end;|9', '|')]
    [TestCase('OwnOfTheMethod', 'procedure P;~var Q: TProc;~begin~  Q := procedure~    var L: TStringList;~    begin~      try~        L := TStringList.Create;~      finally~        L.Free;~      end;~    end;~  Q();~end;|12', '|')]
    procedure CreateFirstInTry(const pText, pLines: string);
    /// <summary>Shapes of six more rules: commented-out if and for, inline variables, inherited and Exit inside an if.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('CommentedIf', 'commented-out-code|procedure P(A: Integer);~begin~  // if A > 1 then Beep;~  // if (A = 2) then~  // if A = 3 then begin~  Beep;~end;|7 8 9', '|')]
    [TestCase('CommentedFor', 'commented-out-code|procedure P(L: TStringList);~begin~  // for I := 0 to L.Count - 1 do~  // for var S in L do Writeln(S);~  Beep;~end;|7 8', '|')]
    [TestCase('CommentedProse', 'commented-out-code|procedure P;~begin~  // if the list is empty then nothing happens;~  // if needed then~  // for each item in the list do the same~  // for example: see above~  // if this was set, then we are done;~  Beep;~end;|-', '|')]
    [TestCase('CommentedBehindCode', 'commented-out-code|procedure P(L: TStringList);~begin~  for var S in L do begin~    Beep;~  end; // for S in L do~  Beep; { if L.Count = 0 then Beep; }~end;|-', '|')]
    [TestCase('ContinueArm', 'redundant-continue-exit|procedure P(N: Integer);~begin~  while N > 0 do~  begin~    Dec(N);~    if N = 3 then Continue~    else if N = 4 then begin Continue; end~    else Beep;~  end;~end;|-', '|')]
    [TestCase('ExitBeforeOtherBuild', 'redundant-continue-exit|procedure P(B: Boolean);~begin~  if B then~  begin~    Beep;~    Exit;~  end;~  {$IFDEF OTHER_BUILD}~  Beep;~  {$ENDIF}~end;|-', '|')]
    [TestCase('ExitInLastIf', 'redundant-continue-exit|procedure P(B: Boolean);~begin~  Beep;~  if B then~  begin~    Beep;~    Exit;~  end;~end;|11', '|')]
    [TestCase('ExitInBothBranches', 'redundant-continue-exit|procedure P(B: Boolean);~begin~  if B then~  begin~    Beep;~    Exit;~  end~  else~  begin~    Writeln;~    Exit;~  end;~end;|10 15', '|')]
    [TestCase('ContinueInLastIf', 'redundant-continue-exit|procedure P(N: Integer);~begin~  while N > 0 do~  begin~    Dec(N);~    if N = 3 then~    begin~      Beep;~      Continue;~    end;~  end;~end;|13', '|')]
    [TestCase('ExitBeforeMore', 'redundant-continue-exit|procedure P(B: Boolean);~begin~  if B then~  begin~    Beep;~    Exit;~  end;~  Beep;~end;|-', '|')]
    [TestCase('ExitInLoopOfLastIf', 'redundant-continue-exit|procedure P(N: Integer);~begin~  while N > 0 do~  begin~    Dec(N);~    if N = 3 then Exit;~  end;~end;|-', '|')]
    [TestCase('InheritedInIf', 'inherited-without-ancestor|type~  TA = class(TObject)~    procedure Work(B: Boolean);~  end;~procedure TA.Work(B: Boolean);~begin~  if B then~  begin~    inherited;~  end;~end;|13', '|')]
    [TestCase('InheritedOfAncestor', 'inherited-without-ancestor|type~  TA = class(TObject)~    procedure Work; virtual;~  end;~  TB = class(TA)~    procedure Work(B: Boolean);~  end;~procedure TA.Work;~begin~end;~procedure TB.Work(B: Boolean);~begin~  if B then inherited;~end;|-', '|')]
    [TestCase('CtorAssigned', 'constructor-call-on-instance|procedure P(F: IInterface; K: TClass; X: TMakerFactory);~var L: TStringList; M: TObject;~begin~  L := TStringList.Create;~  M := L.Create;~  M := K.Create;~  M := X.Create;~end;|9', '|')]
    [TestCase('InlineUnsorted', 'stringlist-unsorted|procedure P;~var I: Integer;~begin~  var L := TStringList.Create;~  try~    L.Find(''a'', I);~  finally~    L.Free;~  end;~end;~procedure Q;~begin~  var L := TStringList.Create;~  try~    L.Sorted := True;~  finally~    L.Free;~  end;~end;|10', '|')]
    procedure OtherRules(const pRule, pText, pLines: string);
    /// <summary>too-many-locals counts inline variables too, a name that several blocks declare once.</summary>
    [Test] procedure InlineVariablesAreLocals;
    /// <summary>A rule that is switched off stays off for the new shapes too.</summary>
    [Test] procedure SwitchedOffStaysOff;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: create-inside-try
// positive-control: loop-off-by-one
// positive-control: string-index-base
// positive-control: bad-bit-mask
// positive-control: nativeint-truncation
// positive-control: win64-pointer-cast
// positive-control: large-stack-local
const
  HEAD = 'unit U;~interface~uses System.SysUtils, System.Classes;~implementation~';
  NO_LINES = '-';
  RULE_CREATE = 'create-inside-try';
  LATE_CREATE = 'procedure P;~var L: TStringList;~begin~  try~    Beep;~    L := TStringList.Create;~  finally~    L.Free;~  end;~end;';

procedure TDLTV290SilentTest.Setup;
begin
  FWork:= TDLWorkDir.New('v290silent29');
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), '{}', TEncoding.ASCII);
end;

procedure TDLTV290SilentTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV290SilentTest.LintedLines(const pBody, pRule: string): string;
begin
  var Source: string:= TPath.Combine(FWork, 'U.pas');
  TFile.WriteAllText(Source, (HEAD + pBody + '~end.~').Replace('~', #13#10), TEncoding.ASCII);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint', Source, '--library-db', 'none', '--json', '--config',
    TPath.Combine(FWork, 'lint.json'), '--enable', pRule, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Lines:= Lines + [Item.StartLine.ToString];
  Result:= if Lines = nil then NO_LINES else string.Join(' ', Lines);
end;

procedure TDLTV290SilentTest.CreateBelowOtherStatement(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, RULE_CREATE));
end;

procedure TDLTV290SilentTest.WhileUpToCount(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'loop-off-by-one'));
end;

procedure TDLTV290SilentTest.PosThroughLocal(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'string-index-base'));
end;

procedure TDLTV290SilentTest.NamedMask(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'bad-bit-mask'));
end;

procedure TDLTV290SilentTest.NativeDifference(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'nativeint-truncation'));
end;

procedure TDLTV290SilentTest.NumberAsAddress(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'win64-pointer-cast'));
end;

procedure TDLTV290SilentTest.StackBound(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, 'large-stack-local'));
end;

procedure TDLTV290SilentTest.StackElementSizes;
type
  TElement = record
    Name: string;
    Size: Integer;
  end;
const
  LIMIT = 65536;
  LINES_BEFORE = 4;     { of HEAD }
  LINES_PER_TYPE = 4;
  ELEMENTS: array[0..23] of TElement = (
    (Name: 'Byte'; Size: SizeOf(Byte)), (Name: 'AnsiChar'; Size: SizeOf(AnsiChar)), (Name: 'Char'; Size: SizeOf(Char)),
    (Name: 'Word'; Size: SizeOf(Word)), (Name: 'WordBool'; Size: SizeOf(WordBool)), (Name: 'Integer'; Size: SizeOf(Integer)),
    (Name: 'Single'; Size: SizeOf(Single)), (Name: 'LongBool'; Size: SizeOf(LongBool)), (Name: 'UCS4Char'; Size: SizeOf(UCS4Char)),
    (Name: 'TDateTime'; Size: SizeOf(TDateTime)), (Name: 'TDate'; Size: SizeOf(TDate)), (Name: 'Int64'; Size: SizeOf(Int64)),
    (Name: 'Double'; Size: SizeOf(Double)), (Name: 'Currency'; Size: SizeOf(Currency)), (Name: 'Extended'; Size: SizeOf(Extended)),
    (Name: 'Real48'; Size: SizeOf(Real48)), (Name: 'Pointer'; Size: SizeOf(Pointer)), (Name: 'PChar'; Size: SizeOf(PChar)),
    (Name: 'string'; Size: SizeOf(string)), (Name: 'NativeInt'; Size: SizeOf(NativeInt)), (Name: 'TObject'; Size: SizeOf(TObject)),
    (Name: 'TGUID'; Size: SizeOf(TGUID)), (Name: 'Variant'; Size: SizeOf(Variant)), (Name: 'OleVariant'; Size: SizeOf(OleVariant)));
begin
  var Body: string:= '';
  var Expected: string:= '';
  for var I: Integer:= 0 to High(ELEMENTS) do
  begin
    var Fits: Integer:= LIMIT div ELEMENTS[I].Size;
    Body:= Body + Format('procedure P%d;~var Big: array[0..%d] of %s;~  Fit: array[1..%d] of %2:s;~begin Big[0] := Fit[1]; end;~', [I, Fits + 1, ELEMENTS[I].Name, Fits - 1]);
    Expected:= Expected + ' ' + (LINES_BEFORE + I * LINES_PER_TYPE + 2).ToString;
  end;
  Assert.AreEqual(Expected.Trim, LintedLines(Body, 'large-stack-local'));
end;

procedure TDLTV290SilentTest.CreateFirstInTry(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, RULE_CREATE));
end;

procedure TDLTV290SilentTest.OtherRules(const pRule, pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines(pText, pRule));
end;

procedure TDLTV290SilentTest.InlineVariablesAreLocals;
const
  LIMIT = 25;
begin
  var Many: string:= 'procedure P;~begin~';
  for var I: Integer:= 0 to LIMIT do Many:= Many + Format('  var V%d := %0:d;~', [I]);
  Assert.AreEqual('5', LintedLines(Many + 'end;', 'too-many-locals'));
  var Same: string:= 'procedure P;~begin~';
  for var I: Integer:= 0 to LIMIT do Same:= Same + '  for var K := 1 to 2 do Writeln(K);~';
  Assert.AreEqual(NO_LINES, LintedLines(Same + 'end;', 'too-many-locals'));
end;

procedure TDLTV290SilentTest.SwitchedOffStaysOff;
begin
  Assert.AreEqual('10', LintedLines(LATE_CREATE, RULE_CREATE), 'control');
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), '{"disabled": ["create-inside-try"]}', TEncoding.ASCII);
  Assert.AreEqual(NO_LINES, LintedLines(LATE_CREATE, RULE_CREATE));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290SilentTest);

end.
