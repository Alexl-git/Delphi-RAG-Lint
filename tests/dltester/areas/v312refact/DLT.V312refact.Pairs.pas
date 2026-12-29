unit DLT.V312refact.Pairs;

/// <summary>2.12 REFACT312: the parameter in the heading and in the implementation of one routine is one decision. A repair that renamed the body
/// alone stopped 118 units of a graphics library from compiling (E2037).</summary>
/// <remarks>Category v312refact. dcc64 37.0 asks for the same names and the same const / var in both; only the type may be written with another
/// name (`Single`, `TFloat = Single`), also inside `array of`.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every case marks the places of one parameter with a tilde. From each of them the edits are exactly these, or there is none.</summary>
  [TestFixture]
  [Category('v312refact')]
  TDLV312PairsTest = class
  strict private
    FWork: string;
    function Fixed(const pSource, pRules: string; out pText: string): string;
    function Edits(const pFile, pPlace: string; pIndex: Boolean; out pText: string): string;
    procedure Check(const pSource: string; pIndex, pRefused: Boolean);
  public
    /// <summary>A folder of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Heading and body are found together without an index.</summary>
    /// <param name="pHeads">The headings; `^` is a line break, `~` stands before each place.</param>
    /// <param name="pBodies">The implementations.</param>
    [Test]
    [TestCase('one routine, the type by its other name', 'procedure P(const ~X: Single);#procedure P(const ~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('an overload, the type by its other name', 'procedure P(const Y: TF); overload;^procedure P(const Y, ~X: Single); overload;#procedure P(const Y: TF);^begin^ Foo(Y);^end;^procedure P(const Y, ~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('the other overload has the same names', 'procedure P(~X: Single); overload;^procedure P(X: Integer); overload;#procedure P(X: Integer);^begin^end;^procedure P(~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('a method', 'type C = class^ procedure P(~X: Single); overload;^ procedure P(X, Y: Single); overload;^end;#procedure C.P(~X: TF);^begin^ Foo(~X);^end;^procedure C.P(X, Y: TF);^begin^end;', '#')]
    [TestCase('a class method', 'type C = class^ class function P(~X: Single): Single; overload; static;^ class function P(X: string): Single; overload; static;^end;#class function C.P(~X: TF): TF;^begin^ Result:= ~X;^end;^class function C.P(X: string): TF;^begin^ Result:= 0;^end;', '#')]
    [TestCase('a constructor of a record', 'type C = record^ constructor Create(~X: Single); overload;^ constructor Create(X: string); overload;^end;#constructor C.Create(~X: TF);^begin^ Foo(~X);^end;^constructor C.Create(X: string);^begin^end;', '#')]
    [TestCase('an open array', 'procedure P(const ~X: array of Single); overload;^procedure P(const X: string); overload;#procedure P(const ~X: array of TF);^begin^ Foo(~X[0]);^end;^procedure P(const X: string);^begin^end;', '#')]
    [TestCase('a generic class', 'type C<T> = class^ procedure P(~X: Single; V: T); overload;^ procedure P(X: string; V: T); overload;^end;#procedure C<T>.P(~X: TF; V: T);^begin^ Foo(~X);^end;^procedure C<T>.P(X: string; V: T);^begin^end;', '#')]
    [TestCase('a forward heading', 'procedure Z;#procedure P(~X: Single); overload; forward;^procedure P(X: string); overload; forward;^procedure P(~X: TF);^begin^ Foo(~X);^end;^procedure P(X: string);^begin^end;^procedure Z;^begin^end;', '#')]
    [TestCase('a forward heading in a routine', 'procedure Z;#procedure Z;^ procedure P(~X: Single); forward;^ procedure P(~X: TF);^ begin^  Foo(~X);^ end;^begin^end;', '#')]
    [TestCase('the results differ by name', 'type C = record^ class operator Implicit(const ~X: C): Single;^ class operator Implicit(const X: C): Integer;^end;#class operator C.Implicit(const X: C): Integer;^begin^ Result:= 0;^end;^class operator C.Implicit(const ~X: C): TF;^begin^ Result:= Foo(~X);^end;', '#')]
    [TestCase('an external overload', 'procedure P(X: Integer); overload;^procedure P(~X: Single); overload;#procedure P(X: Integer); external ''a.dll'';^procedure P(~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('an external routine', 'function P(out ~X: Single): Single; stdcall;#function P(out ~X: TF): TF; stdcall; external ''a.dll'' name ''B'';', '#')]
    [TestCase('external overloads', 'procedure P(~X: Single); overload;^procedure P(X: Integer); overload;#procedure P(X: Integer); external ''a.dll'';^procedure P(~X: TF); external ''b.dll'';', '#')]
    [TestCase('an external class method', 'type C = class^ class procedure P(~X: Single); static;^end;#class procedure C.P(~X: TF); external ''a.dll'';', '#')]
    [TestCase('an external routine without a heading', 'procedure Z;#procedure P(~X: Single); external ''a.dll'';^procedure Z;^begin^end;', '#')]
    [TestCase('an interface and its class', 'type I = interface^ procedure P(~X: Single);^end;^type C = class(TInterfacedObject, I)^ procedure P(X: Single);^end;#procedure C.P(X: TF);^begin^ Foo(X);^end;', '#')]
    [TestCase('the class of an interface', 'type I = interface^ procedure P(X: Single);^end;^type C = class(TInterfacedObject, I)^ procedure P(~X: Single);^end;#procedure C.P(~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('an overload of the implementation section', 'procedure P(X: Integer); overload;#procedure P(X: Integer);^begin^end;^procedure P(~X: Single; Y: Integer); overload;^begin^ Foo(~X);^end;', '#')]
    [TestCase('the body is in a branch', 'procedure P(~X: Single);#{$IFDEF NONE}^procedure P(~X: TF);^begin^ Foo(~X);^end;^{$ENDIF}', '#')]
    [TestCase('the heading is in a branch', '{$IFDEF NONE}^procedure P(~X: Single);^{$ENDIF}#procedure P(~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('a local of a body whose heading is not found', 'type C = class^ procedure P(A: Integer);^end;#procedure C.P(B: Integer);^var ~X: Integer;^begin^ Foo(~X);^end;', '#')]
    procedure Together(const pHeads, pBodies: string);
    /// <summary>Only the types tell two overloads apart: the index knows them; without it neither side is renamed.</summary>
    /// <param name="pIndex">True with an index.</param>
    [Test]
    [TestCase('with an index', 'True')]
    [TestCase('without an index', 'False')]
    procedure OnlyTheTypesTell(pIndex: Boolean);
    /// <summary>One side is in no part that is read here: the other keeps its name.</summary>
    /// <param name="pHeads">The headings.</param>
    /// <param name="pBodies">The implementations.</param>
    [Test]
    [TestCase('the body is in an include file', 'procedure Q(~X: Single);#{$I bodies.inc}', '#')]
    [TestCase('the heading is in an include file', '{$I heads.inc}#procedure H(~X: TF);^begin^ Foo(~X);^end;', '#')]
    [TestCase('the class is in no file of the unit', 'procedure Z;#procedure C.P(~X: TF);^begin^ Foo(~X);^end;^procedure Z;^begin^end;', '#')]
    procedure Neither(const pHeads, pBodies: string);
    /// <summary>A body that stands in an include file is not renamed from there: its heading is in the unit.</summary>
    [Test] procedure FromTheIncludeFile;
    /// <summary>`lint-all --fix` writes both sides or none: the overload the regression was found with, a body in a branch that is not compiled,
    /// and one in an include file.</summary>
    [Test] procedure FixWritesBothOrNone;
    /// <summary>A rename and another repair on one line: the rename is left whole for the next run, which writes it.</summary>
    [Test] procedure RenameWaitsForTheRepairOfALine;
    /// <summary>Two parameters on the same lines are both renamed in one run.</summary>
    [Test] procedure TwoRenamesOnOneLine;
    /// <summary>Two rules that want another name for one variable: one of the two names is at every place.</summary>
    [Test] procedure TwoNamesForOneVariable;  end;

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
  UNIT_NAME = 'uPairs.pas';
  SOURCE = 'unit uPairs;^interface^type^ TF = Single;^ TI = Integer;^%s^implementation^%s^end.^';

procedure TDLV312PairsTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'bodies.inc'), 'procedure Q(X: TF);' + LINE_BREAK + 'begin' + LINE_BREAK + ' Foo(X);' + LINE_BREAK + 'end;' + LINE_BREAK, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'heads.inc'), 'procedure H(X: Single);' + LINE_BREAK, TEncoding.ASCII);
end;

procedure TDLV312PairsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The edits as sorted `line:col`; empty when the answer has no list. }
function TDLV312PairsTest.Edits(const pFile, pPlace: string; pIndex: Boolean; out pText: string): string;
begin
  Result:= '';
  var At: TArray<string>:= pPlace.Split([':']);
  var Args: TArray<string>:= ['rename', '--kind', 'param', '--in', pFile, '--line', At[0], '--col', At[1], '--to', 'Neu', '--json'];
  if pIndex then Args:= Args + ['--db', TPath.Combine(FWork, 'p.sqlite'), '--library-db', 'none'];
  var Ran: TDLRunResult:= TDLEngine.Run(Args, FWork);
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

procedure TDLV312PairsTest.Check(const pSource: string; pIndex, pRefused: Boolean);
begin
  var Lines: TArray<string>:= pSource.Split(['^']);
  var Marks: TStringList:= TStringList.Create;
  try
    Marks.Sorted:= True;
    for var L: Integer:= 0 to High(Lines) do
      while Lines[L].Contains(MARK) do
      begin
        Marks.Add(Format('%d:%d', [L + 1, Pos(MARK, Lines[L])]));
        Lines[L]:= Lines[L].Remove(Pos(MARK, Lines[L]) - 1, 1);
      end;
    var FileName: string:= TPath.Combine(FWork, UNIT_NAME);
    TFile.WriteAllText(FileName, string.Join(LINE_BREAK, Lines), TEncoding.ASCII);
    if pIndex then TDLEngine.Run(['index', FileName, '--db', TPath.Combine(FWork, 'p.sqlite'), '--library-db', 'none'], FWork);
    Assert.IsTrue(Marks.Count > 0, 'no place is marked');
    var Wanted: string:= if pRefused then '' else string.Join(' ', Marks.ToStringArray);
    for var Place: string in Marks do
    begin
      var Text: string;
      Assert.AreEqual(Wanted, Edits(FileName, Place, pIndex, Text), Format('from %s: %s', [Place, Text]));
      if pRefused then Assert.Contains(Text, 'refused', Format('from %s', [Place]));
    end;
  finally
    Marks.Free;
  end;
end;

procedure TDLV312PairsTest.Together(const pHeads, pBodies: string);
begin
  Check(Format(SOURCE, [pHeads, pBodies]), False, False);
end;

procedure TDLV312PairsTest.OnlyTheTypesTell(pIndex: Boolean);
begin
  Check(Format(SOURCE, ['procedure P(~X: Single); overload;^procedure P(X: Integer); overload;',
    'procedure P(X: TI);^begin^end;^procedure P(~X: TF);^begin^ Foo(~X);^end;']), pIndex, not pIndex);
end;

procedure TDLV312PairsTest.Neither(const pHeads, pBodies: string);
begin
  Check(Format(SOURCE, [pHeads, pBodies]), False, True);
end;

procedure TDLV312PairsTest.FromTheIncludeFile;
begin
  var Text: string;
  Assert.AreEqual('', Edits(TPath.Combine(FWork, 'bodies.inc'), '1:13', False, Text), Text);
  Assert.Contains(Text, 'refused');
end;

{ The unit after one `lint-all --fix` with these rules; pText is what the run said. }
function TDLV312PairsTest.Fixed(const pSource, pRules: string; out pText: string): string;
begin
  var FileName: string:= TPath.Combine(FWork, UNIT_NAME);
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  if pSource <> '' then TFile.WriteAllText(FileName, pSource.Replace('^', LINE_BREAK), TEncoding.ASCII);
  TDLEngine.Run(['index', FileName, '--db', Db, '--library-db', 'none'], FWork);
  var Ran: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--jobs', '1', '--enable', pRules, '--rule', pRules, '--fix', '--apply',
    '--no-compile-gate', '--no-backup'], FWork);
  pText:= Ran.Both;
  Result:= TFile.ReadAllText(FileName);
end;

procedure TDLV312PairsTest.FixWritesBothOrNone;
begin
  var Said: string;
  var Text: string:= Fixed(Format(SOURCE, ['procedure P(const Theta: TF); overload;^procedure P(const Theta, Radius: Single); overload;^procedure R(Hidden: Single);^' +
    'procedure Q(X: Single);^function G(Handle: Single): Single; stdcall;', 'function G(Handle: Single): Single; stdcall; external ''a.dll'';^procedure P(const Theta: TF);^begin^end;^procedure P(const Theta, Radius: TF);^begin^end;^{$IFDEF NONE}^procedure R(Hidden: TF);^' +
    'begin^end;^{$ENDIF}^{$I bodies.inc}']), 'param-name-prefix', Said);
  Assert.DoesNotContain(Text, ' Radius: Single', Said);
  Assert.DoesNotContain(Text, ' Radius: TF', Said);
  Assert.AreEqual<Integer>(2, Length(Text.Split(['(Hidden: '])) - 1, Text + Said);
  Assert.Contains(Text, 'Q(X: Single)', Said);
  Assert.AreEqual<Integer>(2, Length(Text.Split(['G(pHandle: Single)'])) - 1, Text + Said);
end;

procedure TDLV312PairsTest.RenameWaitsForTheRepairOfALine;
const
  RULES = 'param-name-prefix,manual-min-max';
begin
  var Said: string;
  var Text: string:= Fixed('unit uPairs;^interface^uses^  System.Math;^function Pick(availNodes: Integer): Integer;^implementation^' +
    'function Pick(availNodes: Integer): Integer;^var^  numChild: Integer;^begin^  numChild := Random(5) + 1;^  if numChild > availNodes then^' +
    '    numChild := availNodes;^  Result := numChild;^end;^end.^', RULES, Said);
  Assert.Contains(Text, 'Min(', Text + Said);
  Assert.DoesNotContain(Text, 'pAvailNodes', Text + Said);
  Assert.Contains(Said, 'deferred', 'the run says that the rename waits');
  Text:= Fixed('', RULES, Said);
  Assert.Contains(Text, 'pAvailNodes', Text + Said);
  Assert.DoesNotContain(Text.Replace('pAvailNodes', ''), 'availNodes', True, Text + Said);
end;

procedure TDLV312PairsTest.TwoRenamesOnOneLine;
begin
  var Said: string;
  var Text: string:= Fixed(Format(SOURCE, ['function P(First, Second: Single): Single;', 'function P(First, Second: TF): TF;^begin^ Result:= First + Second * First;^end;']),
    'param-name-prefix', Said);
  Assert.Contains(Text, 'P(pFirst, pSecond: Single)', Said);
  Assert.Contains(Text, 'P(pFirst, pSecond: TF)', Said);
  Assert.Contains(Text, 'pFirst + pSecond * pFirst;', Said);
end;

procedure TDLV312PairsTest.TwoNamesForOneVariable;
begin
  var Said: string;
  var Text: string:= Fixed(Format(SOURCE, ['function P(someValue: Single): Single;', 'function P(someValue: TF): TF;^begin^ Result:= someValue + SOMEVALUE;^end;']),
    'param-name-prefix,local-var-casing,identifier-case-mismatch', Said);
  var Prefixed: Integer:= Length(Text.Split(['pSomeValue'])) - 1;
  Assert.IsTrue((Prefixed = 0) or (Prefixed = 4), Text + Said);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV312PairsTest);

end.