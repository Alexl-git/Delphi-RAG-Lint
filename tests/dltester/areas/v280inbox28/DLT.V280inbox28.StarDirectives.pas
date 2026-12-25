unit DLT.V280inbox28.StarDirectives;

/// <summary>Compiler directives in the paren-asterisk spelling choose the branch like those in braces.</summary>
/// <remarks>Category v280inbox28. The Control test passes on the engine before the change too.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Indexes one small unit per test and reads which routines are in the index, with their lines.</summary>
  [TestFixture]
  [Category('v280inbox28')]
  TDLTV280StarDirectiveTest = class
  strict private
    FFx: TC4Fx;
    function Symbols: string;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A symbol defined in paren-asterisk form opens its branch; a branch closed in that form stays closed.</summary>
    [Test] procedure StarDirectiveChoosesTheBranch;
    /// <summary>One conditional may mix both spellings, and a switch in the star form answers IFOPT.</summary>
    [Test] procedure StarDirectiveMixesWithBraces;
    /// <summary>Control: a comment that only looks similar, and a directive inside a string, change nothing.</summary>
    [Test] procedure ControlStarCommentIsNoDirective;
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  UNIT_HEAD = 'unit uS;' + EOL + 'interface' + EOL;
  UNIT_TAIL = 'implementation' + EOL + 'end.' + EOL;

procedure TDLTV280StarDirectiveTest.Setup;
begin
  FFx:= TC4Fx.Create('v280inbox28s');
end;

procedure TDLTV280StarDirectiveTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLTV280StarDirectiveTest.Symbols: string;
begin
  var R: TC4Res:= FFx.Run(['index', FFx.P('src'), '--db', FFx.P('a.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
  Result:= FFx.Run(['sql', '--db', FFx.P('a.sqlite'), '--query',
    'select group_concat(name || '':'' || start_line, '' '') from (select name, start_line from symbols where kind = ''procedure'' order by start_line)']).Out;
end;

procedure TDLTV280StarDirectiveTest.StarDirectiveChoosesTheBranch;
begin
  FFx.Put('src\uS.pas', UNIT_HEAD + '(*$DEFINE STARX*)' + EOL + '{$IFDEF STARX}' + EOL + 'procedure Shown;' + EOL + '{$ENDIF}' + EOL +
    '(*$IFDEF NOPE*)' + EOL + 'procedure Hidden;' + EOL + '(*$ELSE*)' + EOL + 'procedure Other;' + EOL + '(*$ENDIF*)' + EOL + UNIT_TAIL);
  var S: string:= Symbols;
  Assert.Contains(S, 'Shown:5 Other:10');
  Assert.IsFalse(S.Contains('Hidden'), S);
end;

procedure TDLTV280StarDirectiveTest.StarDirectiveMixesWithBraces;
begin
  FFx.Put('src\uS.pas', UNIT_HEAD + '(*$IF Defined(NOPE)' + EOL + ' or Defined(NOPE2) *)' + EOL + 'procedure Hidden;' + EOL + '{$ELSE}' + EOL +
    'procedure Other;' + EOL + '{$ENDIF}' + EOL + '(*$R+*)' + EOL + '(*$IFOPT R+*)' + EOL + 'procedure Checked;' + EOL + '{$ENDIF}' + EOL + UNIT_TAIL);
  var S: string:= Symbols;
  Assert.Contains(S, 'Other:7 Checked:11');
  Assert.IsFalse(S.Contains('Hidden'), S);
end;

procedure TDLTV280StarDirectiveTest.ControlStarCommentIsNoDirective;
begin
  FFx.Put('src\uS.pas', UNIT_HEAD + '(* $IFDEF NOPE*)' + EOL + 'procedure One;' + EOL + '(**)' + EOL + 'const S = ''(*$IFDEF NOPE*)'';' + EOL +
    '{ (*$IFDEF NOPE*) }' + EOL + '// (*$IFDEF NOPE*)' + EOL + '(*$HPPEMIT ''{'' *)' + EOL + 'procedure Two;' + EOL + UNIT_TAIL);
  Assert.Contains(Symbols, 'One:4 Two:10');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280StarDirectiveTest);

end.
