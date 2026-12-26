unit DLT.V280inbox28.CommentBlock;

/// <summary>commented-out-code and a comment of several lines: a plain --fix leaves it and says so, --fix-rule takes it, and text a person
/// wrote is never taken.</summary>
/// <remarks>Category v280inbox28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit with one comment, repaired in its folder.</summary>
  [TestFixture]
  [Category('v280inbox28')]
  TDLTV280CommentBlockTest = class
  strict private
    FFx: TC4Fx;
    procedure PutBlock(const pBlock: string; const pBehind: string = '');
    function Fix(const pMore: TArray<string>): string;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--fix --apply without a rule leaves the block byte for byte and names --fix-rule.</summary>
    [Test] procedure BatchLeavesTheBlock;
    /// <summary>The preview lists the block as possible with the command that takes it.</summary>
    [Test] procedure PreviewShowsTheBlock;
    /// <summary>--fix-rule commented-out-code deletes the block and nothing else.</summary>
    /// <param name="pBlock">The comment; `~` stands for a line break.</param>
    [Test]
    [TestCase('two-calls', '{ Foo(1);~    Foo(2); }', '|')]
    [TestCase('paren-star', '(* X := 1;~     Foo(X); *)', '|')]
    [TestCase('structure', '{ X := 1;~    if X = 1 then~      Foo(2)~    else~      Foo(3);~    for X := 1 to 3 do~    begin~      Foo(X);~    end;~    Foo(9); }', '|')]
    [TestCase('call-over-lines', '{ Foo(1 +~      2);~    Foo(''a note about words''.Length); }', '|')]
    procedure FixRuleTakesTheBlock(const pBlock: string);
    /// <summary>--fix-rule leaves a comment with a line that is not plainly code.</summary>
    /// <param name="pBlock">The comment; `~` stands for a line break.</param>
    [Test]
    [TestCase('prose', '{ Foo(1);~    This call was needed for the old server.~    Foo(2); }', '|')]
    [TestCase('prose-with-semicolon', '{ Foo(1);~    keep this for the old server;~    Foo(2); }', '|')]
    [TestCase('one-word-line', '{ Foo(1);~    Important~    Foo(2); }', '|')]
    [TestCase('line-comment', '{ Foo(1);~    Foo(2); // was needed once~    Foo(3); }', '|')]
    [TestCase('licence', '{ Foo(1);~    Copyright(2001);~    License(MIT);~    Foo(2); }', '|')]
    [TestCase('doc-mark', '{* Foo(1);~    Foo(2); }', '|')]
    [TestCase('doc-mark-star', '(** Foo(1);~    Foo(2); *)', '|')]
    [TestCase('ifdef', '(* Foo(1);~    {$IFDEF OLD}~    Foo(2);~    {$ENDIF}~    Foo(3); *)', '|')]
    [TestCase('nested', '(* Foo(1);~    { Foo(2); }~    Foo(3); *)', '|')]
    [TestCase('nested-other', '{ Foo(1);~    (* Foo(2); *)~    Foo(3); }', '|')]
    [TestCase('marker', '{ Foo(1);~    dl:ok commented-out-code~    Foo(2); }', '|')]
    procedure FixRuleLeavesText(const pBlock: string);
    /// <summary>--fix-rule leaves a block before a declaration: it can be an example that documents it.</summary>
    [Test] procedure FixRuleLeavesDocOfADeclaration;
    /// <summary>Guard, as in 2.7.0: a plain --fix takes a comment of one line.</summary>
    [Test] procedure ControlBatchTakesOneLine;
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  SAMPLE = '{ Foo(1);~    Foo(2); }';
  RULE = 'commented-out-code';

procedure TDLTV280CommentBlockTest.Setup;
begin
  FFx := TC4Fx.Create('v280inbox28c');
end;

procedure TDLTV280CommentBlockTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLTV280CommentBlockTest.PutBlock(const pBlock, pBehind: string);
begin
  var Block: string := pBlock.Replace('~', EOL);
  if Block <> '' then
    Block := '  ' + Block + EOL;
  FFx.Put(SOURCE, 'unit uS;' + EOL + 'interface' + EOL + 'procedure Foo(pX: Integer);' + EOL + 'procedure Run;' + EOL + 'implementation' + EOL +
    'procedure Foo(pX: Integer);' + EOL + 'begin' + EOL + '  Writeln(pX);' + EOL + 'end;' + EOL +
    (if pBehind = '' then '' else Block + pBehind) +
    'procedure Run;' + EOL + 'var' + EOL + '  X: Integer;' + EOL + 'begin' + EOL + '  X := 7;' + EOL + (if pBehind = '' then Block else '') +
    '  Foo(X);' + EOL + 'end;' + EOL + 'end.' + EOL);
end;

function TDLTV280CommentBlockTest.Fix(const pMore: TArray<string>): string;
begin
  var Args: TArray<string> := ['lint-all', '--db', FFx.P('a.sqlite'), '--library-db', 'none', '--rule', RULE, '--enable', RULE, '--fix', '--no-backup',
    '--no-compile-gate'];
  var R: TC4Res := FFx.Run(['index', FFx.P(SOURCE), '--db', FFx.P('a.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
  Args := Args + pMore;
  Result := FFx.Run(Args).Out;
end;

procedure TDLTV280CommentBlockTest.BatchLeavesTheBlock;
begin
  PutBlock(SAMPLE);
  var Before: string := FFx.Text(SOURCE);
  var Log: string := Fix(['--apply']);
  Assert.AreEqual(Before, FFx.Text(SOURCE), Log);
  Assert.Contains(Log, RULE + ': 1 possible fix(es) not written: a comment of several lines may be kept on purpose. --fix-rule ' + RULE);
end;

procedure TDLTV280CommentBlockTest.PreviewShowsTheBlock;
begin
  PutBlock(SAMPLE);
  var Log: string := Fix(['--diff']);
  Assert.Contains(Log, RULE + ' text-may-be-wanted');
  Assert.Contains(Log, '--fix-rule ' + RULE);
end;

procedure TDLTV280CommentBlockTest.FixRuleTakesTheBlock(const pBlock: string);
begin
  PutBlock('');
  var Expected: string := FFx.Text(SOURCE);
  PutBlock(pBlock);
  var Log: string := Fix(['--fix-rule', RULE, '--apply']);
  Assert.AreEqual(Expected, FFx.Text(SOURCE), Log);
end;

procedure TDLTV280CommentBlockTest.FixRuleLeavesText(const pBlock: string);
begin
  PutBlock(pBlock);
  var Before: string := FFx.Text(SOURCE);
  var Log: string := Fix(['--fix-rule', RULE, '--apply']);
  Assert.AreEqual(Before, FFx.Text(SOURCE), Log);
end;

procedure TDLTV280CommentBlockTest.FixRuleLeavesDocOfADeclaration;
begin
  PutBlock(SAMPLE, EOL);
  var Before: string := FFx.Text(SOURCE);
  var Log: string := Fix(['--fix-rule', RULE, '--apply']);
  Assert.AreEqual(Before, FFx.Text(SOURCE), Log);
end;

procedure TDLTV280CommentBlockTest.ControlBatchTakesOneLine;
begin
  PutBlock('');
  var Expected: string := FFx.Text(SOURCE);
  PutBlock('{ Foo(1); }');
  var Log: string := Fix(['--apply']);
  Assert.AreEqual(Expected, FFx.Text(SOURCE), Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CommentBlockTest);

end.