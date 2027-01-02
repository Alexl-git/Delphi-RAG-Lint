unit DRagLint.Lint.QueryShapes;

{ 2.6 FPFIX26-2: the structural questions behind five .scm predicates (rules\README.md, predicate table). Each one answers
  "is this the harmless shape?" from the syntax tree of the unit, so the .scm file states the rule and this unit states
  the exemption. Kept out of DRagLint.Lint.QueryRules, which only decodes the arguments and calls in here. }

interface

uses
  System.SysUtils
  , TreeSitter
  ;

/// <summary>Whether a case statement over numbers already says what its numbers mean.</summary>
/// <param name="ACase">The `case` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <param name="AIsConstant">Answers whether a bare name is an enum value or a constant of the project; nil = never.</param>
/// <returns>True for a calendar selector whose labels are all calendar numbers (month 1..12, weekday 0..7), and for a
/// table of two or more arms that gives each single number its own project constant (`1: Result:= lvLow; 2: Result:= lvMid`).</returns>
/// <remarks>One arm that does anything else, two numbers that share a value, or a value the project does not declare (a VCL
/// colour) answers False: there the number is the only place the meaning could be written. Pure; the case's else arm is not judged.</remarks>
function CaseNamesItsNumbers(const ACase: TTSNode; const ASource: TBytes; const AIsConstant: TFunc<string, Boolean>): Boolean;

/// <summary>Whether a statement that positions a dataset (Locate, FindKey) is followed by nothing that needs the found record.</summary>
/// <param name="ACall">The positioning call or its statement node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <param name="ADataSet">The dataset identifier as written.</param>
/// <returns>True when no statement that can run after it in the same routine touches the dataset beyond EnableControls and
/// other position-free members, an identifier that starts with the dataset's name (a persistent field) or any field value.</returns>
/// <remarks>Statements after it = the later siblings at each enclosing level; the other branch of an if or case is not one,
/// and a loop counts whole. A caller that reads the record after the routine returns is not seen. Pure.</remarks>
function OnlyPutsCursorBack(const ACall: TTSNode; const ASource: TBytes; const ADataSet: string): Boolean;

/// <summary>Whether the text of a unit or its folder marks it as test code.</summary>
/// <param name="ASource">UTF-8 bytes of the unit.</param>
/// <param name="AFilePath">Full path of the unit.</param>
/// <returns>True when the unit uses DUnitX or DUnit, or lies in a folder named Test or Tests.</returns>
function IsTestCode(const ASource: TBytes; const AFilePath: string): Boolean;

/// <summary>Whether a method body belongs to a class that implements an interface, by the class's own heritage list.</summary>
/// <param name="ADef">The method's `defProc` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>True when the class is declared in this unit with a second heritage entry (only an interface can stand there).</returns>
function InInterfaceClass(const ADef: TTSNode; const ASource: TBytes): Boolean;

/// <summary>Whether the text of a node holds a conditional directive ({$IFDEF}, {$IF}, {$IFNDEF}, {$IFOPT}).</summary>
/// <param name="ANode">Any node.</param>
/// <param name="ARawSource">The bytes BEFORE the preprocessor blanked the inactive branches, same offsets as the tree.</param>
/// <returns>False too when the offsets do not fit the bytes.</returns>
function HoldsConditionalDirective(const ANode: TTSNode; const ARawSource: TBytes): Boolean;

/// <summary>Whether a bare `inherited;` stands in a routine where the bare form is the normal one.</summary>
/// <param name="ANode">The `inherited` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>True in a message method, in a parameterless constructor, and in an event handler of a form unit: a method with
/// parameters in the published part of its class, in a unit that links a .dfm.</returns>
/// <remarks>The class declaration is looked up in the same file; one matching overload is enough.</remarks>
function BareInheritedIsNormal(const ANode: TTSNode; const ASource: TBytes): Boolean;

/// <summary>Whether an appending assignment runs a number of times that the source text fixes.</summary>
/// <param name="AAssign">The assignment `X := X + Y`.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>True when every loop around it, up to the statement that starts X anew or to the routine, runs over a constant
/// array of this unit (for-in, or Low..High), over a bracket list, or between two numbers no more than 64 apart.</returns>
/// <remarks>while / repeat, an array variable, an open array parameter, a constant of another unit, or a local that hides the
/// constant answers False. Pure.</remarks>
function RunsFixedTimes(const AAssign: TTSNode; const ASource: TBytes): Boolean;

/// <summary>Whether an appending assignment stands under an `if` inside its loop: it collects the items that match.</summary>
/// <param name="AAssign">The assignment `X := X + Y`.</param>
/// <returns>True when an if / if-else lies between the assignment and the nearest loop of the same routine.</returns>
/// <remarks>Asked for test code only, where the matching items are the failed checks of a message. Pure.</remarks>
function CollectsOnlyMatches(const AAssign: TTSNode): Boolean;

/// <summary>Whether a program file is a console program by its own directive.</summary>
/// <param name="ASource">UTF-8 bytes of the program file.</param>
/// <returns>True when it has {$APPTYPE CONSOLE}: a tool or a test whose routines are the program.</returns>
function IsConsoleProgram(const ASource: TBytes): Boolean;

/// <summary>Whether the place a rule found has a known harmless form; the forms are named, one per rule that asks.</summary>
/// <param name="AShape">Name of the form, see the remarks.</param>
/// <param name="ANode">The node the form is about.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <param name="ARawSource">The bytes BEFORE the preprocessor blanked the inactive branches, same offsets as the tree.</param>
/// <param name="AOther">Text of the second capture of the predicate, '' when it has none.</param>
/// <returns>True when the form is proven; False for a form this unit does not know, so that the rule reports.</returns>
/// <remarks><list type="bullet">
/// <item>leaves-loop: ANode = a counting or for-in loop; every Delete / Remove / Add on its container is followed by a statement that leaves the loop.</item>
/// <item>explained-empty: ANode = the keyword before an empty block; a conditional directive follows it (a comment is no reason to be silent), the else keeps the next else for the outer if, or the if only clears IOResult.</item>
/// <item>restored-below: ANode = a check-switching directive; the unit switches the same check back later, or it stands between PUSHOPT and POPOPT.</item>
/// <item>aligned-row: ANode = an operation with a neutral number; the same operation with another number stands in the same routine or constant section.</item>
/// <item>proven-length: ANode = an address of the first character of AOther; the routine fixed or tested the length of AOther before.</item>
/// <item>same-test: ANode = a call; a condition around it, or a leaving test before it, makes the same call or asks Exists / Contains with the same arguments.</item>
/// <item>drains: ANode = the do of a while loop; the condition itself does the work, and the next statement is not indented under the loop.</item>
/// <item>empty-by-contract: ANode = a method with an empty body; it is virtual, or its class implements an interface.</item>
/// <item>names-itself: ANode = a string constant whose text is the end of its own name AOther, an HTTP header name or a name in the registry.</item>
/// <item>hides-nothing: ANode = a try with an empty except part; see HidesNoError.</item>
/// <item>ends-in-raise: ANode = the statements of a handler; the last one is a plain raise.</item>
/// <item>counter-step: ANode = a directive that switches range or overflow checks off; one Inc or Dec follows, then a check goes on again. Or the block of options the
/// IDE writes into a project file: OPTIMIZATION stands right above it.</item>
/// <item>short-text: ANode = a loop counter; the bound AOther is the length of a short string.</item>
/// </list>Pure; reads the syntax tree and the text of this unit only.</remarks>
function IsHarmlessShape(const AShape: string; const ANode: TTSNode; const ASource, ARawSource: TBytes; const AOther: string): Boolean;

/// <summary>Whether the protected part of a try only cleans up: Close, Free, FreeAndNil, Disconnect, CloseHandle and the like, nil or False
/// written to a variable, and an if or begin..end of them.</summary>
/// <param name="ATry">The `try` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>False for an empty part.</returns>
/// <remarks>Pure.</remarks>
function OnlyCleansUp(const ATry: TTSNode; const ASource: TBytes): Boolean;

/// <summary>Whether an empty except part hides no error (empty-except, try-except-swallowed).</summary>
/// <param name="ATry">The `try` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>True when the try only calls RaiseException, the way a thread gives its name to the debugger and nobody else takes it. True when it
/// only cleans up and stands in the except part of another try of the routine: an error of the clean-up must not take the place of the first
/// one, and the outer try is judged by itself.</returns>
/// <remarks>Does not ask whether the except part is empty. Pure.</remarks>
function HidesNoError(const ATry: TTSNode; const ASource: TBytes): Boolean;

/// <summary>The written type of the unit variable AId names (concat-in-loop).</summary>
/// <param name="AId">An identifier inside a routine.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>The type as written in a var section of the unit; '' when the unit has no such variable or when a routine around AId
/// declares the name itself.</returns>
/// <remarks>Pure.</remarks>
function UnitVarType(const AId: TTSNode; const ASource: TBytes): string;

/// <summary>Whether a written type name is a dynamic array (concat-in-loop).</summary>
/// <param name="AType">The type as written.</param>
/// <param name="AAt">A node of the unit whose type declarations are read.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <returns>True for `array of`, TArray, TBytes, the RTL names T...DynArray, and a type this unit declares as one of them.</returns>
/// <remarks>A type of another unit answers False: only the index knows it. Pure.</remarks>
function IsArrayTypeInUnit(const AType: string; const AAt: TTSNode; const ASource: TBytes): Boolean;

/// <summary>Whether `A := A + X + ..` adds an array, which makes A an array whatever its own declaration says (concat-in-loop).</summary>
/// <param name="AAssign">The `assignment` node.</param>
/// <param name="ASource">UTF-8 bytes the tree was parsed from.</param>
/// <param name="ATypeOf">The written type of an identifier, '' when unknown.</param>
/// <returns>True when one operand after the first is a variable of an array type or a call of a routine that this unit declares
/// with an array result; every declaration of that name must have one.</returns>
/// <remarks>Pure.</remarks>
function AddsAnArray(const AAssign: TTSNode; const ASource: TBytes; const ATypeOf: TFunc<TTSNode, string>): Boolean;

/// <summary>Whether the unit is written in the Delphi 13 way: `not in`, `is not` or an if expression after `:=` stands in it.</summary>
/// <param name="ASource">The bytes of the unit, as the parse cache holds them; not changed while a check runs.</param>
/// <returns>True when one of them stands outside comments. A unit without them may have to compile with an older Delphi.</returns>
/// <remarks>The answer for the last unit asked for is kept (2.16), because a rule asks once per place it finds. Any thread may ask.</remarks>
function UsesDelphi13Operators(const ASource: TBytes): Boolean;

implementation
uses
  System.StrUtils
  , System.Math
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , DRagLint.Lint.DeclBody { WithoutComments }
  ;

const
  NODE_DEF    = 'defProc';
  NODE_DECL   = 'declProc';
  NODE_ARM    = 'caseCase';
  NODE_DOT    = 'exprDot';
  NODE_IDENT  = 'identifier';
  NODE_FOREACH= 'foreach';
  FIELD_NAME  = 'name';
  LAST_MONTH  = 12;
  LAST_WEEKDAY= 7;
  { members of a dataset that neither read nor change the record the cursor stands on, or that move the cursor anyway }
  QUIET_MEMBERS: array[0..13] of string = ('enablecontrols', 'disablecontrols', 'controlsdisabled', 'active', 'isempty',
    'recordcount', 'first', 'last', 'locate', 'findkey', 'open', 'close', 'refresh', 'free');
  MIN_FIELD_PREFIX = 3; { a dataset named Q says nothing about an identifier Qty }

function TextOf(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  var First: Integer:= Integer(ANode.StartByte);
  var Count: Integer:= Integer(ANode.EndByte) - First;
  if (Count <= 0) or (First + Count > Length(ASource)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASource, First, Count);
end;

{ the name after the last dot, type arguments cut }
function LeafOf(const AText: string): string;
begin
  var Bare: string:= TRegEx.Replace(AText, '<[^>]*>|\s', '');
  Result:= Copy(Bare, LastDelimiter('.', Bare) + 1, MaxInt);
end;

function RoutineOf(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> NODE_DEF) do Result:= Result.Parent;
end;

{ ---- case ---- }

{ The numbers of one arm's label; a range gives its two ends. False when a label is not a plain number. }
function LabelNumbers(const AArm: TTSNode; const ASource: TBytes; out ANumbers: TArray<Integer>): Boolean;
begin
  ANumbers:= nil;
  var Lbl: TTSNode:= AArm.ChildByField('label');
  if Lbl.IsNull then Exit(False);
  for var Part: string in TextOf(Lbl, ASource).Replace(':', '').Replace('..', ',').Split([',']) do
  begin
    var Num: Integer;
    if not TryStrToInt(Trim(Part), Num) then Exit(False);
    ANumbers:= ANumbers + [Num];
  end;
  Result:= Length(ANumbers) > 0;
end;

function IsCalendarCase(const ASelector: TTSNode; const AArms: TArray<TTSNode>; const ASource: TBytes): Boolean;
begin
  var Sel: TTSNode:= if ASelector.NodeType = 'exprCall' then ASelector.ChildByField('entity') else ASelector;
  var Name: string:= LeafOf(TextOf(Sel, ASource));
  var Hi: Integer;
  if TRegEx.IsMatch(Name, 'month(no|num|number|of|oftheyear)?$', [roIgnoreCase]) then Hi:= LAST_MONTH
  else if TRegEx.IsMatch(Name, '(dayof(the)?week|weekday)$', [roIgnoreCase]) then Hi:= LAST_WEEKDAY
  else Exit(False);
  var Lo: Integer:= if Hi = LAST_MONTH then 1 else 0;
  for var Arm: TTSNode in AArms do
  begin
    var Numbers: TArray<Integer>;
    if not LabelNumbers(Arm, ASource, Numbers) then Exit(False);
    for var Num: Integer in Numbers do
      if (Num < Lo) or (Num > Hi) then Exit(False);
  end;
  Result:= Length(AArms) > 0;
end;

{ The one assignment an arm consists of, with or without begin..end; a null node when the arm does anything else. }
function OnlyAssignment(const AArm: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var Holder: TTSNode:= AArm;
  if (AArm.NamedChildCount > 0) and (AArm.NamedChild(AArm.NamedChildCount - 1).NodeType = 'block') then
    Holder:= AArm.NamedChild(AArm.NamedChildCount - 1);
  for var I: Integer:= 0 to Holder.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= Holder.NamedChild(I);
    if MatchStr(Kid.NodeType, ['caseLabel', 'kBegin', 'kEnd', 'comment']) then Continue;
    if (Kid.NodeType <> 'assignment') or not Result.IsNull then Exit(Default(TTSNode));
    Result:= Kid;
  end;
end;

function IsNamingTable(const AArms: TArray<TTSNode>; const ASource: TBytes; const AIsConstant: TFunc<string, Boolean>): Boolean;
const
  MIN_ARMS = 2;
begin
  Result:= False;
  if (Length(AArms) < MIN_ARMS) or not Assigned(AIsConstant) then Exit;
  var Target: string:= '';
  var Seen: TList<string>:= TList<string>.Create;
  try
    for var Arm: TTSNode in AArms do
    begin
      var Numbers: TArray<Integer>;
      if not LabelNumbers(Arm, ASource, Numbers) or (Length(Numbers) <> 1) then Exit;
      var Assign: TTSNode:= OnlyAssignment(Arm);
      if Assign.IsNull then Exit;
      var Lhs: string:= LowerCase(Trim(TextOf(Assign.ChildByField('lhs'), ASource)));
      var Rhs: TTSNode:= Assign.ChildByField('rhs');
      if Rhs.IsNull or (Rhs.NodeType <> NODE_IDENT) or ((Target <> '') and (Lhs <> Target)) then Exit;
      var Name: string:= TextOf(Rhs, ASource);
      if Seen.Contains(LowerCase(Name)) or not AIsConstant(Name) then Exit;
      Seen.Add(LowerCase(Name));
      Target:= Lhs;
    end;
    Result:= True;
  finally
    Seen.Free;
  end;
end;

function CaseNamesItsNumbers(const ACase: TTSNode; const ASource: TBytes; const AIsConstant: TFunc<string, Boolean>): Boolean;
begin
  var Arms: TArray<TTSNode>:= nil;
  var Selector: TTSNode:= Default(TTSNode);
  for var I: Integer:= 0 to ACase.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= ACase.NamedChild(I);
    if Kid.NodeType = NODE_ARM then Arms:= Arms + [Kid]
    else if Selector.IsNull and not MatchStr(Kid.NodeType, ['kCase', 'comment']) then Selector:= Kid;
  end;
  if Selector.IsNull then Exit(False);
  Result:= IsCalendarCase(Selector, Arms, ASource) or IsNamingTable(Arms, ASource, AIsConstant);
end;

{ ---- dataset position ---- }

{ ANode uses the record: the dataset itself beyond a quiet member, a persistent field of it, or a field value. ASkip (the
  positioning call) is not looked into. }
function UsesRecord(const ANode, ASkip: TTSNode; const ASource: TBytes; const ADataSet: string): Boolean;
begin
  if ANode.IsNull or ((ANode.StartByte = ASkip.StartByte) and (ANode.EndByte = ASkip.EndByte)) then Exit(False);
  if ANode.NodeType = NODE_IDENT then
  begin
    var Name: string:= TextOf(ANode, ASource);
    Exit(SameText(Name, ADataSet) or ((Length(ADataSet) >= MIN_FIELD_PREFIX) and StartsText(ADataSet, Name)));
  end;
  if ANode.NodeType = NODE_DOT then
  begin
    var Member: string:= LowerCase(TextOf(ANode.ChildByField('rhs'), ASource));
    if SameText(TextOf(ANode.ChildByField('lhs'), ASource), ADataSet) and MatchStr(Member, QUIET_MEMBERS) then Exit(False);
    if TRegEx.IsMatch(Member, '^(as(string|widestring|ansistring|integer|largeint|float|currency|bcd|boolean|datetime|variant|bytes|guid|single|extended)|value|displaytext)$') then Exit(True);
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if UsesRecord(ANode.NamedChild(I), ASkip, ASource, ADataSet) then Exit(True);
  Result:= False;
end;

function OnlyPutsCursorBack(const ACall: TTSNode; const ASource: TBytes; const ADataSet: string): Boolean;
begin
  var Cur: TTSNode:= ACall;
  while (not Cur.IsNull) and (Cur.NodeType <> 'statement') do Cur:= Cur.Parent;
  if Cur.IsNull then Exit(False);
  var Skip: TTSNode:= Cur;
  var Up: TTSNode:= Cur.Parent;
  while (not Up.IsNull) and not MatchStr(Up.NodeType, [NODE_DEF, 'lambda']) do
  begin
    if MatchStr(Up.NodeType, ['for', 'foreach', 'while', 'repeat']) then
    begin
      if UsesRecord(Up, Skip, ASource, ADataSet) then Exit(False);
    end
    else if not MatchStr(Up.NodeType, ['if', 'ifElse', 'case', NODE_ARM]) then
      for var I: Integer:= 0 to Up.NamedChildCount - 1 do
        if (Up.NamedChild(I).StartByte >= Cur.EndByte) and UsesRecord(Up.NamedChild(I), Skip, ASource, ADataSet) then Exit(False);
    Cur:= Up;
    Up:= Up.Parent;
  end;
  Result:= True;
end;

{ ---- declarations of the enclosing class ---- }

function IsTestCode(const ASource: TBytes; const AFilePath: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AFilePath, '[\\/]tests?[\\/]', [roIgnoreCase])
    or TRegEx.IsMatch(TEncoding.UTF8.GetString(ASource), '\bDUnitX\.\w+\s*[,;]|(\buses\b|,)\s*TestFramework\s*[,;]', [roIgnoreCase]);
end;

{ Every node of kind AKind at or below ANode; routine bodies are not entered. }
procedure Collect(const ANode: TTSNode; const AKind: string; AInto: TList<TTSNode>);
begin
  if ANode.NodeType = AKind then AInto.Add(ANode);
  if ANode.NodeType = NODE_DEF then Exit;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Collect(ANode.NamedChild(I), AKind, AInto);
end;

{ The class body that declares the method ADef implements; a null node for a plain routine or a class of another file.
  A forward declaration (TFoo = class;) has a body node too, so the longest one of that name wins. }
function ClassBodyOf(const ADef: TTSNode; const ASource: TBytes): TTSNode;
begin
  Result:= Default(TTSNode);
  var Qual: string:= TRegEx.Replace(TextOf(ADef.ChildByField('header').ChildByField(FIELD_NAME), ASource), '<[^>]*>|\s', '');
  var Dot: Integer:= LastDelimiter('.', Qual);
  if Dot = 0 then Exit;
  var ClassNm: string:= LeafOf(Copy(Qual, 1, Dot - 1));
  var Root: TTSNode:= ADef;
  while not Root.Parent.IsNull do Root:= Root.Parent;
  var Types: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    Collect(Root, 'declClass', Types);
    for var Body: TTSNode in Types do
    begin
      var Decl: TTSNode:= Body.Parent;
      while (not Decl.IsNull) and (Decl.NodeType <> 'declType') do Decl:= Decl.Parent;
      if (not Decl.IsNull) and SameText(LeafOf(TextOf(Decl.ChildByField(FIELD_NAME), ASource)), ClassNm)
        and (Result.IsNull or (Body.EndByte - Body.StartByte > Result.EndByte - Result.StartByte)) then Result:= Body;
    end;
  finally
    Types.Free;
  end;
end;

function InInterfaceClass(const ADef: TTSNode; const ASource: TBytes): Boolean;
const
  MIN_HERITAGE = 2; { the class it descends from, then interfaces }
begin
  Result:= False;
  if ADef.IsNull then Exit;
  var Body: TTSNode:= ClassBodyOf(ADef, ASource);
  if Body.IsNull then Exit;
  var Count: Integer:= 0;
  for var I: Integer:= 0 to Body.NamedChildCount - 1 do
    if Body.NamedChild(I).NodeType = 'typeref' then Inc(Count);
  Result:= Count >= MIN_HERITAGE;
end;

function HoldsConditionalDirective(const ANode: TTSNode; const ARawSource: TBytes): Boolean;
begin
  Result:= TRegEx.IsMatch(TextOf(ANode, ARawSource), '(\{|\(\*)\$IF', [roIgnoreCase]);
end;

function BareInheritedIsNormal(const ANode: TTSNode; const ASource: TBytes): Boolean;

  function HasKid(const AParent: TTSNode; const AKind: string): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to AParent.NamedChildCount - 1 do
      if AParent.NamedChild(I).NodeType = AKind then Exit(True);
  end;

  function IsMessageMethod(const ADecl: TTSNode): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
      if (ADecl.NamedChild(I).NodeType = 'procAttribute') and HasKid(ADecl.NamedChild(I), 'kMessage') then Exit(True);
  end;

begin
  Result:= False;
  var Def: TTSNode:= RoutineOf(ANode);
  if Def.IsNull then Exit;
  var Header: TTSNode:= Def.ChildByField('header');
  if HasKid(Header, 'kConstructor') and not HasKid(Header, 'declArgs') then Exit(True);
  var Body: TTSNode:= ClassBodyOf(Def, ASource);
  if Body.IsNull then Exit;
  var Method: string:= LeafOf(TextOf(Header.ChildByField(FIELD_NAME), ASource));
  var IsFormUnit: Boolean:= TRegEx.IsMatch(TEncoding.UTF8.GetString(ASource), '\{\$R(ESOURCE)?\s+\*\.dfm', [roIgnoreCase]);
  var Decls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    Collect(Body, NODE_DECL, Decls);
    for var Decl: TTSNode in Decls do
    begin
      if not SameText(TextOf(Decl.ChildByField(FIELD_NAME), ASource), Method) then Continue;
      if IsMessageMethod(Decl) then Exit(True);
      var Section: TTSNode:= Decl.Parent;
      if IsFormUnit and HasKid(Decl, 'declArgs') and ((Section.NodeType = 'declClass') or HasKid(Section, 'kPublished')) then Exit(True);
    end;
  finally
    Decls.Free;
  end;
end;

{ ---- concat-in-loop, dpr-declares-routine (2.7 FPHARV27-A) ---- }

{ True when AName, read at ANode, is an array constant of this unit: declared `const X: array.. = (..)`, and no variable or
  parameter of an enclosing routine has the same name. }
function IsArrayConst(const ANode: TTSNode; const ASource: TBytes; const AName: string): Boolean;
const
  ANY_TYPE = '^type';           { the word 'type' stands before the text, so an untyped inline variable counts too }
  ARRAY_TYPE = '^type\s+array\b';

  function Declares(const ADecl: TTSNode): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
    begin
      var Kid: TTSNode:= ADecl.NamedChild(I);
      if Kid.NodeType = 'type' then Exit;
      if (Kid.NodeType = NODE_IDENT) and SameText(TextOf(Kid, ASource), AName) then Exit(True);
    end;
  end;

  function AnyDeclares(const ARoot: TTSNode; const AKinds: array of string; const ATypePattern: string): Boolean;
  begin
    Result:= False;
    var TypeText: TRegEx:= TRegEx.Create(ATypePattern, [roIgnoreCase]);
    var Found: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      for var Kind: string in AKinds do
        for var I: Integer:= 0 to ARoot.NamedChildCount - 1 do Collect(ARoot.NamedChild(I), Kind, Found); { a child: Collect does not enter a routine }
      for var Decl: TTSNode in Found do
        if Declares(Decl) and TypeText.IsMatch('type ' + TextOf(Decl.ChildByField('type'), ASource)) then Exit(True);
    finally
      Found.Free;
    end;
  end;

begin
  var Root: TTSNode:= ANode;
  var Routine: TTSNode:= RoutineOf(ANode);
  while not Routine.IsNull do
  begin
    if AnyDeclares(Routine, ['declVar', 'declArg', 'varDef', 'varAssignDef'], ANY_TYPE) then Exit(False);
    if AnyDeclares(Routine, ['declConst'], ANY_TYPE) then Exit(AnyDeclares(Routine, ['declConst'], ARRAY_TYPE));
    Routine:= RoutineOf(Routine);
  end;
  while not Root.Parent.IsNull do Root:= Root.Parent;
  Result:= AnyDeclares(Root, ['declConst'], ARRAY_TYPE);
end;

{ True when the header of ALoop (a for or foreach node) fixes how often it runs. }
function LoopIsFixed(const ALoop: TTSNode; const ASource: TBytes): Boolean;
const
  MAX_SPAN = 64; { a number range up to this is a handful of digits or columns, not data }
begin
  if ALoop.NodeType = NODE_FOREACH then
  begin
    var Items: TTSNode:= ALoop.ChildByField('iterable');
    if Items.IsNull then Exit(False);
    if Items.NodeType = NODE_IDENT then Exit(IsArrayConst(ALoop, ASource, TextOf(Items, ASource)));
    Exit((Items.NodeType <> 'exprBinary') and TextOf(Items, ASource).StartsWith('['));
  end;
  var Ends: TArray<string>:= [Trim(TextOf(ALoop.ChildByField('start').ChildByField('rhs'), ASource)), Trim(TextOf(ALoop.ChildByField('end'), ASource))];
  var First: Integer;
  var Last: Integer;
  if TryStrToInt(Ends[0], First) and TryStrToInt(Ends[1], Last) then Exit(Abs(Int64(Last) - First) <= MAX_SPAN);
  var FirstCall: TMatch:= TRegEx.Match(Ends[0], '^(?:low|high)\s*\(\s*(\w+)\s*\)$', [roIgnoreCase]);
  var LastCall: TMatch:= TRegEx.Match(Ends[1], '^(?:low|high)\s*\(\s*(\w+)\s*\)$', [roIgnoreCase]);
  Result:= FirstCall.Success and LastCall.Success and SameText(FirstCall.Groups[1].Value, LastCall.Groups[1].Value)
    and IsArrayConst(ALoop, ASource, FirstCall.Groups[1].Value);
end;

{ True when a statement of AList before AStmt gives AName a new value that does not read the old one. }
function StartsAnew(const AList, AStmt: TTSNode; const ASource: TBytes; const AName: string): Boolean;
begin
  Result:= False;
  var Fresh: TRegEx:= TRegEx.Create('^\s*(?:var\s+' + TRegEx.Escape(AName) + '\b|' + TRegEx.Escape(AName) + '\s*:=)(?!.*\b' + TRegEx.Escape(AName) + '\b)',
    [roIgnoreCase, roSingleLine]);
  for var I: Integer:= 0 to AList.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= AList.NamedChild(I);
    if Kid.StartByte >= AStmt.StartByte then Exit;
    if Fresh.IsMatch(TextOf(Kid, ASource)) then Exit(True);
  end;
end;

function RunsFixedTimes(const AAssign: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False; { no loop seen yet }
  var Name: string:= TextOf(AAssign.ChildByField('lhs'), ASource);
  var Cur: TTSNode:= AAssign;
  while not Cur.Parent.IsNull do
  begin
    var Up: TTSNode:= Cur.Parent;
    if MatchStr(Up.NodeType, ['while', 'repeat', 'lambda']) then Exit(False);
    if Up.NodeType = NODE_DEF then Exit;
    if MatchStr(Up.NodeType, ['for', NODE_FOREACH]) then
    begin
      if not LoopIsFixed(Up, ASource) then Exit(False);
      Result:= True;
    end
    else if Result and MatchStr(Up.NodeType, ['block', 'statements']) and StartsAnew(Up, Cur, ASource, Name) then Exit;
    Cur:= Up;
  end;
end;

function CollectsOnlyMatches(const AAssign: TTSNode): Boolean;
begin
  Result:= False;
  var Up: TTSNode:= AAssign.Parent;
  while (not Up.IsNull) and not MatchStr(Up.NodeType, ['for', NODE_FOREACH, 'while', 'repeat', 'lambda', NODE_DEF]) do
  begin
    if MatchStr(Up.NodeType, ['if', 'ifElse']) then Exit(True);
    Up:= Up.Parent;
  end;
end;

{ Every node of kind AKind below ANode, routines included. }
procedure CollectAll(const ANode: TTSNode; const AKind: string; AInto: TList<TTSNode>);
begin
  ANode.AddNamedOfType(AKind, AInto);
end;

function TopOf(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while not Result.Parent.IsNull do Result:= Result.Parent;
end;

function UnitVarType(const AId: TTSNode; const ASource: TBytes): string;

  function Search(const ANode: TTSNode; const AName: string): string;
  begin
    Result:= '';
    if MatchStr(ANode.NodeType, [NODE_DEF, NODE_DECL, 'declType']) then Exit;
    if ANode.NodeType = 'declVar' then
    begin
      var Written: TTSNode:= ANode.ChildByField('type');
      if Written.IsNull then Exit;
      for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      begin
        var Kid: TTSNode:= ANode.NamedChild(I);
        if (Kid.NodeType = NODE_IDENT) and (Kid.StartByte < Written.StartByte) and SameText(TextOf(Kid, ASource), AName) then
          Exit(Trim(TextOf(Written, ASource)));
      end;
      Exit;
    end;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      Result:= Search(ANode.NamedChild(I), AName);
      if Result <> '' then Exit;
    end;
  end;

begin
  Result:= '';
  var Name: string:= TextOf(AId, ASource);
  if (Name = '') or SameText(Name, 'Result') then Exit;
  var OwnName: TRegEx:= TRegEx.Create('\b' + TRegEx.Escape(Name) + '\s*(?:,[\w\s,]*)?:(?!=)|\bvar\s+' + TRegEx.Escape(Name) + '\b', [roIgnoreCase]);
  var Routine: TTSNode:= RoutineOf(AId);
  while not Routine.IsNull do
  begin
    if OwnName.IsMatch(TextOf(Routine, ASource)) then Exit;
    Routine:= RoutineOf(Routine);
  end;
  Result:= Search(TopOf(AId), Name);
end;

function IsArrayTypeInUnit(const AType: string; const AAt: TTSNode; const ASource: TBytes): Boolean;
const
  MAX_HOPS = 8;
  ARRAY_NAME = '^(?:array\s*of\b|(?:\w+\.)*(?:TArray\s*<|TBytes$|T\w*DynArray$))';
begin
  Result:= False;
  var Cur: string:= Trim(AType);
  var ArrayName: TRegEx:= TRegEx.Create(ARRAY_NAME, [roIgnoreCase]);
  var OneName: TRegEx:= TRegEx.Create('^[\w.]+$');
  var Types: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    for var Hop: Integer:= 0 to MAX_HOPS do
    begin
      if ArrayName.IsMatch(Cur) then Exit(True);
      if not OneName.IsMatch(Cur) then Exit;
      if Hop = 0 then CollectAll(TopOf(AAt), 'declType', Types);
      var Next: string:= '';
      for var Decl: TTSNode in Types do
        if SameText(TextOf(Decl.ChildByField(FIELD_NAME), ASource), LeafOf(Cur)) then Next:= Trim(TextOf(Decl.ChildByField('type'), ASource));
      if Next = '' then Exit;
      Cur:= Next;
    end;
  finally
    Types.Free;
  end;
end;

{ True when the unit declares a routine AName and every declaration of that name has an array result. }
function GivesAnArray(const AName: string; const AAt: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False;
  var Heads: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CollectAll(TopOf(AAt), NODE_DECL, Heads);
    for var Head: TTSNode in Heads do
      if SameText(LeafOf(TextOf(Head.ChildByField(FIELD_NAME), ASource)), AName) then
      begin
        Result:= IsArrayTypeInUnit(TextOf(Head.ChildByField('type'), ASource), AAt, ASource);
        if not Result then Exit;
      end;
  finally
    Heads.Free;
  end;
end;

function AddsAnArray(const AAssign: TTSNode; const ASource: TBytes; const ATypeOf: TFunc<TTSNode, string>): Boolean;

  function IsArray(const AOperand: TTSNode): Boolean;
  begin
    var Name: TTSNode:= if AOperand.NodeType = 'exprCall' then AOperand.ChildByField('entity') else AOperand;
    if Name.IsNull then Exit(False);
    if (Name.NodeType = NODE_DOT) and SameText(TextOf(Name.ChildByField('lhs'), ASource), 'Self') then Name:= Name.ChildByField('rhs');
    if Name.IsNull or (Name.NodeType <> NODE_IDENT) then Exit(False);
    var Written: string:= if AOperand.NodeType = 'exprCall' then '' else ATypeOf(Name);
    Result:= if Written <> '' then IsArrayTypeInUnit(Written, AOperand, ASource) else GivesAnArray(TextOf(Name, ASource), AOperand, ASource);
  end;

begin
  Result:= False;
  var Sum: TTSNode:= AAssign.ChildByField('rhs');
  while (not Sum.IsNull) and (Sum.NodeType = 'exprBinary') do
  begin
    if IsArray(Sum.ChildByField('rhs')) then Exit(True);
    Sum:= Sum.ChildByField('lhs');
  end;
end;

function IsConsoleProgram(const ASource: TBytes): Boolean;
begin
  Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(ASource), '\{\$APPTYPE\s+CONSOLE\s*\}', [roIgnoreCase]);
end;

{ ---- the named forms (2.8 PREC28-A) ---- }

const
  LOOP_NODES: array[0..3] of string = ('for', NODE_FOREACH, 'while', 'repeat');

{ The text of ASource from AFirst up to AEnd (exclusive). }
function Slice(const ASource: TBytes; AFirst, AEnd: Integer): string;
begin
  AEnd:= Min(AEnd, Length(ASource));
  Result:= if AEnd > AFirst then TEncoding.UTF8.GetString(ASource, AFirst, AEnd - AFirst) else '';
end;

function Squeezed(const AText: string): string;
begin
  Result:= LowerCase(TRegEx.Replace(AText, '\s', ''));
end;

{ A statement that ends the loop or the routine whatever happens; ABreak = it only ends the nearest loop. }
function LeavesHere(const AStatement: TTSNode; const ASource: TBytes; out ABreak: Boolean): Boolean;
begin
  var Txt: string:= TextOf(AStatement, ASource);
  ABreak:= TRegEx.IsMatch(Txt, '^(System\s*\.\s*)?break\s*;?$', [roIgnoreCase]);
  Result:= ABreak or TRegEx.IsMatch(Txt, '^((System\s*\.\s*)?exit\b|abort\s*;?$|raise\b)', [roIgnoreCase]);
end;

{ The control flow leaves ALoop after AFrom without another pass. }
function LeavesLoopAfter(const AFrom, ALoop: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False;
  var Cur: TTSNode:= AFrom;
  while (not Cur.Parent.IsNull) and (Cur.StartByte > ALoop.StartByte) do
  begin
    var Up: TTSNode:= Cur.Parent;
    if not MatchStr(Up.NodeType, ['if', 'ifElse', 'case', NODE_ARM]) then
      for var I: Integer:= 0 to Up.NamedChildCount - 1 do
      begin
        var Kid: TTSNode:= Up.NamedChild(I);
        var IsBreak: Boolean;
        if (Kid.StartByte < Cur.EndByte) or not LeavesHere(Kid, ASource, IsBreak) then Continue;
        if not IsBreak then Exit(True);
        while (not Up.IsNull) and not MatchStr(Up.NodeType, LOOP_NODES) do Up:= Up.Parent;
        if Up.IsNull or (Up.StartByte <= ALoop.StartByte) then Exit(True);
        Break; { an inner loop ends here: go on behind it }
      end;
    Cur:= Up;
  end;
end;

{ The calls of a container method that change what the loop walks over. }
function MutationsLeaveLoop(const ALoop: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False;
  var Head: TMatch:= TRegEx.Match(TextOf(ALoop, ASource), '^for\s+(?:var\s+)?\w+[^;]*?\s(?:in\s+(\w+)\s+do|to\s+(\w+)\s*\.\s*Count)\b', [roIgnoreCase]);
  if not Head.Success then Exit;
  var IsForIn: Boolean:= Head.Groups[1].Value <> '';
  var Name: string:= if IsForIn then Head.Groups[1].Value else Head.Groups[Head.Groups.Count - 1].Value;
  var Mutates: TRegEx:= TRegEx.Create('^' + TRegEx.Escape(Name) + '\s*\.\s*('
    + (if IsForIn then 'Add|Insert|Delete|Remove|Clear|Extract|Pack|AddRange|DeleteRange|Exchange' else 'Delete|Remove') + ')$', [roIgnoreCase]);
  var Calls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    Collect(ALoop, 'exprCall', Calls);
    for var Call: TTSNode in Calls do
    begin
      if not Mutates.IsMatch(TextOf(Call.ChildByField('entity'), ASource)) then Continue;
      if not LeavesLoopAfter(Call, ALoop, ASource) then Exit(False);
      Result:= True;
    end;
  finally
    Calls.Free;
  end;
end;

function IsExplainedEmpty(const AKeyword: TTSNode; const ARawSource: TBytes): Boolean;
const
  LOOK_AHEAD = 400;
begin
  { only a conditional directive: a plain comment silences nothing, a wanted empty block has a dl:ok marker with its reason }
  Result:= TRegEx.IsMatch(Slice(ARawSource, Integer(AKeyword.EndByte), Integer(AKeyword.EndByte) + LOOK_AHEAD), '^\s*(begin\b\s*)?(\{|\(\*)\$IF', [roIgnoreCase]);
  { else directly before the else of the outer if: without it that one would belong to the inner if }
  if not Result then
    Result:= (AKeyword.NodeType = 'kElse') and
      TRegEx.IsMatch(Slice(ARawSource, Integer(AKeyword.EndByte), Integer(AKeyword.EndByte) + LOOK_AHEAD), '^\s*else\b', [roIgnoreCase]);
  { if IOResult <> 0 then ; -- the call clears the pending I/O error, which is all it is for. on EAbort do ; -- the silent exception }
  if not Result then
    Result:= TRegEx.IsMatch(Slice(ARawSource, Max(0, Integer(AKeyword.StartByte) - LOOK_AHEAD), Integer(AKeyword.StartByte)),
      '\bif\s*\(?\s*IOResult\s*(<>|=)\s*0\s*\)?\s*$|\bon\s+(\w+\s*:\s*)?((System\.)?SysUtils\.)?EAbort\s*$', [roIgnoreCase]);
end;

function IsRestoredBelow(const ADirective: TTSNode; const ASource, ARawSource: TBytes): Boolean;
const
  SHORT_NAMES: array[0..2] of string = ('R', 'Q', 'J');
  LONG_NAMES : array[0..2] of string = ('RANGECHECKS', 'OVERFLOWCHECKS', 'WRITEABLECONST');
begin
  var Name: string:= TRegEx.Match(TextOf(ADirective, ASource), '^\W*([A-Za-z]*)').Groups[1].Value;
  var Idx: Integer:= Max(IndexText(Name, SHORT_NAMES), IndexText(Name, LONG_NAMES));
  if Idx < 0 then Exit(False);
  { between PUSHOPT and POPOPT every switch comes back by itself }
  var Pushed: Boolean:= TRegEx.IsMatch(Slice(ARawSource, 0, Integer(ADirective.StartByte)), '\{\$PUSHOPT\s*\}(?!.*\{\$POPOPT\s*\})', [roIgnoreCase, roSingleLine]);
  if Pushed and TRegEx.IsMatch(Slice(ARawSource, Integer(ADirective.EndByte), Length(ARawSource)), '\{\$POPOPT\s*\}', [roIgnoreCase]) then Exit(True);
  var IsConst: Boolean:= SHORT_NAMES[Idx] = 'J';
  Result:= TRegEx.IsMatch(Slice(ARawSource, Integer(ADirective.EndByte), Length(ARawSource)), '\{\$(' + SHORT_NAMES[Idx] + (if IsConst then '-' else '\+')
    + '|' + LONG_NAMES[Idx] + '\s+' + (if IsConst then 'OFF' else 'ON') + ')\s*\}', [roIgnoreCase]);
end;

// {$Q-} Inc(FVersion) {$Q+}: a counter that may wrap, the code says why the check is off. And the options in the order of the IDE.
function IsCounterStep(const ADirective: TTSNode; const ARawSource: TBytes): Boolean;
const
  AHEAD  = 400;
  BEFORE = 60;
  STEP   = '^\s*(\{\$[RQ]-\}\s*)?(Inc|Dec)\s*\((\([^()]*\)|[^();])*\)\s*;?\s*(\{\$IFDEF[^}]*\}\s*)?\{\$([RQ]\+|(RANGECHECKS|OVERFLOWCHECKS)\s+ON)';
  OPTIONS= '\{\$OPTIMIZATION\s+\w+\}\s*$';
begin
  var First: Integer:= Integer(ADirective.StartByte);
  var Last: Integer:= Integer(ADirective.EndByte);
  Result:= TRegEx.IsMatch(Slice(ARawSource, Last, Min(Last + AHEAD, Length(ARawSource))), STEP, [roIgnoreCase])
    or TRegEx.IsMatch(Slice(ARawSource, Max(0, First - BEFORE), First), OPTIONS, [roIgnoreCase]);
end;

{ X + 0 beside X + 4, or as an argument beside X + Width: the neutral number keeps the row readable. 1 shl 0 is the first bit of a mask, FIRST + 0 in a
  constant the first of a numbered list (8 * 1 in one a written-out sum), Patch shl 0 beside Minor shl 12 the lowest part of a
  number put together, (V shr 0) and $FF or (V and $3F) shr 0 its lowest one, V3 := Seed + 0 beside V2 := Seed + PRIME a start value. }
function IsAlignedRow(const AOperation: TTSNode; const ASource: TBytes): Boolean;
const
  MASK_AHEAD = 20;
begin
  var Left: string:= Squeezed(TextOf(AOperation.ChildByField('lhs'), ASource));
  var Op: string:= Squeezed(TextOf(AOperation.ChildByField('operator'), ASource));
  if (Left = '1') and (Op = 'shl') then Exit(True);
  var Scope: TTSNode:= RoutineOf(AOperation);
  if Scope.IsNull then
  begin
    Scope:= AOperation;
    while (not Scope.Parent.IsNull) and not MatchStr(Scope.NodeType, ['declConsts', 'declVars', 'declSection']) do
    begin
      if Scope.NodeType = 'declConst' then Exit(True);
      Scope:= Scope.Parent;
    end;
  end;
  var OtherNumber: string:= if MatchStr(Op, ['*', 'div', 'mod']) then '(?:[02-9]|1\d)' else '(?:0*[1-9]|\$0*[1-9a-f])';
  var Around: string:= Squeezed(TextOf(Scope, ASource));
  Result:= TRegEx.IsMatch(Around, '(?<![\w.])' + TRegEx.Escape(Left) + TRegEx.Escape(Op) + OtherNumber);
  if Result then Exit;
  if (Op = '+') and (AOperation.Parent.NodeType = 'exprArgs') then Exit(TRegEx.IsMatch(Around, '(?<![\w.])' + TRegEx.Escape(Left) + TRegEx.Escape(Op) + '[a-z_(]'));
  if (Op = '+') and TRegEx.IsMatch(Around, ':=' + TRegEx.Escape(Left) + '\+[a-z_(]') then
    Exit(TRegEx.IsMatch(Around, ':=' + TRegEx.Escape(Left) + '\+0'));
  if (Op = 'shr') and Left.StartsWith('(') and Left.Contains('and') then Exit(True);
  if (Op = 'shl') or (Op = 'shr') then
    Result:= TRegEx.IsMatch(Around, '[\w)\]]' + Op + '(?:0*[1-9]|\$0*[1-9a-f])');
  if Result then Exit;
  Result:= (Op = 'shr') and TRegEx.IsMatch(Slice(ASource, Integer(AOperation.EndByte), Integer(AOperation.EndByte) + MASK_AHEAD), '^\s*\)\s*and\s*\$', [roIgnoreCase]);
end;

function IsLengthProven(const ANode: TTSNode; const ASource: TBytes; const AName: string): Boolean;
begin
  var Routine: TTSNode:= RoutineOf(ANode);
  if Routine.IsNull or (AName = '') then Exit(False);
  var Nm: string:= '\b' + TRegEx.Escape(AName) + '\b';
  var Stores: TRegEx:= TRegEx.Create('\b(SetLength|SetString)\s*\(\s*' + Nm + '|' + Nm + '\s*:=\s*((?:[^;''(]*\+\s*)?(?:''[^'']|#\$?\d|chr\s*\()|StringOfChar\b)', [roIgnoreCase]);
  if Stores.IsMatch(Slice(ASource, Integer(Routine.StartByte), Integer(ANode.StartByte))) then Exit(True);
  { 2.9: a test counts when it decides about the address: around it, left of it in the condition, or an earlier `if` that leaves or
    fills the string. `if S = '' then Log; P := @S[1]` proves nothing. }
  var Asks: TRegEx:= TRegEx.Create('\bLength\s*\(\s*' + Nm + '\s*\)\s*[<>=]|' + Nm + '\s*(<>|=)\s*''''(?!'')', [roIgnoreCase]);
  var Leaves: TRegEx:= TRegEx.Create('\b(exit|continue|break|raise|abort)\b|' + Nm + '\s*:=', [roIgnoreCase]);
  Result:= False;
  var Cur: TTSNode:= ANode;
  while (not Cur.Parent.IsNull) and (Cur.NodeType <> NODE_DEF) do
  begin
    var Up: TTSNode:= Cur.Parent;
    if MatchStr(Up.NodeType, ['if', 'ifElse', 'while']) then
    begin
      var Cond: TTSNode:= Up.ChildByField('condition');
      if (Cond.StartByte <> Cur.StartByte) and Asks.IsMatch(TextOf(Cond, ASource)) then Exit(True);
    end
    else if Up.NodeType = 'exprBinary' then
    begin
      var Left: TTSNode:= Up.ChildByField('lhs');
      if (Left.StartByte <> Cur.StartByte) and Asks.IsMatch(TextOf(Left, ASource)) then Exit(True);
    end
    else
      for var I: Integer:= 0 to Up.NamedChildCount - 1 do
      begin
        var Kid: TTSNode:= Up.NamedChild(I);
        if Kid.EndByte > Cur.StartByte then Break;
        if MatchStr(Kid.NodeType, ['if', 'ifElse']) and Asks.IsMatch(TextOf(Kid.ChildByField('condition'), ASource)) and Leaves.IsMatch(TextOf(Kid, ASource)) then Exit(True);
      end;
    Cur:= Up;
  end;
end;

{ The connection object ACreation makes gets a TLS mode: in this routine, or, when it is stored in a field or handed out as Result,
  somewhere in the unit. Another object of the unit that speaks TLS proves nothing about this one. }
function SwitchesTlsOn(const ACreation: TTSNode; const ASource: TBytes): Boolean;
const
  TLS_MODE = 'UseTLS\s*:=\s*(?:\w+\s*\.\s*)?utUse(?:Explicit|Implicit|Require)TLS';
begin
  var Target: string:= '';
  var Top: TTSNode:= ACreation;
  while not Top.Parent.IsNull do
  begin
    Top:= Top.Parent;
    if (Target = '') and (Top.NodeType = 'assignment') then Target:= LeafOf(TextOf(Top.ChildByField('lhs'), ASource));
  end;
  var Routine: TTSNode:= RoutineOf(ACreation);
  if Routine.IsNull then Exit(TRegEx.IsMatch(TextOf(Top, ASource), TLS_MODE, [roIgnoreCase]));
  var Body: string:= TextOf(Routine, ASource);
  if Target = '' then Exit(TRegEx.IsMatch(Body, TLS_MODE, [roIgnoreCase]));
  if SameText(Target, 'Result') then Exit(TRegEx.IsMatch(TextOf(Top, ASource), TLS_MODE, [roIgnoreCase]));
  var Named: string:= '\b' + TRegEx.Escape(Target) + '\b\s*\.\s*' + TLS_MODE + '|\bwith\b[^;]*\b' + TRegEx.Escape(Target) + '\b[^;]*\bdo\b[\s\S]*?(?<!\.)\b' + TLS_MODE;
  if TRegEx.IsMatch(Body, Named, [roIgnoreCase]) then Exit(True);
  if TRegEx.IsMatch(Body, '\b' + TRegEx.Escape(Target) + '\s*(?:,[\w\s,]*)?:(?!=)', [roIgnoreCase]) then Exit(False);
  Result:= TRegEx.IsMatch(TextOf(Top, ASource), Named, [roIgnoreCase]);
end;

{ X.Password := '' only empties a stored password: the routine opens nothing, and the unit either never opens X or gives it a
  password at another place. }
function ClearsStoredPassword(const AStore: TTSNode; const ASource: TBytes): Boolean;
const
  OPENS_HERE = '[.](Open|Connect|Login)\b|\bConnected\s*:=\s*True\b|(BeforeConnect|BeforeConnection|Login)\s*\(';
begin
  var Routine: TTSNode:= RoutineOf(AStore);
  if Routine.IsNull or TRegEx.IsMatch(TextOf(Routine, ASource), OPENS_HERE, [roIgnoreCase]) then Exit(False);
  var Target: string:= Squeezed(TextOf(AStore.ChildByField('lhs'), ASource));
  var Owner: string:= TRegEx.Replace(Target, '\.params\b.*$|\.\w+$', '');
  if Owner = Target then Exit(True);
  var Top: TTSNode:= AStore;
  while not Top.Parent.IsNull do Top:= Top.Parent;
  var Whole: string:= Squeezed(TextOf(Top, ASource));
  if not TRegEx.IsMatch(Whole, '(?<![\w.])' + TRegEx.Escape(Owner) + '\.(?:open|connect|login)(?![\w])|(?<![\w.])' + TRegEx.Escape(Owner) + '\.connected:=true') then Exit(True);
  Result:= TRegEx.IsMatch(Whole, '(?<![\w.])' + TRegEx.Escape(Target) + ':=(?!''''(?!''))');
end;

{ The condition of an if / while around ACall, or of an earlier `if .. then Exit`, makes the same call or asks Exists / Contains
  with the same arguments. }
function IsTestedByCondition(const ACall: TTSNode; const ASource: TBytes): Boolean;
var
  Wanted: string;
  Asked : TRegEx;

  function Tests(const ACondition: TTSNode): Boolean;
  begin
    var Txt: string:= Squeezed(TextOf(ACondition, ASource));
    Result:= Txt.Contains(Wanted) or Asked.IsMatch(Txt);
  end;

begin
  Result:= False;
  Wanted:= Squeezed(TextOf(ACall, ASource));
  var ArgText: string:= Squeezed(TextOf(ACall.ChildByField('args'), ASource)).Trim(['(', ')']);
  Asked:= TRegEx.Create(if ArgText = '' then '(?!)' else '(exists|contains)\w*\(' + TRegEx.Escape(ArgText) + '\)');
  var Cur: TTSNode:= ACall;
  while (not Cur.Parent.IsNull) and (Cur.NodeType <> NODE_DEF) do
  begin
    var Up: TTSNode:= Cur.Parent;
    if MatchStr(Up.NodeType, ['if', 'ifElse', 'while']) then
    begin
      var Cond: TTSNode:= Up.ChildByField('condition');
      if (Cond.StartByte <> Cur.StartByte) and Tests(Cond) then Exit(True);
    end
    else if (Up.NodeType = 'exprBinary') and (Up.ChildByField('lhs').StartByte <> Cur.StartByte)
      and Tests(Up.ChildByField('lhs')) then Exit(True)
    else
      for var I: Integer:= 0 to Up.NamedChildCount - 1 do
      begin
        var Kid: TTSNode:= Up.NamedChild(I);
        if Kid.EndByte > Cur.StartByte then Break;
        if (Kid.NodeType = 'if') and Tests(Kid.ChildByField('condition'))
          and TRegEx.IsMatch(TextOf(Kid, ASource), '\bthen\s+(begin\b.*)?\b(exit|continue|break|raise)\b', [roIgnoreCase, roSingleLine]) then Exit(True);  // dl:ok regex-created-in-loop@b91e -- REVIEWED 2026-12-25: the pattern holds a value of this pass, or a cheap test before it lets few passes through
      end;
    Cur:= Up;
  end;
end;

function IsDrainingLoop(const ADo: TTSNode; const ASource: TBytes): Boolean;
const
  { a call that only reads, or that spins on a flag another thread changes, does no work }
  IDLE_CALL = '(?<![\w.])(?!(?:length|high|low|ord|chr|assigned|eof|eoln|pos|abs|odd|succ|pred|round|trunc|not|and|or|in|sametext|charinset|interlocked\w*|atomic\w*|gettickcount\w*|now|(?:\w+\.)*(?-i:Is|Has|Can)(?-i:[A-Z])\w*)\b)[\w.]+\s*\(';
  { a method called without parentheses, told by the verb its name starts with: ReadStr, MoreResults, Reduce }
  WORK_VERB = '\b(?:Internal|Do|Get)*(Execute|Read|Next|More|Pop|Move|Reduce|Process|Flush|Skip|Fetch|Wait|Check|Dispatch|Consume|Receive|Advance)([A-Z]\w*)?\b(?!\s*:=)';
  LOOK_AHEAD = 400;
begin
  var Loop: TTSNode:= ADo.Parent;
  if Loop.IsNull or (Loop.NodeType <> 'while') then Exit(False);
  var Cond: string:= TextOf(Loop.ChildByField('condition'), ASource);
  if not (TRegEx.IsMatch(Cond, IDLE_CALL, [roIgnoreCase]) or TRegEx.IsMatch(Cond, WORK_VERB)) then Exit(False);
  { a ';' on a line of its own was put there on purpose }
  if TRegEx.IsMatch(Slice(ASource, Integer(ADo.EndByte), Integer(ADo.EndByte) + LOOK_AHEAD), '^[ \t]*\r?\n\s*;') then Exit(True);
  { `while Next(X) do ;` with the next line indented under it: the ';' cut the body off }
  var Next: TMatch:= TRegEx.Match(Slice(ASource, Integer(ADo.EndByte), Integer(ADo.EndByte) + LOOK_AHEAD), '^\s*(?:begin\s+end\s*)?;[^\r\n]*\r?\n(?:[ \t]*\r?\n)*([ \t]*)\S', [roIgnoreCase]);
  Result:= not (Next.Success and (Next.Groups[1].Length > Integer(Loop.StartPoint.Column)));
end;

function IsEmptyByContract(const ADef: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False;
  if InInterfaceClass(ADef, ASource) then Exit(True);
  var Method: string:= LeafOf(TextOf(ADef.ChildByField('header').ChildByField(FIELD_NAME), ASource));
  var Body: TTSNode:= ClassBodyOf(ADef, ASource);
  if not Body.IsNull then
  begin
    var Decls: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      Collect(Body, NODE_DECL, Decls);
      for var Decl: TTSNode in Decls do
        if SameText(TextOf(Decl.ChildByField(FIELD_NAME), ASource), Method)
          and TRegEx.IsMatch(TextOf(Decl, ASource), '[;)\w]\s*\b(virtual|dynamic|override|message)\b', [roIgnoreCase]) then Exit(True);  // dl:ok regex-created-in-loop@01e9 -- REVIEWED 2026-12-25: the pattern holds a value of this pass, or a cheap test before it lets few passes through
    finally
      Decls.Free;
    end;
  end;
end;

{ except FOpen := False; raise; end -- cleans up and passes the exception on. }
function EndsInRaise(const AHandler: TTSNode; const ASource: TBytes): Boolean;
begin
  Result:= False;
  for var I: Integer:= AHandler.NamedChildCount - 1 downto 0 do
    if AHandler.NamedChild(I).NodeType <> 'comment' then Exit(SameText(TextOf(AHandler.NamedChild(I), ASource).TrimRight([' ', ';', #9, #10, #13]), 'raise'));
end;

{ LN_challengePassword = 'challengePassword': a table of names. PASSWORD = 'password' is a password, unless the constant beside it
  repeats its own name as well or the value is a compound ('DSProxyPassword'). 2.9 W52: and unless the unit hands the constant to
  a property of that meaning, Login.Password := SERVICE_PASSWORD. X-Parse-Master-Key is an HTTP header,
  REGSTR_VAL_.. a name in the registry. }
function IsNameOfItself(const AValue: TTSNode; const ASource: TBytes; const AName: string): Boolean;

  function UsedAsSecret: Boolean;
  begin
    Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(ASource), '\.\s*\w*(?:Password|Passwd|Pwd|Secret|ApiKey|Token)\s*:=\s*' + TRegEx.Escape(AName) + '\s*(?:;|\bend\b)', [roIgnoreCase]);
  end;

  function Bare(const AText: string): string;
  begin
    Result:= LowerCase(TRegEx.Replace(AText, '[^A-Za-z0-9]', ''));
  end;

  function NeighbourNamesItself: Boolean;
  begin
    Result:= False;
    var Decl: TTSNode:= AValue;
    while (not Decl.IsNull) and (Decl.NodeType <> 'declConst') do Decl:= Decl.Parent;
    if Decl.IsNull then Exit;
    var List: TTSNode:= Decl.Parent;
    var Here: Integer:= -1;
    var TextValue: TRegEx:= TRegEx.Create('=\s*(''[^'']+'')\s*;?\s*$');
    for var I: Integer:= 0 to List.NamedChildCount - 1 do
      if List.NamedChild(I).StartByte = Decl.StartByte then Here:= I;
    for var Step: Integer in [-1, 1] do
    begin
      var J: Integer:= Here + Step;
      while (J >= 0) and (J < List.NamedChildCount) and (List.NamedChild(J).NodeType = 'comment') do Inc(J, Step);
      if (J < 0) or (J >= List.NamedChildCount) or (List.NamedChild(J).NodeType <> 'declConst') then Continue;
      var Value: TMatch:= TextValue.Match(TextOf(List.NamedChild(J), ASource));
      if Value.Success and Bare(TextOf(List.NamedChild(J).ChildByField(FIELD_NAME), ASource)).EndsWith(Bare(Value.Groups[1].Value)) then Exit(True);
    end;
  end;

begin
  var Raw: string:= TextOf(AValue, ASource);
  if TRegEx.IsMatch(Raw, '^''X(-[A-Z][A-Za-z]*){2,}''$') or TRegEx.IsMatch(AName, '^REGSTR_(PATH|KEY|VAL|VALUE)_') then Exit(True);
  var Txt: string:= Bare(Raw);
  var Nm: string:= Bare(AName);
  if (Txt = '') or not Nm.EndsWith(Txt) then Exit(False);
  Result:= (Nm <> Txt) or TRegEx.IsMatch(Raw, '^''[A-Za-z]*[a-z][A-Z][A-Za-z]*''$') or NeighbourNamesItself;
  if Result and UsedAsSecret then Result:= False;
end;

{ Every Length(X) of the loop bound AEnds is about a short string of this routine: 255 characters at most. }
function BoundIsShortText(const ACounter: TTSNode; const ASource: TBytes; const AEnds: string): Boolean;
begin
  var Routine: TTSNode:= RoutineOf(ACounter);
  if Routine.IsNull then Exit(False);
  var Txt: string:= TextOf(Routine, ASource);
  var Asked: TMatch:= TRegEx.Match(AEnds, '\bLength\s*\(\s*(\w+)\s*\)', [roIgnoreCase]);
  Result:= Asked.Success and not TRegEx.IsMatch(AEnds, '\.\s*(Count|Size|Length|RecordCount)\b', [roIgnoreCase])
    and TRegEx.IsMatch(Txt, '\b' + TRegEx.Escape(Asked.Groups[1].Value) + '\b[^:;()]*:\s*(ShortString\b|String\s*\[)', [roIgnoreCase]);
end;

{ Whether the unit is written in the Delphi 13 way: `not in` or `is not` stands in it, or an if expression after `:=`.
  A unit without them may have to compile with an older Delphi, where `not (A in S)` is the only spelling. }
function ReadsAsDelphi13(const ASource: TBytes): Boolean;
const
  NEW_OPERATORS = '[\w)\]]\s+(not\s+in|is\s+not)\b|:=\s*if\b';
begin
  var Text: string:= TEncoding.UTF8.GetString(ASource);
  if not TRegEx.IsMatch(Text, NEW_OPERATORS, [roIgnoreCase]) then Exit(False);
  Text:= TRegEx.Replace(WithoutComments(Text), '''[^''\r\n]*''', '''''');
  Result:= TRegEx.IsMatch(Text, NEW_OPERATORS, [roIgnoreCase]);
end;

var
  { The last unit asked for and its answer. The rule asks once per place it finds, and reading a large unit takes milliseconds. The
    reference keeps the bytes alive, so no other source can have their address. }
  GAskedLock  : TObject;
  GAskedSource: TBytes;
  GAskedAnswer: Boolean;

{ ReadsAsDelphi13, asked once per unit. }
function UsesDelphi13Operators(const ASource: TBytes): Boolean;
begin
  TMonitor.Enter(GAskedLock);
  try
    if (GAskedSource = nil) or (Pointer(GAskedSource) <> Pointer(ASource)) then
    begin
      GAskedSource:= nil; { no answer when the next line raises }
      GAskedAnswer:= ReadsAsDelphi13(ASource);
      GAskedSource:= ASource;
    end;
    Result:= GAskedAnswer;
  finally
    TMonitor.Exit(GAskedLock);
  end;
end;

{ ---- a try that hides nothing ---- }

{ 1.68 FP168-MISC ORM3S-16: a best-effort clean-up -- a call of one of CLEANING, nil or False written to a variable
  (`Port.Open:= False`), an if whose arms clean up, or a begin..end of such statements. }
function IsCleanUp(const ANode: TTSNode; const ASource: TBytes): Boolean;
const
  CLEANING: array[0..9] of string = ('close', 'free', 'freeandnil', 'disposeof', 'disconnect', 'release', 'terminate', 'couninitialize',
    'closehandle', 'unlock');
begin
  Result:= False;
  if ANode.IsNull then Exit;
  var Kind: string:= ANode.NodeType;
  if (Kind = 'statement') and (ANode.NamedChildCount > 0) then Exit(IsCleanUp(ANode.NamedChild(0), ASource));
  if Kind = 'assignment' then Exit(MatchText(Trim(TextOf(ANode.ChildByField('rhs'), ASource)), ['nil', 'False']));
  if MatchStr(Kind, ['block', 'statements', 'if', 'ifElse']) then
  begin
    var Condition: TTSNode:= ANode.ChildByField('condition');
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    begin
      var Part: TTSNode:= ANode.NamedChild(I);
      if (Part.NodeType = 'comment') or Part.NodeType.StartsWith('k') or (not Condition.IsNull and (Part.StartByte = Condition.StartByte)) then Continue;
      if not IsCleanUp(Part, ASource) then Exit(False);
      Result:= True;
    end;
    Exit;
  end;
  var Called: TTSNode:= if Kind = 'exprCall' then ANode.ChildByField('entity') else ANode;
  Result:= MatchStr(Called.NodeType, [NODE_IDENT, NODE_DOT]) and MatchText(LeafOf(TextOf(Called, ASource)), CLEANING);
end;

{ The statements between try and except. }
function ProtectedPart(const ATry: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  for var I: Integer:= 0 to Integer(ATry.NamedChildCount) - 1 do
  begin
    var Part: TTSNode:= ATry.NamedChild(I);
    if Part.NodeType = 'kExcept' then Break;
    if not MatchStr(Part.NodeType, ['kTry', 'comment']) then Result:= Result + [Part];
  end;
end;

function OnlyCleansUp(const ATry: TTSNode; const ASource: TBytes): Boolean;
begin
  var Parts: TArray<TTSNode>:= ProtectedPart(ATry);
  for var Part: TTSNode in Parts do
    if not IsCleanUp(Part, ASource) then Exit(False);
  Result:= Parts <> nil;
end;

function HidesNoError(const ATry: TTSNode; const ASource: TBytes): Boolean;
begin
  var Parts: TArray<TTSNode>:= ProtectedPart(ATry);
  if (Length(Parts) = 1) and TRegEx.IsMatch(TextOf(Parts[0], ASource), '^\s*((Winapi\.)?Windows\.)?RaiseException\s*\([^;]*;?\s*$', [roIgnoreCase]) then Exit(True);
  Result:= False;
  if not OnlyCleansUp(ATry, ASource) then Exit;
  var Up: TTSNode:= ATry.Parent;
  while not Up.IsNull and not MatchStr(Up.NodeType, [NODE_DEF, 'lambda']) do
  begin
    if Up.NodeType = 'try' then
      for var I: Integer:= 0 to Integer(Up.ChildCount) - 1 do
        if (Up.Child(I).NodeType = 'kExcept') and (Up.Child(I).EndByte <= ATry.StartByte) then Exit(True);
    Up:= Up.Parent;
  end;
end;

function IsHarmlessShape(const AShape: string; const ANode: TTSNode; const ASource, ARawSource: TBytes; const AOther: string): Boolean;  // dl:ok too-many-exit-points@2062 -- INT29: now too-many-exit-points 14, more branches of the same kind, the reason stands SELFLZ29: grown to too-many-exit-points 12, the reason stands; a dispatch, one Exit per named shape
begin
  if ANode.IsNull then Exit(False);
  if AShape = 'leaves-loop' then Exit(MutationsLeaveLoop(ANode, ASource));
  if AShape = 'explained-empty' then Exit(IsExplainedEmpty(ANode, ARawSource));
  if AShape = 'restored-below' then Exit(IsRestoredBelow(ANode, ASource, ARawSource));
  if AShape = 'counter-step' then Exit(IsCounterStep(ANode, ARawSource));
  if AShape = 'aligned-row' then Exit(IsAlignedRow(ANode, ASource));
  if AShape = 'proven-length' then Exit(IsLengthProven(ANode, ASource, AOther));
  if AShape = 'same-test' then Exit(IsTestedByCondition(ANode, ASource));
  if AShape = 'drains' then Exit(IsDrainingLoop(ANode, ASource));
  if AShape = 'empty-by-contract' then Exit(IsEmptyByContract(ANode, ASource));
  if AShape = 'names-itself' then Exit(IsNameOfItself(ANode, ASource, AOther));
  if AShape = 'ends-in-raise' then Exit(EndsInRaise(ANode, ASource));
  if AShape = 'tls-switched-on' then Exit(SwitchesTlsOn(ANode, ASource));
  if AShape = 'clears-stored-password' then Exit(ClearsStoredPassword(ANode, ASource));
  if AShape = 'short-text' then Exit(BoundIsShortText(ANode, ASource, AOther));
  if AShape = 'hides-nothing' then Exit(HidesNoError(ANode, ASource));
  if AShape = 'older-delphi' then Exit(not UsesDelphi13Operators(ASource));
  Result:= False;
end;

initialization
  GAskedLock:= TObject.Create;

finalization
  GAskedLock.Free;

end.
