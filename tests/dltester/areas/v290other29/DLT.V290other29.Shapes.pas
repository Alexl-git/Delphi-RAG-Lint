unit DLT.V290other29.Shapes;

/// <summary>2.9: shapes that rules of older units did not see (a product assigned to Result, Move from an open array, a second
/// free by the finally around, a public method that frees a field, SQL text in a string list, Writeln in any
/// spelling) and shapes they reported falsely (a goto into a loop, an element of a nested array, a handle closed by an anonymous
/// method, an empty value that releases what a variable held, one Exit under two rule ids).</summary>
/// <remarks>Each case is a source and the lines the rule must report; '-' stands for none. Category v290other29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test.</summary>
  [TestFixture]
  [Category('v290other29')]
  TDLTV290OtherTest = class
  strict private
    FWork: string;
    function LintedLines(const pSource, pRule: string; pNarrow: Boolean = True): string;
    function InBody(const pBody, pRule: string): string;
  public
    /// <summary>Makes the work folder and a lint configuration that switches the rules of this test on.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>overflow-before-widening: Result has the type of the function around it.</summary>
    /// <param name="pText">The routine, ~ for a line break; line 1 of it is line 5 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Result', 'function F(A, B: Integer): Int64;~begin~  Result := A * B;~end;|7', '|')]
    [TestCase('Method', 'type TBox = class function F(A, B: Integer): Int64; end;~function TBox.F(A, B: Integer): Int64;~begin~  Result := A * B;~end;|8', '|')]
    [TestCase('Narrow', 'function F(A, B: Integer): Integer;~begin~  Result := A * B;~end;|-', '|')]
    [TestCase('WideOperand', 'function F(A: Int64; B: Integer): Int64;~begin~  Result := A * B;~end;|-', '|')]
    [TestCase('OuterResult', 'function F(A, B: Integer): Int64;~  procedure G;~  begin~    Result := A * B;~  end;~begin~  G;~end;|8', '|')]
    [TestCase('InnerResult', 'function F(A, B: Integer): Int64;~  function G: Integer;~  begin~    Result := A * B;~  end;~begin~  Result := G;~end;|-', '|')]
    [TestCase('AnonymousResult', 'function F(A, B: Integer): Int64;~var G: TFunc<Integer>;~begin~  G := function: Integer~    begin~      Result := A * B;~    end;~  Result := G();~end;|-', '|')]
    procedure ProductIntoResult(const pText, pLines: string);
    /// <summary>memory-op-count-exceeds-buffer: the source of a Move does not matter.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('OpenArray', 'procedure P(const A: array of Byte);~var B: array[0..15] of Byte;~begin~  Move(A[0], B, 32);~end;|8', '|')]
    [TestCase('Dereferenced', 'procedure P(A: PByte);~var B: array[0..15] of Byte;~begin~  Move(A^, B, 32);~end;|8', '|')]
    [TestCase('Fits', 'procedure P(const A: array of Byte);~var B: array[0..15] of Byte;~begin~  Move(A[0], B, 16);~end;|-', '|')]
    [TestCase('IntoTheOpenArray', 'procedure P(var A: array of Byte);~var B: array[0..15] of Byte;~begin~  Move(B, A[0], 32);~end;|-', '|')]
    procedure MoveCount(const pText, pLines: string);
    /// <summary>double-free: freed in an except part that raises again, and by the finally around it.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Reraise', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      L.Free;~      raise;~    end;~  finally~    L.Free;~  end;~end;|13', '|')]
    [TestCase('InHandler', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      on E: EConvertError do~      begin~        L.Free;~        raise;~      end;~    end;~  finally~    FreeAndNil(L);~  end;~end;|15', '|')]
    [TestCase('NoRaise', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      L.Free;~      L := nil;~    end;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('Nilled', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      L.Free;~      L := nil;~      raise;~    end;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('FreeAndNil', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      FreeAndNil(L);~      raise;~    end;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('OtherObject', 'procedure P(A: TObject);~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      L.Add(''x'');~    except~      A.Free;~      raise;~    end;~  finally~    L.Free;~  end;~end;|-', '|')]
    [TestCase('RaiseInTheTry', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    L.Add(''x'');~  except~    L.Free;~    raise;~  end;~  L.Free;~end;|-', '|')]
    [TestCase('NilledOnTheWay', 'procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  try~    try~      try~        L.Add(''x'');~      except~        L.Free;~        raise;~      end;~    except~      L := nil;~      raise;~    end;~  finally~    L.Free;~  end;~end;|-', '|')]
    procedure FreedTwiceOnTheWayOut(const pText, pLines: string);
    /// <summary>field-free-without-nil: a public method of an interface class has more callers than the destructor of its unit.</summary>
    /// <param name="pPlace">Visibility of the method that frees.</param>
    /// <param name="pInImplementation">The class stands in the implementation section.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Public', 'public,False,16')]
    [TestCase('Private', 'private,False,-')]
    [TestCase('Protected', 'protected,False,-')]
    [TestCase('ClassOfTheImplementation', 'public,True,-')]
    procedure FreedByMethod(const pPlace: string; pInImplementation: Boolean; const pLines: string);
    /// <summary>sql-update-delete-without-where and sql-select-star: SQL text that goes into a declared string list.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pRule">The rule.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('DeleteProse', 'procedure P(S: TStrings);~begin~  S.Text := ''Delete from the list below'';~end;|sql-update-delete-without-where|-', '|')]
    [TestCase('DeleteFrom', 'procedure P(S: TStrings);~begin~  S.Text := ''DELETE FROM ORDERS '';~end;|sql-update-delete-without-where|7', '|')]
    [TestCase('Update', 'procedure P(S: TStringList);~begin~  S.Text := ''update T set A = 1'';~end;|sql-update-delete-without-where|7', '|')]
    [TestCase('Where', 'procedure P(S: TStrings);~begin~  S.Text := ''DELETE FROM ORDERS WHERE ID = 1'';~end;|sql-update-delete-without-where|-', '|')]
    [TestCase('Prose', 'procedure P(S: TStrings);~begin~  S.Text := ''Update available, delete from the list'';~end;|sql-update-delete-without-where|-', '|')]
    [TestCase('OtherType', 'procedure P(S: TMemo);~begin~  S.Text := ''DELETE FROM ORDERS '';~end;|sql-update-delete-without-where|-', '|')]
    [TestCase('Star', 'procedure P(S: TStrings);~begin~  S.Text := ''SELECT * FROM ORDERS'';~end;|sql-select-star|7', '|')]
    [TestCase('StarAdded', 'procedure P(S: TStrings);~begin~  S.Add(''select o.* from ORDERS o'');~end;|sql-select-star|7', '|')]
    [TestCase('Columns', 'procedure P(S: TStrings);~begin~  S.Text := ''SELECT ID FROM ORDERS'';~end;|sql-select-star|-', '|')]
    [TestCase('StarProse', 'procedure P(S: TStrings);~begin~  S.Add(''select files *, then press Enter'');~end;|sql-select-star|-', '|')]
    procedure SqlInStringList(const pText, pRule, pLines: string);
    /// <summary>contradictory-condition: a goto that enters a loop, a branch or a try jumps past the tests before it.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('IntoLoop', 'procedure P(C: Boolean);~label X;~var I: Integer;~begin~  if C then goto X;~  for I := 1 to 3 do~  begin~    X:~    Beep;~  end;~  if C then Beep;~end;|-', '|')]
    [TestCase('IntoBranch', 'procedure P(C, D: Boolean);~label X;~begin~  if C then goto X;~  if D then~  begin~    X:~    Beep;~  end;~  if C then Beep;~end;|-', '|')]
    [TestCase('TwoLevels', 'procedure P(C, D: Boolean);~label X;~var I: Integer;~begin~  if C then goto X;~  if D then~  begin~    for I := 1 to 3 do~    begin~      X:~      Beep;~    end;~    Beep;~  end;~  if C then Beep;~end;|-', '|')]
    [TestCase('NoLabelInside', 'procedure P(C: Boolean);~label X;~var I: Integer;~begin~  if C then goto X;~  for I := 1 to 3 do~    Beep;~  if C then Beep;~  X:~  Beep;~end;|12', '|')]
    [TestCase('Exit', 'procedure P(C: Boolean);~var I: Integer;~begin~  if C then Exit;~  for I := 1 to 3 do~    Beep;~  if C then Beep;~end;|11', '|')]
    procedure GotoInto(const pText, pLines: string);
    /// <summary>nil-comparison: an element of a nested array is an array.</summary>
    /// <param name="pType">Type of the parameter A.</param>
    /// <param name="pTest">What is compared with nil.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Generic', 'TArray<TArray<Integer>>|A[0]|-', '|')]
    [TestCase('Bytes', 'TArray<TBytes>|A[0]|-', '|')]
    [TestCase('Three', 'TArray<TArray<TArray<Integer>>>|A[0][1]|-', '|')]
    [TestCase('OneList', 'TArray<TArray<TArray<Integer>>>|A[0, 1]|-', '|')]
    [TestCase('Objects', 'TArray<TObject>|A[0]|7', '|')]
    [TestCase('InnerObjects', 'TArray<TArray<TObject>>|A[0][1]|7', '|')]
    [TestCase('Alias', 'TRows|A[0]|7', '|')]
    [TestCase('Object', 'TObject|A|7', '|')]
    procedure ElementIsNil(const pType, pTest, pLines: string);
    /// <summary>handle-leak: an anonymous method that hands the handle to a routine may close it.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('HandedOn', 'procedure P;~var H: THandle; Run: TProc;~begin~  H := CreateEvent(nil, True, False, nil);~  Run := procedure begin Watch(H); end;~  Run();~end;|-', '|')]
    [TestCase('Closed', 'procedure P;~var H: THandle; Run: TProc;~begin~  H := CreateEvent(nil, True, False, nil);~  Run := procedure begin CloseHandle(H); end;~  Run();~end;|-', '|')]
    [TestCase('OnlyWaited', 'procedure P;~var H: THandle; Run: TProc;~begin~  H := CreateEvent(nil, True, False, nil);~  Run := procedure begin WaitForSingleObject(H, 10); end;~  Run();~end;|8', '|')]
    [TestCase('NoClosure', 'procedure P;~var H: THandle;~begin~  H := CreateEvent(nil, True, False, nil);~  Watch(H);~end;|8', '|')]
    procedure HandleInClosure(const pText, pLines: string);
    /// <summary>overwrite-before-read: an empty value given to a managed variable releases what it held.</summary>
    /// <param name="pType">Type of the local X.</param>
    /// <param name="pText">The statements; the first is line 8 of the unit.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Interface', 'ImcORDERS|X := Make;~  Use(X);~  X := nil;~  Beep;|-', '|')]
    [TestCase('QualifiedInterface', 'Orders.IOrder|X := Make;~  Use(X);~  X := nil;~  Beep;|-', '|')]
    [TestCase('AnonymousMethod', 'TProc|X := Make;~  Use(X);~  X := nil;~  Beep;|-', '|')]
    [TestCase('GenericAnonymousMethod', 'TFunc<Integer>|X := Make;~  Use(X);~  X := nil;~  Beep;|-', '|')]
    [TestCase('Variant', 'OleVariant|X := Make;~  Use(X);~  X := Unassigned;~  Beep;|-', '|')]
    [TestCase('Text', 'string|X := Make;~  Use(X);~  X := '''';~  Sleep(9);|-', '|')]
    [TestCase('TextBeforeTheNext', 'string|X := Make;~  Use(X);~  X := '''';~  Sleep(9);~  X := Make;~  Use(X);|-', '|')]
    [TestCase('TextInLoop', 'string|repeat~    X := '''';~    Sleep(9);~    X := Make;~    Use(X);~  until Done;|-', '|')]
    [TestCase('Array', 'TArray<Integer>|X := Make;~  Use(X);~  X := [];~  Sleep(9);|-', '|')]
    [TestCase('ArrayNil', 'TArray<Integer>|X := Make;~  Use(X);~  X := nil;~  Sleep(9);|-', '|')]
    [TestCase('TextFilledNext', 'string|repeat~    X := '''';~    if Done then X := Make else X := Other;~    Use(X);~  until Done;|9', '|')]
    [TestCase('TypeNotWritten', 'string|var Y := '''';~  if Done then Y := Make else Y := Other;~  Use(Y);|8', '|')]
    [TestCase('TextStillEmpty', 'string|X := '''';~  X := Make;~  Use(X);|8', '|')]
    [TestCase('ArrayStillEmpty', 'TArray<Integer>|X := [];~  X := Make;~  Use(X);|8', '|')]
    [TestCase('TextValue', 'string|X := Make;~  Use(X);~  X := ''a'';~  Beep;|10', '|')]
    [TestCase('Object', 'TObject|X := Make;~  Use(X);~  X := nil;~  Beep;|10', '|')]
    [TestCase('Pointer', 'PInteger|X := Make;~  Use(X);~  X := nil;~  Beep;|10', '|')]
    [TestCase('Number', 'Integer|X := Make;~  Use(X);~  X := 0;~  Beep;|10', '|')]
    [TestCase('Set', 'TBits8|X := Make;~  Use(X);~  X := [];~  Beep;|10', '|')]
    procedure ManagedStore(const pType, pText, pLines: string);
    /// <summary>nil-check-after-dereference: a call that may give the variable a new value stands between the use and the test.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('NestedVar', 'procedure P(L: TStringList);~  procedure Fill(var X: TStringList);~  begin~    X := nil;~  end;~begin~  L.Clear;~  Fill(L);~  if L = nil then Exit;~end;|-', '|')]
    [TestCase('UnitVar', 'procedure Fill(out X: TStringList);~begin~  X := nil;~end;~procedure P(L: TStringList);~begin~  L.Clear;~  Fill(L);~  if L = nil then Exit;~end;|-', '|')]
    [TestCase('SecondParameter', 'procedure Fill(N: Integer; var X: TStringList);~begin~  X := nil;~end;~procedure P(L: TStringList);~begin~  L.Clear;~  Fill(1, L);~  if L = nil then Exit;~end;|-', '|')]
    [TestCase('ByValue', 'procedure Show(X: TStringList);~begin~  X.Clear;~end;~procedure P(L: TStringList);~begin~  L.Clear;~  Show(L);~  if L = nil then Exit;~end;|13', '|')]
    [TestCase('NoCall', 'procedure P(L: TStringList);~begin~  L.Clear;~  if L = nil then Exit;~end;|8', '|')]
    procedure TestedAfterCall(const pText, pLines: string);
    /// <summary>The query rules of an except part see its later handlers and its else.</summary>
    /// <param name="pHandlers">What stands behind the first handler; its first line is line 12 of the unit.</param>
    /// <param name="pRule">The rule.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('ElseSwallows', 'else~    Beep;|bare-except|12', '|')]
    [TestCase('ElseBehindTheSecond', 'on E: EAbort do Beep;~  else Beep;|bare-except|13', '|')]
    [TestCase('ElseRaises', 'else raise;|bare-except|-', '|')]
    [TestCase('ElseEndsInRaise', 'else~    Beep;~    raise;|bare-except|-', '|')]
    [TestCase('ElseBlockRaises', 'else begin Beep; raise; end;|bare-except|-', '|')]
    [TestCase('ElseRaisesItsOwn', 'else raise EAbort.Create(''x'');|bare-except|-', '|')]
    [TestCase('ElseMayRaise', 'else if Done then raise;|bare-except|-', '|')]
    [TestCase('ElseShows', 'else Application.HandleException(nil);|bare-except|-', '|')]
    [TestCase('ElseEmptyIsNotBare', 'else~    ;|bare-except|-', '|')]
    [TestCase('ElseBehindTheRoot', 'on E: Exception do Beep;~  else Beep;|bare-except|-', '|')]
    [TestCase('ElseEmptyBehindTheRoot', 'on E: SysUtils.Exception do Beep;~  else ;|empty-except|-', '|')]
    [TestCase('NoElse', 'on E: EAbort do Beep;|bare-except|-', '|')]
    [TestCase('ElseEmpty', 'else|empty-except|12', '|')]
    [TestCase('ElseSemicolon', 'else ;|empty-except|12', '|')]
    [TestCase('ElseEmptyBlock', 'else begin end;|empty-except|12', '|')]
    [TestCase('ElseNotEmpty', 'else Beep;|empty-except|-', '|')]
    [TestCase('SecondEmpty', 'on E: EOSError do ;|empty-on-handler|12', '|')]
    [TestCase('SecondReraise', 'on E: EAbort do raise E;|reraise-loses-stack|12', '|')]
    [TestCase('SecondNested', 'on E: EAbort do~    try Beep; except on EAbort do Beep; end;|nested-try-except|13', '|')]
    [TestCase('ElseNested', 'else~    try Beep; except on EAbort do Beep; end;|nested-try-except|13', '|')]
    procedure LaterHandlers(const pHandlers, pRule, pLines: string);
    /// <summary>writeln-in-source: every spelling of the name.</summary>
    /// <param name="pText">The routine.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('Spellings', 'procedure P;~begin~  WriteLn(''a'');~  Writeln(''b'');~  writeln(''c'');~end;|7 8 9', '|')]
    [TestCase('TextFile', 'procedure P(var F: TextFile);~begin~  Writeln(F, ''b'');~end;|-', '|')]
    procedure WritelnSpelling(const pText, pLines: string);
    /// <summary>An Exit at the end of a routine is one line under one id; needless-exit takes it when the other rule is off or when it alone is asked for.</summary>
    [Test] procedure OneIdPerExit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: overflow-before-widening
// positive-control: memory-op-count-exceeds-buffer
// positive-control: double-free
// positive-control: field-free-without-nil
// positive-control: sql-update-delete-without-where
// positive-control: sql-select-star
// positive-control: contradictory-condition
// positive-control: nil-comparison
// positive-control: handle-leak
// positive-control: writeln-in-source
// positive-control: needless-exit
// positive-control: overwrite-before-read
// positive-control: nil-check-after-dereference
// positive-control: bare-except
// positive-control: empty-except
// positive-control: empty-on-handler
// positive-control: reraise-loses-stack
// positive-control: nested-try-except
const
  HEAD = 'unit U;~interface~uses System.SysUtils, System.Classes, Winapi.Windows;~implementation~';
  NO_LINES = '-';
  RULE_EXIT = 'needless-exit';
  RULE_TAIL = 'redundant-continue-exit';
  ENABLED = '"nil-comparison", "writeln-in-source", "sql-select-star", "handle-leak", "field-free-without-nil", ' +
    '"needless-exit"';
  CLASS_TEXT = 'type~  TBox = class~  private~    FStream: TStream;~  %s~    procedure Close;~  public~    destructor Destroy; override;~  end;~';
  CLASS_BODY = 'procedure TBox.Close;~begin~  FStream.Free;~end;~destructor TBox.Destroy;~begin~  Close;~  inherited;~end;~end.~';
  TAIL_EXITS = 'procedure P;~begin~  Beep;~  Exit;~end;~function F: Integer;~begin~  Result := 1;~  Exit(Result);~end;';

procedure TDLTV290OtherTest.Setup;
begin
  FWork:= TDLWorkDir.New('v290other29');
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), Format('{"enabled": [%s]}', [ENABLED]), TEncoding.ASCII);
end;

procedure TDLTV290OtherTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV290OtherTest.LintedLines(const pSource, pRule: string; pNarrow: Boolean): string;
begin
  var Source: string:= TPath.Combine(FWork, 'U.pas');
  TFile.WriteAllText(Source, pSource.Replace('~', #13#10), TEncoding.ASCII);
  var Args: TArray<string>:= ['lint', Source, '--library-db', 'none', '--json', '--config', TPath.Combine(FWork, 'lint.json'),
    '--rules-dir', TDLPaths.Repo('rules')];
  if pNarrow then Args:= Args + ['--rule', pRule];
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(Args, FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  { the order of the findings is not what this area tests }
  var Numbers: TArray<Integer>:= nil;
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then Numbers:= Numbers + [Item.StartLine];
  TArray.Sort<Integer>(Numbers);
  Result:= '';
  for var Number: Integer in Numbers do Result:= Trim(Result + ' ' + Number.ToString);
  if Result = '' then Result:= NO_LINES;
end;

function TDLTV290OtherTest.InBody(const pBody, pRule: string): string;
begin
  Result:= LintedLines(HEAD + pBody + '~end.~', pRule);
end;

procedure TDLTV290OtherTest.ProductIntoResult(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'overflow-before-widening'));
end;

procedure TDLTV290OtherTest.MoveCount(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'memory-op-count-exceeds-buffer'));
end;

procedure TDLTV290OtherTest.FreedTwiceOnTheWayOut(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'double-free'));
end;

procedure TDLTV290OtherTest.FreedByMethod(const pPlace: string; pInImplementation: Boolean; const pLines: string);
begin
  var Text: string:= Format(CLASS_TEXT, [pPlace]);
  Text:= if pInImplementation then 'implementation~' + Text else Text + 'implementation~';
  Assert.AreEqual(pLines, LintedLines('unit U;~interface~uses System.Classes;~' + Text + CLASS_BODY, 'field-free-without-nil'));
end;

procedure TDLTV290OtherTest.SqlInStringList(const pText, pRule, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, pRule));
end;

procedure TDLTV290OtherTest.GotoInto(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'contradictory-condition'));
end;

procedure TDLTV290OtherTest.ElementIsNil(const pType, pTest, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(Format('procedure P(const A: %s);~begin~  if %s = nil then Beep;~end;', [pType, pTest]), 'nil-comparison'));
end;

procedure TDLTV290OtherTest.HandleInClosure(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'handle-leak'));
end;

procedure TDLTV290OtherTest.WritelnSpelling(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'writeln-in-source'));
end;

procedure TDLTV290OtherTest.TestedAfterCall(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody(pText, 'nil-check-after-dereference'));
end;

procedure TDLTV290OtherTest.LaterHandlers(const pHandlers, pRule, pLines: string);
begin
  Assert.AreEqual(pLines, InBody('procedure P(Done: Boolean);~begin~  try~    Beep;~  except~    on E: EConvertError do~      Beep;~  ' + pHandlers + '~  end;~end;', pRule));
end;

procedure TDLTV290OtherTest.ManagedStore(const pType, pText, pLines: string);
begin
  Assert.AreEqual(pLines, InBody('procedure P;~var X: ' + pType + ';~begin~  ' + pText + '~end;', 'overwrite-before-read'));
end;

procedure TDLTV290OtherTest.OneIdPerExit;
begin
  var Source: string:= HEAD + TAIL_EXITS + '~end.~';
  Assert.AreEqual('8', LintedLines(Source, RULE_TAIL, False), 'redundant-continue-exit keeps the plain Exit');
  Assert.AreEqual('13', LintedLines(Source, RULE_EXIT, False), 'needless-exit keeps Exit(Result) only');
  Assert.AreEqual('8 13', LintedLines(Source, RULE_EXIT), 'asked for alone it reports both');
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), Format('{"enabled": [%s], "disabled": ["%s"]}', [ENABLED, RULE_TAIL]), TEncoding.ASCII);
  Assert.AreEqual('8 13', LintedLines(Source, RULE_EXIT, False), 'the other rule is off');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290OtherTest);

end.
