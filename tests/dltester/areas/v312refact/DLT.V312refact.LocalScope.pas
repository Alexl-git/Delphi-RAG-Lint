unit DLT.V312refact.LocalScope;

/// <summary>2.12 REFACT312: `rename --kind param` changes the places of one declaration and leaves the same name of another one: in an anonymous
/// method, a nested routine, an inline or a loop variable, a handler, a record field, a named argument.</summary>
/// <remarks>Category v312refact. The expected scopes were measured with dcc64 37.0.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every case marks the places of one declaration with a tilde; started from each of them the edits are exactly these.</summary>
  [TestFixture]
  [Category('v312refact')]
  TDLV312LocalScopeTest = class
  strict private
    FWork: string;
    function Run(const pFile, pPlace, pNewName: string; out pExit: Integer; out pText: string): string;
    procedure Check(const pSource: string; pAll: Boolean);
  public
    /// <summary>A folder of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The marked places are the edits, from wherever the rename starts.</summary>
    /// <param name="pBody">The routine; `^` is a line break, `~` stands before each place.</param>
    [Test]
    [TestCase('a parameter of an anonymous method has the name', 'procedure P;^var ~X: Integer; F: TF;^begin^ ~X:= 1;^ F:= function(X: Integer): Integer begin Result:= X * 2; end;^ Foo(F(~X));^end;', '#')]
    [TestCase('that parameter itself', 'procedure P;^var X: Integer; F: TF;^begin^ X:= 1;^ F:= function(~X: Integer): Integer begin Result:= ~X * 2; end;^ Foo(F(X));^end;', '#')]
    [TestCase('a local of an anonymous method', 'procedure P;^var ~X: Integer; F: TProc;^begin^ ~X:= 1;^ F:= procedure var X: string; begin X:= ''a''; end;^ F:= procedure begin Foo(~X); end;^end;', '#')]
    [TestCase('an inline variable of an anonymous method', 'procedure P;^var ~X: Integer; F: TProc;^begin^ F:= procedure begin Foo(~X); if True then begin var X:= 2; Foo(X); end; end;^end;', '#')]
    [TestCase('inline variables of two blocks', 'procedure P;^begin^ begin var ~X:= 1; Foo(~X); end;^ begin var X:= 2; Foo(X); end;^end;', '#')]
    [TestCase('two loops', 'procedure P;^begin^ for var ~X:= 1 to 2 do Foo(~X);^ for var X:= 1 to 2 do Foo(X);^end;', '#')]
    [TestCase('the bound of a loop is outside', 'procedure P;^begin^ for var ~X:= X to X + 1 do Foo(~X);^ Foo(X);^end;', '#')]
    [TestCase('a use above the inline variable', 'procedure P;^begin^ Foo(X);^ var ~X:= X + 1;^ Foo(~X);^end;', '#')]
    [TestCase('a nested routine above the variables', 'procedure P;^ procedure Q; begin Foo(X); end;^var ~X: Integer;^ procedure R; begin Foo(~X); end;^begin^ ~X:= 1; Q;^end;', '#')]
    [TestCase('from a nested routine', 'procedure P(~X: Integer);^ procedure R; begin Foo(~X); end;^ procedure S(X: Integer); begin Foo(X); end;^begin^ Foo(~X);^end;', '#')]
    [TestCase('a field in a record constant', 'procedure P;^const ~X = 4; R: TPoint = (X: ~X; Y: 2);^begin^ Foo(R.X + ~X);^end;', '#')]
    [TestCase('fields of a local record', 'procedure P;^const ~X = 2;^type TR = record X: Integer; A: array[0..~X] of Byte; case Q: Boolean of True: (V: Integer); end;^var R: TR;^begin^ R.X:= ~X;^end;', '#')]
    [TestCase('a named argument', 'procedure P(V: Variant; ~X: string);^begin^ V.Open(X:= ~X);^end;', '#')]
    [TestCase('an exception variable', 'procedure P;^var ~X: Integer;^begin^ try Foo(~X); except on X: Exception do Foo(X.HelpContext); end;^ Foo(~X);^end;', '#')]
    [TestCase('the condition of until', 'procedure P;^begin^ repeat var ~X:= 1; Foo(~X); until X = 9;^end;', '#')]
    [TestCase('a type of the same name', 'procedure P(~X: X; Y: Integer = X);^begin^ Foo(~X);^end;', '#')]
    [TestCase('a routine of the same name', 'procedure X(~X: Integer);^begin^ Foo(~X);^end;', '#')]
    [TestCase('a parameter of a procedural type', 'procedure P;^var ~X: Integer; F: procedure(X: Integer);^begin^ Foo(~X);^end;', '#')]
    [TestCase('an inherited method', 'procedure T.X;^var ~X: Integer;^begin^ ~X:= 1;^ inherited X;^end;', '#')]
    [TestCase('a forward heading', 'procedure P;^ procedure Q(~X: Integer); forward;^ procedure Q(~X: Integer); begin Foo(~X); end;^begin^ Q(1);^end;', '#')]
    [TestCase('a record constant that names itself', 'procedure P;^const ~X: record V, Q: Pointer; end = (V: @~X.Q; Q: nil);^begin^ Foo(~X.V);^end;', '#')]
    [TestCase('the implicit result of a nested function', 'procedure P(var ~Result);^ function F: Integer; begin Result:= 1; end;^ procedure Q; begin Foo(~Result); end;^begin^ Foo(~Result);^end;', '#')]
    [TestCase('the implicit result of an anonymous function', 'procedure P(var ~Result);^var F: TF;^begin^ F:= function(A: Integer): Integer begin Result:= A; end;^ Foo(~Result);^end;', '#')]
    [TestCase('its own type is a generic of the same name', 'procedure P;^var ~X: X<Integer>; Other: X<string>;^begin^ ~X:= Foo(~X) as X<Integer>;^ var L: TList<X<string>>:= X<string>.Create(~X);^end;', '#')]
    [TestCase('a generic type of the same name', 'procedure P(~X: Pointer);^begin^ Foo(X<Pointer>(~X));^end;', '#')]
    procedure Places(const pBody: string);
    /// <summary>The heading of the class belongs to the parameter of the method, not to that of an anonymous method.</summary>
    /// <param name="pHeading">The parameter in the heading, with its mark.</param>
    /// <param name="pBody">The routine.</param>
    [Test]
    [TestCase('of the method', '~Item#procedure T.Run(~Item: Integer);^var F: TF;^begin^ F:= function(Item: Integer): Integer begin Result:= Item; end;^ Foo(~Item);^end;', '#')]
    [TestCase('not repeated', '~Item#procedure T.Run;^var F: TF;^begin^ F:= function(Item: Integer): Integer begin Result:= Item; end;^ Foo(~Item);^end;', '#')]
    [TestCase('of the anonymous method', 'Item#procedure T.Run(Item: Integer);^var F: TF;^begin^ F:= function(~Item: Integer): Integer begin Result:= ~Item; end;^ Foo(Item);^end;', '#')]
    procedure Heading(const pHeading, pBody: string);
    /// <summary>The operands of an `asm` block are uses too; a member, a label and a comment are none.</summary>
    [Test] procedure AsmOperandsAreUses;
    /// <summary>The name of a register is refused as the new name when an `asm` block uses the local.</summary>
    [Test] procedure AsmRegisterIsRefused;
    /// <summary>An include file inside the routine that names the local keeps the old name, and another symbol of that name would then answer.</summary>
    /// <param name="pInclude">The text of the file.</param>
    /// <param name="pRefused">True when the rename is refused.</param>
    [Test]
    [TestCase('it names the local', 'Use(X);|True', '|')]
    [TestCase('it names the new name', 'Use(Value);|True', '|')]
    [TestCase('it names neither', 'Use(1); // X|False', '|')]
    [TestCase('it includes a file that does', '{$I inner.inc}|True', '|')]
    procedure IncludeInTheRoutine(const pInclude: string; pRefused: Boolean);
    /// <summary>A heading and its implementation belong together by parameters, result type and `operator`.</summary>
    [Test] procedure OperatorsAndTheirHeadings;
    /// <summary>An overload without parameters is not taken for one that does not repeat them.</summary>
    [Test] procedure OverloadWithoutParameters;
    /// <summary>A second body behind the first one, in the other branch of a conditional.</summary>
    /// <param name="pSecond">The second body.</param>
    [Test]
    [TestCase('Pascal', 'begin^ Foo(~X + 1);^end;', '#')]
    [TestCase('assembler', 'asm^ mov eax, ~X^end;', '#')]
    procedure SecondBody(const pSecond: string);
    /// <summary>A routine with a heading and two whole implementations, one in each branch of a conditional: the tree holds one of them, and an edit of
    /// that one alone would leave the other with the old name.</summary>
    /// <param name="pOther">The other implementation.</param>
    /// <param name="pRefused">True when the rename is refused.</param>
    [Test]
    [TestCase('it repeats the parameter', 'procedure T.Run(X: Integer);^begin^ Foo(X + 1);^end;|True', '|')]
    [TestCase('it repeats no parameters', 'procedure T.Run;^begin^ Foo(X + 1);^end;|True', '|')]
    [TestCase('it is another overload', 'procedure T.Run(Y: string);^begin^ Foo(X + 1);^end;|False', '|')]
    [TestCase('it is a method of another class', 'procedure T2.Run(X: Integer);^begin^ Foo(X + 1);^end;|False', '|')]
    procedure SecondImplementation(const pOther: string; pRefused: Boolean);
    /// <summary>A local constant under a `with` whose target has no such member.</summary>
    /// <param name="pMember">A member of the target.</param>
    /// <param name="pPlaces">The edits.</param>
    [Test]
    [TestCase('the target has no such member', 'Other|12:7 15:18', '|')]
    [TestCase('the target has the new name', 'Value|12:7', '|')]
    procedure LocalConstantInWith(const pMember, pPlaces: string);
    /// <summary>A place under a `with` and no library: a record of the project has all its members in the index, a class has some in a library.</summary>
    /// <param name="pTargets">The targets of the `with`.</param>
    /// <param name="pRefused">True when the rename is refused.</param>
    [Test]
    [TestCase('a record', 'R|False', '|')]
    [TestCase('a class', 'C|True', '|')]
    [TestCase('a record and a class', 'R, C|True', '|')]
    procedure WithAndNoLibrary(const pTargets: string; pRefused: Boolean);
    /// <summary>An inline variable of the main block of a program.</summary>
    [Test] procedure MainBlockOfAProgram;
    /// <summary>A field is no local: nothing is changed, and the answer says so.</summary>
    [Test] procedure FieldIsNoLocal;
    /// <summary>The new name in another anonymous method is no obstacle, in the same one it is.</summary>
    [Test] procedure NewNameCountsInItsRoutineOnly;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v312refact';
  MARK = '~';
  LINE_BREAK = #13#10;
  NEW_NAME = 'Neu';
  HEAD = 'unit Scopes;^interface^uses System.SysUtils, System.Types;^type^ TF = reference to function(Y: Integer): Integer;^' +
    ' T = class FSum: Integer; procedure Run(%s: Integer); procedure Go; procedure X; end;^procedure Foo(A: Integer);^implementation^procedure Foo(A: Integer);^begin^end;^%s^end.^';

procedure TDLV312LocalScopeTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV312LocalScopeTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The edits as sorted `line:col`; pPlace is `line:col`. Empty when the answer has no list. }
function TDLV312LocalScopeTest.Run(const pFile, pPlace, pNewName: string; out pExit: Integer; out pText: string): string;
begin
  Result:= '';
  var At: TArray<string>:= pPlace.Split([':']);
  var Ran: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'param', '--in', pFile, '--line', At[0], '--col', At[1], '--to', pNewName, '--json'], FWork);
  pExit:= Ran.ExitCode;
  pText:= Ran.Both;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Ran.StdOut);
  var Places: TStringList:= TStringList.Create;
  try
    Places.Sorted:= True;
    if Doc is TJSONArray then
      for var Item: TJSONValue in TJSONArray(Doc) do Places.Add(Format('%d:%d', [Item.GetValue<Integer>('line'), Item.GetValue<Integer>('col')]));
    Result:= string.Join(' ', Places.ToStringArray);
  finally
    Places.Free;
    Doc.Free;
  end;
end;

{ pAll: start from every mark; otherwise from the first one alone. }
procedure TDLV312LocalScopeTest.Check(const pSource: string; pAll: Boolean);
begin
  var Lines: TArray<string>:= pSource.Split(['^']);
  var Marks: TStringList:= TStringList.Create;
  try
    var First: string:= '';
    Marks.Sorted:= True;
    for var L: Integer:= 0 to High(Lines) do
      while Lines[L].Contains(MARK) do
      begin
        var Place: string:= Format('%d:%d', [L + 1, Pos(MARK, Lines[L])]);
        if First = '' then First:= Place;
        Marks.Add(Place);
        Lines[L]:= Lines[L].Remove(Pos(MARK, Lines[L]) - 1, 1);
      end;
    var FileName: string:= TPath.Combine(FWork, if Lines[0].StartsWith('program') then 'Scopes.dpr' else 'Scopes.pas');
    TFile.WriteAllText(FileName, string.Join(LINE_BREAK, Lines), TEncoding.ASCII);
    var Wanted: string:= string.Join(' ', Marks.ToStringArray);
    for var Place: string in Marks do
    begin
      if not pAll and (Place <> First) then Continue;
      var ExitCode: Integer;
      var Text: string;
      Assert.AreEqual(Wanted, Run(FileName, Place, NEW_NAME, ExitCode, Text), Format('from %s, exit %d: %s', [Place, ExitCode, Text]));
    end;
  finally
    Marks.Free;
  end;
end;

procedure TDLV312LocalScopeTest.Places(const pBody: string);
begin
  Check(Format(HEAD, ['Item', pBody]), True);
end;

procedure TDLV312LocalScopeTest.Heading(const pHeading, pBody: string);
begin
  Check(Format(HEAD, [pHeading, pBody]), True);
end;

procedure TDLV312LocalScopeTest.AsmOperandsAreUses;
begin
  Check(Format(HEAD, ['Item', 'function P(~X: Integer): Integer;^asm^ mov eax, ~X // X^ mov edx, [ecx].X^ @@X: add eax, [ebp + ~X]^end;']), False);
end;

procedure TDLV312LocalScopeTest.IncludeInTheRoutine(const pInclude: string; pRefused: Boolean);
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'body.inc'), pInclude + LINE_BREAK, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'inner.inc'), 'Use(X);' + LINE_BREAK, TEncoding.ASCII);
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format(HEAD, ['Item', 'procedure P(X: Integer);^begin^  Use(X);^  {$I body.inc}^end;']).Replace('^', LINE_BREAK), TEncoding.ASCII);
  var ExitCode: Integer;
  var Text: string;
  Run(FileName, '12:13', 'Value', ExitCode, Text);
  Assert.AreEqual(pRefused, Text.Contains('local-include'), Text);
end;

procedure TDLV312LocalScopeTest.OperatorsAndTheirHeadings;
const
  RECORDS = 'unit Scopes;^interface^type^ R = record^  class operator Implicit(const A: R): Boolean;^  class operator Implicit(const %sA: R): Integer;^' +
    '  class function Add(const A: R): R; static;^  class operator Add(const %sA: R): R;^ end;^implementation^' +
    'class operator R.Implicit(const A: R): Boolean; begin Result:= A.Ok; end;^class operator R.Implicit(const %sA: R): Integer; begin Result:= %sA.No; end;^' +
    'class function R.Add(const A: R): R; begin Result:= A; end;^class operator R.Add(const %sA: R): R; begin Result:= %sA; end;^end.';
begin
  Check(Format(RECORDS, [MARK, '', MARK, MARK, '', '']), True);
  Check(Format(RECORDS, ['', MARK, '', '', MARK, MARK]), True);
end;

procedure TDLV312LocalScopeTest.OverloadWithoutParameters;
begin
  Check('unit Scopes;^interface^type^ T = class^  constructor Create(const ~A: string); overload;^  constructor Create; overload;^ end;^implementation^' +
    'constructor T.Create(const ~A: string); begin Foo(~A); end;^constructor T.Create; begin Foo(A); end;^end.', True);
end;

procedure TDLV312LocalScopeTest.SecondBody(const pSecond: string);
begin
  Check(Format(HEAD, ['Item', 'procedure P(~X: Integer);^{$IFNDEF NOPE}^begin^ Foo(~X);^end;^{$ELSE}^' + pSecond + '^{$ENDIF}^procedure Q(X: Integer);^begin^ Foo(X);^end;']), False);
end;

procedure TDLV312LocalScopeTest.SecondImplementation(const pOther: string; pRefused: Boolean);
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format(HEAD, ['X', '{$IFDEF NOPE}^procedure T.Run(X: Integer);^begin^ Foo(X);^end;^{$ELSE}^' + pOther + '^{$ENDIF}']).Replace('^', LINE_BREAK), TEncoding.ASCII);
  for var Place: string in ['6:41', '13:17'] do { the heading in the class; the implementation in the tree }
  begin
    var ExitCode: Integer;
    var Text: string;
    var Edits: string:= Run(FileName, Place, NEW_NAME, ExitCode, Text);
    Assert.AreEqual(if pRefused then '' else '13:17 15:6 6:41', Edits, Place + ' ' + Text);
    Assert.AreEqual(pRefused, Text.Contains('second implementation'), Place + ' ' + Text);
  end;
end;

procedure TDLV312LocalScopeTest.LocalConstantInWith(const pMember, pPlaces: string);
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format('unit Scopes;^interface^type^ TBox = record^  %0:s: Integer;^ end;^procedure Use(A: Integer);^implementation^procedure Use(A: Integer); begin end;^' +
    'procedure P(B: TBox);^const^      X: array[0..1] of Integer = (1, 2);^begin^ with B do^  Use(%0:s +     X[0]);^end;^end.', [pMember]).Replace('^', LINE_BREAK), TEncoding.ASCII);
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  var Known: string:= TPath.Combine(FWork, 'Known.pas');
  TFile.WriteAllText(Known, 'unit Known; interface implementation end.', TEncoding.ASCII);
  TDLEngine.Run(['index', FileName, '--db', Db, '--library-db', 'none'], FWork);
  TDLEngine.Run(['index', Known, '--db', TPath.Combine(FWork, 'lib.sqlite'), '--library-db', 'none'], FWork);
  var Ran: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'param', '--in', FileName, '--line', '12', '--col', '7', '--to', 'Value', '--plan', '--db', Db,
    '--library-db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  Assert.AreEqual(pPlaces.Contains(' '), Ran.StdOut.Contains('L15:'), Ran.Both);
  Assert.AreEqual(not pPlaces.Contains(' '), Ran.Both.Contains('shadowed-in-with'), Ran.Both);
end;

procedure TDLV312LocalScopeTest.WithAndNoLibrary(const pTargets: string; pRefused: Boolean);
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format('unit Scopes;^interface^type^ TRec = record^  A: Integer;^ end;^ TCls = class^  A: Integer;^ end;^implementation^' +
    'procedure P;^var^  R: TRec; C: TCls;^  X: Integer;^begin^ with %s do A:= X;^end;^end.', [pTargets]).Replace('^', LINE_BREAK), TEncoding.ASCII);
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  TDLEngine.Run(['index', FileName, '--db', Db, '--library-db', 'none'], FWork);
  var Ran: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'param', '--in', FileName, '--line', '14', '--col', '3', '--to', 'Value', '--plan', '--db', Db, '--library-db', 'none'], FWork);
  Assert.AreEqual(pRefused, Ran.Both.Contains('[no-library]'), Ran.Both);
  Assert.AreEqual(not pRefused, Ran.StdOut.Contains('L16:'), Ran.Both);
end;

procedure TDLV312LocalScopeTest.AsmRegisterIsRefused;
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format(HEAD, ['Item', 'function P(X: Integer): Integer;^asm^ mov eax, X^end;']).Replace('^', LINE_BREAK), TEncoding.ASCII);
  var ExitCode: Integer;
  var Text: string;
  Run(FileName, '12:12', 'Edx', ExitCode, Text);
  Assert.Contains(Text, 'capture-local');
  Assert.AreEqual('12:12 14:11', Run(FileName, '12:12', 'Value', ExitCode, Text), Text);
end;

procedure TDLV312LocalScopeTest.MainBlockOfAProgram;
begin
  Check('program Main;^procedure Foo(A: Integer);^begin^end;^begin^ var ~X:= 1;^ Foo(~X);^ begin var Z:= 1; Foo(Z); end;^end.^', True);
end;

procedure TDLV312LocalScopeTest.FieldIsNoLocal;
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format(HEAD, ['Item', 'procedure T.Go;^begin^ FSum:= FSum + 1;^end;']).Replace('^', LINE_BREAK), TEncoding.ASCII);
  var ExitCode: Integer;
  var Text: string;
  Assert.AreEqual('', Run(FileName, '14:2', NEW_NAME, ExitCode, Text), Text);
  Assert.AreEqual(1, ExitCode, Text);
  Assert.Contains(Text, 'no parameter, local variable or local constant');
end;

procedure TDLV312LocalScopeTest.NewNameCountsInItsRoutineOnly;
begin
  var FileName: string:= TPath.Combine(FWork, 'Scopes.pas');
  TFile.WriteAllText(FileName, Format(HEAD, ['Item',
    'procedure P;^var F: TF; Neu: Integer;^begin^ F:= function(X: Integer): Integer begin Result:= X; end;^ Neu:= F(1);^ F:= function(X: Integer): Integer begin Result:= X + Neu; end;^end;'])
    .Replace('^', LINE_BREAK), TEncoding.ASCII);
  var ExitCode: Integer;
  var Text: string;
  Assert.AreEqual('15:15 15:51', Run(FileName, '15:15', NEW_NAME, ExitCode, Text), Text);
  Assert.DoesNotContain(Text, 'capture-local');
  Run(FileName, '17:15', NEW_NAME, ExitCode, Text);
  Assert.Contains(Text, 'capture-local');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312LocalScopeTest);

end.