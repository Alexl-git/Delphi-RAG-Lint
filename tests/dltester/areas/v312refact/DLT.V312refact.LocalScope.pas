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