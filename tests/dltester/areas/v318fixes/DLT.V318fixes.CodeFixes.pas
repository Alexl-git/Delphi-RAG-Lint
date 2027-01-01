unit DLT.V318fixes.CodeFixes;

/// <summary>2.18: an automatic fix never breaks code. Each case is a shape that a fix got wrong in a real unit, with the same shape a
/// fix may take as positive control.</summary>
/// <remarks>Category v318fixes.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit, one rule, `lint-all --fix --apply` in a private folder.</summary>
  [TestFixture]
  [Category('v318fixes')]
  TDLV318CodeFixes = class
  strict private
    FFx: TC4Fx;
    FLog: string;
    FLibrary: string;
    class function UnitOf(const pBody: string): string;
    function Fixed(const pRule, pBody: string): string;
    function FixedPage(const pRule, pPage: string): string;
    procedure Becomes(const pRule, pBody, pExpected: string);
    procedure Stays(const pRule, pBody: string);
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`case N of 1: if A then if B then X; else Y; end`: the else is the one of the case. repeated-else-if-condition took it for
    /// the else of the if, and its fix deleted the else part of the case.</summary>
    [Test] procedure ElseOfACase_RepeatedCondition;
    /// <summary>The same else, and a case with one arm: the if that replaces the case cannot take it.</summary>
    [Test] procedure ElseOfACase_TooFewBranches;
    /// <summary>A chain of // lines goes as a whole or not at all: no line of it is cut out.</summary>
    [Test] procedure LineOfALongerComment;
    /// <summary>The rows below an if or a begin that stood behind other text keep their indent to it.</summary>
    [Test] procedure RowsBelowKeepTheirIndent;
    /// <summary>param-name-prefix finds the body of a generic method: the constraint stands in the class only (E2037).</summary>
    [Test] procedure ParameterOfAConstrainedGeneric;
    /// <summary>A parameter named as a type: `Windows.HWND` in the routine is that type still (E2003).</summary>
    [Test] procedure ParameterNamedAsAType;
    /// <summary>The address of a parameter in a branch that is not compiled here is a use of it too.</summary>
    [Test] procedure AddressInTheOtherBranch;
    /// <summary>const-casing keeps a name of a C header: {$EXTERNALSYM} names it too (E2003).</summary>
    [Test] procedure NameOfACHeader;
    /// <summary>local-field-prefix makes no local named Self or Result: E2004 in a method or a function.</summary>
    [Test] procedure LocalNamedAsTheCompilerDoes;
    /// <summary>A renamed parameter keeps its documentation when the comment stands in a region of its own.</summary>
    [Test] procedure DocTagInARegionIsRenamed;
    /// <summary>const-casing keeps the names of a unit that links an object file: E2065 when the object file uses one.</summary>
    [Test] procedure NameAnObjectFileCanUse;
    /// <summary>unused-unit-in-uses keeps the units of such a unit.</summary>
    [Test] procedure UnitAnObjectFileCanNeed;
    /// <summary>`uses Files` with a Files.pas and a System.Files.pas in the library: the import stays when one of them has the name.</summary>
    [Test] procedure ShortNameOfAScopedUnit;
    /// <summary>unused-public-symbol keeps the heading of a routine that a generic (E2506) or an inline (E2441) body uses.</summary>
    /// <param name="pClass">The heading of the class that uses it.</param>
    /// <param name="pHeading">The heading of its method; a comma stands for a semicolon.</param>
    /// <param name="pMethod">The heading in the implementation.</param>
    /// <param name="pStays">False for the positive control.</param>
    [Test]
    [TestCase('generic class', 'TBox<T> = class;procedure Put;TBox<T>.Put;True', ';')]
    [TestCase('generic method', 'TBox = class;procedure Put<T>;TBox.Put<T>;True', ';')]
    [TestCase('inline method', 'TBox = class;procedure Put, inline;TBox.Put;True', ';')]
    [TestCase('ordinary method', 'TBox = class;procedure Put;TBox.Put;False', ';')]
    procedure HeadingABodyNeeds(const pClass, pHeading, pMethod: string; pStays: Boolean);
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';

procedure TDLV318CodeFixes.Setup;
begin
  FFx := TC4Fx.Create('v318fixesc');
  FLibrary := 'none';
end;

procedure TDLV318CodeFixes.TearDown;
begin
  FreeAndNil(FFx);
end;

{ pBody: the statements of Run; `~` stands for a line break. }
class function TDLV318CodeFixes.UnitOf(const pBody: string): string;
begin
  Result := ('unit uS;~interface~procedure Foo(pX: Integer);~function Run(pN: Integer; pA, pB: Boolean): Integer;~implementation~' +
    'procedure Foo(pX: Integer);~begin~  Writeln(pX);~end;~function Run(pN: Integer; pA, pB: Boolean): Integer;~begin~  Result := 0;~' +
    pBody + '~end;~end.~').Replace('~', EOL);
end;

function TDLV318CodeFixes.Fixed(const pRule, pBody: string): string;
begin
  Result := FixedPage(pRule, UnitOf(pBody));
end;

function TDLV318CodeFixes.FixedPage(const pRule, pPage: string): string;
begin
  FFx.Put(SOURCE, pPage);
  var Indexed: TC4Res := FFx.Run(['index', FFx.P(SOURCE), '--db', FFx.P('a.sqlite'), '--library-db', FLibrary]);
  Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  FLog := FFx.Run(['lint-all', '--db', FFx.P('a.sqlite'), '--library-db', FLibrary, '--rule', pRule, '--enable', pRule, '--fix', '--no-backup',
    '--no-compile-gate', '--apply']).Out;
  Result := FFx.Text(SOURCE);
end;

procedure TDLV318CodeFixes.Becomes(const pRule, pBody, pExpected: string);
begin
  Assert.AreEqual(UnitOf(pExpected), Fixed(pRule, pBody), FLog);
end;

procedure TDLV318CodeFixes.Stays(const pRule, pBody: string);
begin
  Becomes(pRule, pBody, pBody);
end;

procedure TDLV318CodeFixes.ElseOfACase_RepeatedCondition;
const
  RULE = 'repeated-else-if-condition';
begin
  Stays(RULE, '  case pN of~    0: Foo(0);~    1: if pA then~         if pB then~           Result := 1;~  else~    if pA then~      Result := 3;~  end;');
  Stays(RULE, '  case pN of~    0: Foo(0);~    1: if pA then Foo(1) else if pB then Foo(2) else if pA then if pB then Foo(3);~  else~    Foo(4);~  end;');
  Becomes(RULE, '  if pA then~    Foo(1)~  else if pB then~    Foo(2)~  else if pA then~    Foo(3);', '  if pA then~    Foo(1)~  else if pB then~    Foo(2);');
end;

procedure TDLV318CodeFixes.ElseOfACase_TooFewBranches;
const
  RULE = 'case-with-too-few-branches';
begin
  Stays(RULE, '  case pN of~    1:~      if pA then~        if pB then~          Foo(1);~  else~    Foo(2);~  end;');
  Becomes(RULE, '  case pN of~    1:~      if pA then~        if pB then~          Foo(1);~  end;', '  if pN = 1 then~    if pA then~      if pB then~        Foo(1);');
end;

procedure TDLV318CodeFixes.LineOfALongerComment;
const
  RULE = 'commented-out-code';
begin
  Stays(RULE, '  //  if pA then~  //  begin~  //    Foo(1);~  //    Foo(2);~  //  end;~  Foo(3);');
  Assert.Contains(FLog, 'longer comment');
  Stays(RULE, '  // Needed by the old server:~  // Foo(1);~  Foo(3);');
  Becomes(RULE, '  // Foo(1);~  // Result := 2;~  Foo(3);', '  Foo(3);');
  Becomes(RULE, '  // Foo(1);~~  // a note~  Foo(3); // Foo(4);', '~  // a note~  Foo(3);');
end;

procedure TDLV318CodeFixes.RowsBelowKeepTheirIndent;
begin
  Becomes('else-after-exit', '  if pA then~    Exit~  else if pB then begin~    Foo(1);~    Foo(2);~  end else begin~    Foo(3);~  end;~  Foo(4);',
    '  if pA then~    Exit;~  if pB then begin~    Foo(1);~    Foo(2);~  end else begin~    Foo(3);~  end;~  Foo(4);');
  Becomes('else-after-exit', '  if pA then~    Exit~  else Foo(1 +~    2);~  Foo(4);', '  if pA then~    Exit;~  Foo(1 +~  2);~  Foo(4);');
  Becomes('case-with-too-few-branches', '  case pN of~    1: begin~      Foo(1);~    end;~  end;~  Foo(4);',
    '  if pN = 1 then~    begin~      Foo(1);~    end;~  Foo(4);');
end;

procedure TDLV318CodeFixes.DocTagInARegionIsRenamed;
const
  PAGE = 'unit uS;~interface~type~  TThing = class~  public~    {$REGION ''Documentation''}~    ///'#9'<param name="%0:s">It.</param>~    {$ENDREGION}~' +
    '    procedure Put(%0:s: Integer);~    /// <param name="%0:s">It.</param>~    procedure Get(%0:s: Integer);~  end;~implementation~' +
    'procedure TThing.Put(%0:s: Integer);~begin~  Writeln(%0:s);~end;~procedure TThing.Get(%0:s: Integer);~begin~  Writeln(%0:s);~end;~end.~';
begin
  Assert.AreEqual(Format(PAGE, ['pItem']).Replace('~', EOL), FixedPage('param-name-prefix', Format(PAGE, ['Item']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.ParameterOfAConstrainedGeneric;
const
  { Two has two headings with a parameter of one name: each goes with its own body, in one run }
  PAGE = 'unit uS;~interface~type~  TLazy<K: class, constructor; V> = class~    function One<T: class, constructor; U>(%0:s: T): T;~' +
    '    function Two<T: class, constructor>(%0:s: T): T; overload;~    function Two<T>(%0:s: T; %1:s: Integer): T; overload;~  end;~implementation~' +
    'function TLazy<K, V>.One<T, U>(%0:s: T): T;~begin~  Result := %0:s;~end;~function TLazy<K, V>.Two<T>(%0:s: T): T;~begin~  Result := %0:s;~end;~' +
    'function TLazy<K, V>.Two<T>(%0:s: T; %1:s: Integer): T;~begin~  Writeln(%1:s);~  Result := %0:s;~end;~end.~';
begin
  Assert.AreEqual(Format(PAGE, ['pItem', 'pCount']).Replace('~', EOL), FixedPage('param-name-prefix', Format(PAGE, ['item', 'count']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.ParameterNamedAsAType;
const
  PAGE = 'unit uS;~interface~uses Windows;~procedure Show(%0:s: HWND);~implementation~procedure Show(%0:s: HWND);~var~  Active: Windows.HWND;~' +
    'begin~  Active := %0:s;~  Writeln(Active);~end;~end.~';
begin
  Assert.AreEqual(Format(PAGE, ['pHWnd']).Replace('~', EOL), FixedPage('param-name-prefix', Format(PAGE, ['hWnd']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.AddressInTheOtherBranch;
const
  PAGE = 'unit uS;~interface~procedure Show(const %0:s);~implementation~procedure Show(const %0:s);~begin~  {$IFDEF CPU64BITS}~' +
    '  Writeln(PInt64(@%0:s)^);~  {$ELSE}~  Writeln(PInteger(@%0:s)^);~  {$ENDIF}~end;~end.~';
begin
  Assert.AreEqual(Format(PAGE, ['pKey']).Replace('~', EOL), FixedPage('param-name-prefix', Format(PAGE, ['key']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.NameOfACHeader;
const
  PAGE = 'unit uS;~interface~const~  %0:s = 1;~  {$EXTERNALSYM FMTID_Link}~  %1:s = 2;~implementation~end.~';
begin
  Assert.AreEqual(Format(PAGE, ['FMTID_Link', 'FMTID_AUDIO']).Replace('~', EOL),
    FixedPage('const-casing', Format(PAGE, ['FMTID_Link', 'FMTID_Audio']).Replace('~', EOL)), FLog);
  Assert.Contains(FLog, 'belongs to a C header');
end;

procedure TDLV318CodeFixes.LocalNamedAsTheCompilerDoes;
const
  PAGE = 'unit uS;~interface~function Half(pX: Integer): Integer;~implementation~function Half(pX: Integer): Integer;~var~  %0:s: Integer;~' +
    'begin~  %0:s := pX div 2;~  Exit(%0:s);~end;~end.~';
begin
  for var Name: string in ['FResult', 'FSelf'] do
  begin
    var Before: string := Format(PAGE, [Name]).Replace('~', EOL);
    Assert.AreEqual(Before, FixedPage('local-field-prefix', Before), FLog);
    Assert.Contains(FLog, 'the compiler declares');
  end;
  Assert.AreEqual(Format(PAGE, ['Part']).Replace('~', EOL), FixedPage('local-field-prefix', Format(PAGE, ['FPart']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.HeadingABodyNeeds(const pClass, pHeading, pMethod: string; pStays: Boolean);
const
  HEADING = 'function Half(pX: Integer): Integer;~';
  PAGE = 'unit uS;~interface~type~  %0:s~  public~    %1:s;~  end;~%3:simplementation~' + HEADING +
    'begin~  Result := pX div 2;~end;~procedure %2:s;~begin~  Writeln(Half(4));~end;~end.~';
begin
  var Method: string := pHeading.Replace(',', ';');
  var Before: string := Format(PAGE, [pClass, Method, pMethod, HEADING]).Replace('~', EOL);
  var Expected: string := if pStays then Before else Format(PAGE, [pClass, Method, pMethod, '']).Replace('~', EOL);
  Assert.AreEqual(Expected, FixedPage('unused-public-symbol', Before), FLog);
end;

procedure TDLV318CodeFixes.NameAnObjectFileCanUse;
const
  PAGE = 'unit uS;~interface~implementation~const~  %0:s: array[0..1] of Integer = (1, 2);~%1:s~procedure Run;~begin~  Writeln(%0:s[0]);~end;~' +
    'initialization~  Run;~end.~';
begin
  for var Link: string in ['{$L sort.obj}', '(*$LINK sort.obj*)'] do
  begin
    var Linked: string := Format(PAGE, ['rNums', Link]).Replace('~', EOL);
    Assert.AreEqual(Linked, FixedPage('const-casing', Linked), FLog);
    Assert.Contains(FLog, 'links an object file');
  end;
  { the unit that uses it links one }
  var Alone: string := Format(PAGE, ['rNums', '']).Replace('~', EOL);
  FFx.Put('uL.pas', 'unit uL;~interface~uses uS;~{$L sort.obj}~implementation~end.~'.Replace('~', EOL));
  var Indexed: TC4Res := FFx.Run(['index', FFx.P('uL.pas'), '--db', FFx.P('a.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  Assert.AreEqual(Alone, FixedPage('const-casing', Alone), FLog);
  FFx.Put('uL.pas', 'unit uL;~interface~uses uS;~implementation~end.~'.Replace('~', EOL));
  Assert.AreEqual(Format(PAGE, ['RNums', '{$L-}']).Replace('~', EOL), FixedPage('const-casing', Format(PAGE, ['rNums', '{$L-}']).Replace('~', EOL)), FLog);
end;

procedure TDLV318CodeFixes.ShortNameOfAScopedUnit;
const
  PAGE = 'unit uS;~interface~%0:sprocedure Run;~implementation~procedure Run;~begin~  Writeln(%1:s);~end;~end.~';
  ENTRY = 'uses~  Files;~';
begin
  FFx.Put('Files.pas', 'unit Files;~interface~function OldOne: Integer;~implementation~function OldOne: Integer;~begin~  Result := 1;~end;~end.~'.Replace('~', EOL));
  FFx.Put('System.Files.pas', 'unit System.Files;~interface~function NewOne: Integer;~implementation~function NewOne: Integer;~begin~  Result := 1;~end;~end.~'.Replace('~', EOL));
  for var Name: string in ['Files.pas', 'System.Files.pas'] do
  begin
    var Indexed: TC4Res := FFx.Run(['index', FFx.P(Name), '--db', FFx.P('lib.sqlite'), '--library-db', 'none']);
    Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  end;
  FLibrary := FFx.P('lib.sqlite');
  for var Used: string in ['OldOne', 'NewOne'] do
  begin
    var Needed: string := Format(PAGE, [ENTRY, Used]).Replace('~', EOL);
    Assert.AreEqual(Needed, FixedPage('unused-unit-in-uses', Needed), FLog);
  end;
  Assert.DoesNotContain(FixedPage('unused-unit-in-uses', Format(PAGE, [ENTRY, '1']).Replace('~', EOL)), 'Files', FLog);
end;

procedure TDLV318CodeFixes.UnitAnObjectFileCanNeed;
const
  PAGE = 'unit uS;~interface~%0:sprocedure Run;~implementation~%1:s~procedure Run;~begin~  Writeln(1);~end;~end.~';
  ENTRY = 'uses~  Files;~';
begin
  FFx.Put('Files.pas', 'unit Files;~interface~function OldOne: Integer;~implementation~function OldOne: Integer;~begin~  Result := 1;~end;~end.~'.Replace('~', EOL));
  var Indexed: TC4Res := FFx.Run(['index', FFx.P('Files.pas'), '--db', FFx.P('a.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  var Linked: string := Format(PAGE, [ENTRY, '{$L sort.obj}']).Replace('~', EOL);
  Assert.AreEqual(Linked, FixedPage('unused-unit-in-uses', Linked), FLog);
  Assert.Contains(FLog, 'links an object file');
  Assert.DoesNotContain(FixedPage('unused-unit-in-uses', Format(PAGE, [ENTRY, '{$L-}']).Replace('~', EOL)), 'Files', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318CodeFixes);

end.
