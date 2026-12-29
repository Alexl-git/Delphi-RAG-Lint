unit DLT.V313index.ForInRows;

/// <summary>find-callees leaves out the rows of a for-in over an array: nobody wrote those calls.</summary>
/// <remarks>GetEnumerator, MoveNext and Current of a class are calls and stay. Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V313index.CommonUQ;

type
  /// <summary>Routines with a for-in over an array and one over a class.</summary>
  [TestFixture]
  [Category('v313index')]
  TForInRowsTest = class(TIndexUQTest)
  public
    /// <summary>Writes and indexes the unit.</summary>
    [Setup] procedure Setup; override;
    /// <summary>The written call and the built-in Length are listed, the for-in rows are not.</summary>
    /// <param name="pJson">'--json' or ''.</param>
    [Test]
    [TestCase('Text', '')]
    [TestCase('Json', '--json')]
    procedure Array_NotListed(const pJson: string);
    /// <summary>--all lists them, as before 2.13.</summary>
    [Test] procedure All_ListsThem;
    /// <summary>A routine with nothing else calls nothing: exit code 1.</summary>
    [Test] procedure OnlyALoop_CallsNothing;
    /// <summary>Control: the enumerator of a class is listed.</summary>
    [Test] procedure Class_IsListed;
  end;

implementation

uses
  DLT.Engine;

const
  LOOPS = 'unit uLoop;|interface|type|  TBag = class|    function GetEnumerator: TBag;|    function MoveNext: Boolean;|    function GetCurrent: Integer;|' +
    '    property Current: Integer read GetCurrent;|  end;|procedure Use(const pText: string);|procedure OverArray;|procedure OnlyLoop;|procedure OverBag(pBag: TBag);|' +
    'implementation|function TBag.GetEnumerator: TBag; begin Result:= Self; end;|function TBag.MoveNext: Boolean; begin Result:= False; end;|' +
    'function TBag.GetCurrent: Integer; begin Result:= 0; end;|procedure Use(const pText: string); begin end;|' +
    'procedure OverArray;|var|  Names: array of string;|  N: string;|begin|  if Length(Names) = 0 then Exit;|  for N in Names do Use(N);|end;|' +
    'procedure OnlyLoop;|var|  Names: array of string;|  N: string;|begin|  for N in Names do ;|end;|' +
    'procedure OverBag(pBag: TBag);|var|  I: Integer;|begin|  for I in pBag do ;|end;|end.';
  FOR_IN = '@intrinsic.ForIn.';

procedure TForInRowsTest.Setup;
begin
  inherited Setup;
  Write('src\uLoop.pas', LOOPS);
  Index;
end;

procedure TForInRowsTest.Array_NotListed(const pJson: string);
begin
  var Args: TArray<string>:= ['find-callees', '--qname', 'uLoop.OverArray', '--db', Path('idx.sqlite')];
  if pJson <> '' then Args:= Args + [pJson];
  var Answer: TDLRunResult:= Run(Args);
  Assert.AreEqual(0, Answer.ExitCode);
  Assert.Contains(Answer.StdOut, 'uLoop.Use');
  Assert.Contains(Answer.StdOut, 'Length');
  Assert.IsFalse(Answer.StdOut.Contains(FOR_IN), Answer.StdOut);
end;

procedure TForInRowsTest.All_ListsThem;
begin
  var Said: string:= Run(['find-callees', '--qname', 'uLoop.OverArray', '--all', '--db', Path('idx.sqlite')]).StdOut;
  for var Member: string in TArray<string>.Create('GetEnumerator', 'MoveNext') do
    Assert.Contains(Said, FOR_IN + Member);
end;

procedure TForInRowsTest.OnlyALoop_CallsNothing;
begin
  var Answer: TDLRunResult:= Run(['find-callees', '--qname', 'uLoop.OnlyLoop', '--db', Path('idx.sqlite')]);
  Assert.AreEqual(1, Answer.ExitCode, Answer.StdOut);
  Assert.Contains(Answer.StdOut, '0 callee(s)');
end;

procedure TForInRowsTest.Class_IsListed;
begin
  var Said: string:= Run(['find-callees', '--qname', 'uLoop.OverBag', '--db', Path('idx.sqlite')]).StdOut;
  Assert.Contains(Said, 'uLoop.TBag.GetEnumerator');
  Assert.Contains(Said, 'uLoop.TBag.MoveNext');
end;

initialization
  TDUnitX.RegisterTestFixture(TForInRowsTest);

end.
