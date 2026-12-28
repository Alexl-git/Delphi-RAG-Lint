unit DLT.V171small.AllowHeader;

/// <summary>`allow --fix-line <header> --apply` on a block header (`for ... do`, `if ... then`) leaves the marker of
/// the body statement below it byte for byte, also when that marker carries a foreign or stale hash.</summary>
/// <remarks>Before SMALL171 FindSupersededMarker walked past a header to the first `;`, took the body's marker for
/// the header's superseded one and moved it up (ALLOW2's open case). A header ends the walk like `;`. Positive
/// controls: the header gets its own marker; a wrapped statement (no header) still supersedes its continuation's
/// marker. Category v171small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>allow on a header and the body's marker.</summary>
  [TestFixture]
  [Category('v171small')]
  TDLV171AllowHeaderTest = class
  strict private
    FWork: string;
    function Allow(const pFile, pNeedle: string; const pRule: string = 'concat-in-loop'): TArray<string>;
    function Prepare(const pName, pBody: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`for ... do` + one body statement with a foreign-hash marker: the marker stays on the body.</summary>
    [Test] procedure ForDoBodyMarkerKept;
    /// <summary>`for ... do` + `begin` + body with a foreign-hash marker: the marker stays on the body.</summary>
    [Test] procedure ForDoBeginBodyMarkerKept;
    /// <summary>Positive control: a wrapped statement still supersedes the marker on its continuation line.</summary>
    [Test] procedure WrappedStatementStillSupersedes;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

const
  HEAD = '''
unit %s;
interface
implementation
procedure Build(const AItems: array of string; out AOut: string);
var
  I  : Integer;
  Str: string ;
begin
  Str := '';
%s
  AOut := Str;
end;
end.
''';

  RULE_FOR = 'index-loop-to-for-in'; { reports the line of the or }

procedure TDLV171AllowHeaderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v171allowhdr');
end;

procedure TDLV171AllowHeaderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV171AllowHeaderTest.Prepare(const pName, pBody: string): string;
begin
  Result:= TPath.Combine(FWork, pName + '.pas');
  TT2a1.Put(Result, Format(HEAD, [pName, pBody.Replace('@OK@', 'dl:ok')]));
end;

function TDLV171AllowHeaderTest.Allow(const pFile, pNeedle: string; const pRule: string): TArray<string>;
begin
  var L: Integer:= TT2a1.LineOf(TT2a1.GetLines(pFile), pNeedle);
  Assert.AreEqual(0, TDLEngine.Run(['allow', pFile, '--fix-line', IntToStr(L), '--fix-rule', pRule, '--apply'], FWork).ExitCode, 'allow exit');
  Result:= TT2a1.GetLines(pFile);
end;

procedure TDLV171AllowHeaderTest.ForDoBodyMarkerKept;
begin
  var F: string:= Prepare('hdA',
    '  for I := Low(AItems) to High(AItems) do' + sLineBreak +
    '    Str := Str + AItems[I]; // @OK@ concat-in-loop@0001 -- REVIEWED x: body');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'for I :=', RULE_FOR);
  var L: Integer:= TT2a1.LineOf(Before, 'REVIEWED x: body');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the body''s marker must stay byte for byte');
  var H: string:= After[TT2a1.LineOf(After, 'for I :=') - 1];
  Assert.IsTrue(H.Contains('dl:ok ' + RULE_FOR + '@'), 'POSITIVE CONTROL: the header got a marker');
  Assert.IsFalse(H.Contains('REVIEWED x: body'), 'the header''s marker must not be the body''s');
end;

procedure TDLV171AllowHeaderTest.ForDoBeginBodyMarkerKept;
begin
  var F: string:= Prepare('hdB',
    '  for I := Low(AItems) to High(AItems) do' + sLineBreak +
    '  begin' + sLineBreak +
    '    Str := Str + AItems[I]; // @OK@ concat-in-loop@0001 -- REVIEWED x: body' + sLineBreak +
    '  end;');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'for I :=', RULE_FOR);
  var L: Integer:= TT2a1.LineOf(Before, 'REVIEWED x: body');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the body''s marker must stay byte for byte');
  Assert.IsTrue(After[TT2a1.LineOf(After, 'for I :=') - 1].Contains('dl:ok ' + RULE_FOR + '@'), 'POSITIVE CONTROL: the header got a marker');
end;

procedure TDLV171AllowHeaderTest.WrappedStatementStillSupersedes;
begin
  var F: string:= Prepare('hdC',
    '  for I := Low(AItems) to' + sLineBreak +
    '    High(AItems) do Str := Str + AItems[I]; // @OK@ concat-in-loop@0001 -- REVIEWED x: wrapped');
  var After: TArray<string>:= Allow(F, 'for I :=');
  var L: Integer:= TT2a1.LineOf(After, 'for I :=');
  Assert.IsTrue(After[L - 1].Contains('REVIEWED x: wrapped'), 'POSITIVE CONTROL: the wrapped statement''s marker moved to the anchor');
  Assert.IsFalse(After[L].Contains('dl:ok'), 'and left the continuation line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171AllowHeaderTest);

end.