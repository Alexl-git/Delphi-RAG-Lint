unit DLT.V312msg.LooseFile;

/// <summary>`lint` on one file that no project and no index knows: what a new user reads, and what --fix --apply may write (2.12).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The findings come first, one plain note follows. A repair that no project build can prove is compiled in its own unit;
  /// where that is not possible only a repair that changes no code is written.</summary>
  [TestFixture]
  [Category('v312msg')]
  TDLTV312msgLooseFileTest = class
  strict private
    FFx: TC4Fx;
    procedure PutUnit(const pUses, pBody: string);
    function Fix(const pMore: TArray<string>): TC4Res;
  public
    /// <summary>An empty scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>With stdout and stderr on one pipe the first line is a finding and the last one the note; no line about edges.</summary>
    [Test] procedure Lint_FindingsFirstThenOneNote;
    /// <summary>A message shows a name as the source writes it.</summary>
    [Test] procedure Message_KeepsTheSpellingOfTheName;
    /// <summary>A repair after which the unit does not compile is not written: exit 1, the file is the same, the error is shown.</summary>
    [Test] procedure Fix_ThatBreaksTheUnitIsNotWritten;
    /// <summary>A repair after which it compiles is written, and the result says that only the unit was compiled.</summary>
    [Test] procedure Fix_ThatCompilesIsWritten;
    /// <summary>The unit does not compile by itself: a needless comment goes, a variable stays, the result says why, and the
    /// exit code is 1 because not everything was repaired (0 before 2.16).</summary>
    [Test] procedure Fix_OfAUnitThatDoesNotCompile_ChangesNoCode;
    /// <summary>Without a compiler it is the same.</summary>
    [Test] procedure Fix_WithoutACompiler_ChangesNoCode;
    /// <summary>--no-compile-gate writes all and says that nothing was compiled and where the backup is.</summary>
    [Test] procedure Fix_NoCompileGate_WritesAndSaysSo;
    /// <summary>font-replace builds nothing and says so.</summary>
    [Test] procedure FontReplace_SaysNotCompiled;
    /// <summary>SameCode: comments, white space and letter case do not count; strings, directives and pairs of signs do.</summary>
    [TestCase('comment', 'a := 1; // x|a := 1;|True', '|')]
    [TestCase('brace', 'a {x} := 1;|a:=1;|True', '|')]
    [TestCase('letter case', 'BEGIN End|begin end|True', '|')]
    [TestCase('string', 'a := ''X'';|a := ''x'';|False', '|')]
    [TestCase('comment sign in a string', 'a := ''//b'';|a := ''//c'';|False', '|')]
    [TestCase('directive', '{$R+} a|a|False', '|')]
    [TestCase('other directive', '(*$R+*) a|(*$R-*) a|False', '|')]
    [TestCase('pair of signs', 'a >= b|a > = b|False', '|')]
    [TestCase('word gone', 'var a, b: T;|var a: T;|False', '|')]
    [TestCase('words joined', 'a b|ab|False', '|')]
    procedure SameCode_LooksAtTheProgram(const pOld, pNew: string; pSame: Boolean);
    /// <summary>The name in quotes of a message takes the spelling of the line; another word of the line does not count.</summary>
    [Test] procedure NameAsWritten_TakesTheSpellingOfTheLine;
    /// <summary>SameCode reads a string of several lines as one token.</summary>
    [Test] procedure SameCode_TextBlock;
  end;

implementation

uses
  DLT.T4ds3.Common,
  DRagLint.Core.CodeTokens,
  System.SysUtils;

const
  NL           = #13#10;
  NAME         = 'uLoose.pas';
  VARIABLE     = 'Unneeded';
  COMMENT_LINE = '  // N := N + 2;';
  NOTE         = 'checked without an index';

procedure TDLTV312msgLooseFileTest.Setup;
begin
  FFx:= TC4Fx.Create('v312msgLoose');
end;

procedure TDLTV312msgLooseFileTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ A unit with one needless variable and one line of code in a comment. }
procedure TDLTV312msgLooseFileTest.PutUnit(const pUses, pBody: string);
begin
  FFx.Put(NAME, 'unit uLoose;' + NL + 'interface' + NL + pUses + 'procedure Go(var N: Integer);' + NL + 'implementation' + NL +
    'procedure Go(var N: Integer);' + NL + 'var' + NL + '  ' + VARIABLE + ': Integer;' + NL + 'begin' + NL + COMMENT_LINE + NL + pBody + NL + 'end;' + NL + 'end.' + NL);
end;

function TDLTV312msgLooseFileTest.Fix(const pMore: TArray<string>): TC4Res;
begin
  var Args: TArray<string>:= ['lint', FFx.P(NAME), '--enable', 'commented-out-code', '--fix', '--apply'];
  Args:= Args + pMore;
  Result:= FFx.Run(Args);
end;

procedure TDLTV312msgLooseFileTest.Lint_FindingsFirstThenOneNote;
begin
  PutUnit('', '  N := N + 1;');
  FFx.Put('.drag-lint.json', '{ "indexes": { "sections": [] } }'); { an installed engine has a manifest: no line about a missing one }
  var Lines: TArray<string>:= TT43.ViaCmd(FFx, ['lint', FFx.P(NAME)], True).Trim.Split([#10]);
  Assert.IsTrue(Length(Lines) >= 4, string.Join(#10, Lines));
  { which settings count is said first, then the findings }
  Assert.Contains(Lines[0], 'loaded defaults from', string.Join(#10, Lines));
  Assert.Contains(Lines[1], NAME, string.Join(#10, Lines));
  Assert.Contains(Lines[High(Lines)], NOTE, string.Join(#10, Lines));
  Assert.Contains(Lines[High(Lines) - 1], 'finding(s)', string.Join(#10, Lines));
  Assert.DoesNotContain(string.Join(#10, Lines), 'edges:');
end;

procedure TDLTV312msgLooseFileTest.Message_KeepsTheSpellingOfTheName;
begin
  FFx.Put('uFree.pas', 'unit uFree;' + NL + 'interface' + NL + 'procedure Go;' + NL + 'implementation' + NL + 'uses System.Classes;' + NL + 'procedure Go;' + NL + 'var' + NL +
    '  MyList: TStringList;' + NL + 'begin' + NL + '  MyList := TStringList.Create;' + NL + '  MyList.Add(''x'');' + NL + '  MyList.Free;' + NL + 'end;' + NL + 'end.' + NL);
  var R: TC4Res:= FFx.Run(['lint', FFx.P('uFree.pas'), '--rule', 'unprotected-object-free']);
  Assert.Contains(R.Out, 'Object MyList is created', False, R.Out);
  FFx.Put('uFree.pas', FFx.Text('uFree.pas').Replace('  MyList.Free;', '  if Assigned(MyList) then MyList.Clear;'));
  R:= FFx.Run(['lint', FFx.P('uFree.pas'), '--rule', 'nil-check-after-dereference']);
  Assert.Contains(R.Out, 'MyList is dereferenced', False, R.Out);
end;

procedure TDLTV312msgLooseFileTest.Fix_ThatBreaksTheUnitIsNotWritten;
begin
  { the unit has an InRange of its own, with one parameter: the call that manual-inrange writes does not compile }
  FFx.Put(NAME, 'unit uLoose;' + NL + 'interface' + NL + 'function InRange(N: Integer): Boolean;' + NL + 'procedure Go(var N: Integer);' + NL + 'implementation' + NL +
    'uses System.Math;' + NL + 'function InRange(N: Integer): Boolean;' + NL + 'begin' + NL + '  Result := N > 0;' + NL + 'end;' + NL + 'procedure Go(var N: Integer);' + NL +
    'begin' + NL + '  if (N >= 1) and (N <= 9) then N := 0;' + NL + 'end;' + NL + 'end.' + NL);
  var Before: string:= FFx.Text(NAME);
  var R: TC4Res:= Fix(['--enable', 'manual-inrange']);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.Contains(R.Out, 'E2034', R.Out);
  Assert.Contains(R.Out, 'Nothing was written', R.Out);
  Assert.AreEqual(Before, FFx.Text(NAME), 'the file');
end;

procedure TDLTV312msgLooseFileTest.Fix_ThatCompilesIsWritten;
begin
  PutUnit('', '  N := N + 1;');
  var R: TC4Res:= Fix([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'compiled by itself before and after', R.Out);
  Assert.Contains(R.Out, 'no project was built', R.Out);
  Assert.DoesNotContain(FFx.Text(NAME), VARIABLE);
  Assert.DoesNotContain(FFx.Text(NAME), COMMENT_LINE);
end;

procedure TDLTV312msgLooseFileTest.Fix_OfAUnitThatDoesNotCompile_ChangesNoCode;
begin
  PutUnit('uses uNowhereToBeFound;' + NL, '  N := N + 1;');
  var R: TC4Res:= Fix([]);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.Contains(R.Out, 'not compiled: no project known; backup: ', R.Out);
  Assert.Contains(R.Out, 'not-compiled=1', R.Out);
  Assert.Contains(R.Out, 'uNowhereToBeFound', 'the reason: ' + R.Out);
  Assert.Contains(FFx.Text(NAME), VARIABLE);
  Assert.DoesNotContain(FFx.Text(NAME), COMMENT_LINE);
end;

procedure TDLTV312msgLooseFileTest.Fix_WithoutACompiler_ChangesNoCode;
begin
  PutUnit('', '  N := N + 1;');
  var R: TC4Res:= Fix(['--rsvars', FFx.P('none.bat')]);
  Assert.Contains(R.Out, 'there is no compiler', R.Out);
  Assert.Contains(FFx.Text(NAME), VARIABLE);
  Assert.DoesNotContain(FFx.Text(NAME), COMMENT_LINE);
end;

procedure TDLTV312msgLooseFileTest.Fix_NoCompileGate_WritesAndSaysSo;
begin
  PutUnit('uses uNowhereToBeFound;' + NL, '  N := N + 1;');
  var R: TC4Res:= Fix(['--no-compile-gate']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'not compiled: no project known (--no-compile-gate); backup: ' + FFx.P(NAME) + '.bak', R.Out);
  Assert.DoesNotContain(FFx.Text(NAME), VARIABLE);
end;

procedure TDLTV312msgLooseFileTest.FontReplace_SaysNotCompiled;
begin
  FFx.Put('uForm.dfm', 'object MyForm: TMyForm' + NL + '  Font.Name = ''Tahoma''' + NL + 'end' + NL);
  FFx.Put('uForm.pas', 'unit uForm;' + NL + 'interface' + NL + 'uses Vcl.Forms;' + NL + 'type' + NL + '  TMyForm = class(TForm)' + NL + '  end;' + NL + 'implementation' + NL + '{$R *.dfm}' + NL + 'end.' + NL);
  var R: TC4Res:= FFx.Run(['font-replace', '--root', FFx.Work, '--from', 'Tahoma', '--to', 'Segoe UI', '--apply']);
  Assert.Contains(FFx.Text('uForm.dfm'), 'Segoe UI', 'control, it was written: ' + R.Out);
  Assert.Contains(R.Out, 'not compiled: this command builds nothing', R.Out);
end;

procedure TDLTV312msgLooseFileTest.SameCode_LooksAtTheProgram(const pOld, pNew: string; pSame: Boolean);
begin
  Assert.AreEqual(pSame, SameCode(pOld, pNew));
  Assert.AreEqual(pSame, SameCode(pNew, pOld), 'the other way round');
end;

procedure TDLTV312msgLooseFileTest.NameAsWritten_TakesTheSpellingOfTheLine;
const
  ASKED = 'Object "i" may be leaked';
begin
  Assert.AreEqual('Object "I" may be leaked', NameAsWritten(ASKED, '  if Assigned(I) then // i'), False);
  Assert.AreEqual(ASKED, NameAsWritten(ASKED, '  Items := 1;'), False);
  Assert.AreEqual('no name', NameAsWritten('no name', 'No Name'), False);
  Assert.AreEqual('Self.Items', SpellingIn('High(Self.Items)', 'self.items'), False);
end;

procedure TDLTV312msgLooseFileTest.SameCode_TextBlock;
const
  QUOTES = '''''''';
begin
  var Block: string:= 'a := ' + QUOTES + NL + '  // It''s text' + NL + '  ' + QUOTES + ';';
  Assert.IsTrue(SameCode(Block, Block + ' // end'));
  Assert.IsFalse(SameCode(Block, Block.Replace('// It', '// it')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312msgLooseFileTest);

end.
