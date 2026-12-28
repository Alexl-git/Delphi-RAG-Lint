unit DLT.V169allowfix.NonUses;

/// <summary>Guards for `allow --fix-line N --fix-rule R --apply` OUTSIDE a uses clause: the marker of a
/// NEIGHBOURING statement of the same rule must stay byte for byte (lane ALLOW2, question left by ALLOWFIX).</summary>
/// <remarks>Covers: a statement wrapped over two lines followed by another statement's marker; two consecutive
/// single-line statements each with its own marker; a marker on the line after a block end; a marker with its
/// OWN real hash on the first line of a block body below the anchor. A marker with a foreign/stale hash below a
/// block header is NOT guarded: it is indistinguishable from a superseded marker and is moved by design.
/// Category v169allowfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>allow --apply and a neighbouring marker outside uses.</summary>
  [TestFixture]
  [Category('v169allowfix')]
  TDLTV169AllowFixNonUsesTest = class
  strict private
    FWork: string;
    function Allow(const pFile, pNeedle: string; const pRule: string = 'concat-in-loop'): TArray<string>;
    function Prepare(const pName, pBody: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>wrapped two-line statement; the next line is another statement with its own marker.</summary>
    [Test] procedure WrappedThenOtherStatementMarkerKept;
    /// <summary>two consecutive single-line statements, each marked: allowing the first leaves the second.</summary>
    [Test] procedure ConsecutiveStatementMarkerKept;
    /// <summary>a marker on the line after a block end stays.</summary>
    [Test] procedure MarkerAfterBlockEndKept;
    /// <summary>a marker with its own real hash on the first body line below a block header stays.</summary>
    [Test] procedure OwnHashBodyMarkerKept;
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

  RULE = 'concat-in-loop';
  RULE_FOR = 'index-loop-to-for-in'; { reports the line of the "for" }

procedure TDLTV169AllowFixNonUsesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169allowfixnu');
end;

procedure TDLTV169AllowFixNonUsesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV169AllowFixNonUsesTest.Prepare(const pName, pBody: string): string;
begin
  Result:= TPath.Combine(FWork, pName + '.pas');
  TT2a1.Put(Result, Format(HEAD, [pName, pBody.Replace('@OK@', 'dl:ok')]));
end;

function TDLTV169AllowFixNonUsesTest.Allow(const pFile, pNeedle: string; const pRule: string): TArray<string>;
begin
  var L: Integer:= TT2a1.LineOf(TT2a1.GetLines(pFile), pNeedle);
  Assert.AreEqual(0, TDLEngine.Run(['allow', pFile, '--fix-line', IntToStr(L), '--fix-rule', pRule, '--apply'], FWork).ExitCode, 'allow exit');
  Result:= TT2a1.GetLines(pFile);
end;

procedure TDLTV169AllowFixNonUsesTest.WrappedThenOtherStatementMarkerKept;
begin
  var F: string:= Prepare('nuA',
    '  for I := Low(AItems) to High(AItems) do' + sLineBreak +
    '    Str := Str + Format(' + sLineBreak +
    '      '' [%d] %s'', [I, AItems[I]]);' + sLineBreak +
    '  Str := Str + Format(''x%d'', [I]); // @OK@ concat-in-loop@0001 -- REVIEWED x: other');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'Str := Str + Format(');
  var L: Integer:= TT2a1.LineOf(Before, 'Format(''x%d''');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the other statement''s marker must stay byte for byte');
  Assert.IsTrue(After[TT2a1.LineOf(After, 'Str := Str + Format(') - 1].Contains('dl:ok ' + RULE + '@'), 'POSITIVE CONTROL: anchor got a marker');
end;

procedure TDLTV169AllowFixNonUsesTest.ConsecutiveStatementMarkerKept;
begin
  var F: string:= Prepare('nuB',
    '  for I := 1 to 3 do' + sLineBreak +
    '  begin' + sLineBreak +
    '    Str := Str + AItems[0];' + sLineBreak +
    '    Str := Str + AItems[1]; // @OK@ concat-in-loop@0001 -- REVIEWED x: second' + sLineBreak +
    '  end;');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'AItems[0]');
  var L: Integer:= TT2a1.LineOf(Before, 'AItems[1]');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the second statement''s marker must stay byte for byte');
  Assert.IsTrue(After[TT2a1.LineOf(After, 'AItems[0]') - 1].Contains('dl:ok ' + RULE + '@'), 'POSITIVE CONTROL: anchor got a marker');
end;

procedure TDLTV169AllowFixNonUsesTest.MarkerAfterBlockEndKept;
begin
  var F: string:= Prepare('nuC',
    '  for I := Low(AItems) to High(AItems) do' + sLineBreak +
    '  begin' + sLineBreak +
    '    Str := Str + AItems[I];' + sLineBreak +
    '  end;' + sLineBreak +
    '  Str := Str + AItems[0]; // @OK@ concat-in-loop@0001 -- REVIEWED x: after block');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'for I :=', RULE_FOR);
  var L: Integer:= TT2a1.LineOf(Before, 'after block');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the marker after the block end must stay byte for byte');
  Assert.IsTrue(After[TT2a1.LineOf(After, 'for I :=') - 1].Contains('dl:ok ' + RULE_FOR + '@'), 'POSITIVE CONTROL: anchor got a marker');
end;

procedure TDLTV169AllowFixNonUsesTest.OwnHashBodyMarkerKept;
begin
  var F: string:= Prepare('nuD',
    '  for I := Low(AItems) to High(AItems) do' + sLineBreak +
    '  begin' + sLineBreak +
    '    Str := Str + AItems[I];' + sLineBreak +
    '  end;');
  Allow(F, 'Str := Str + AItems[I]');
  var Before: TArray<string>:= TT2a1.GetLines(F);
  var After: TArray<string>:= Allow(F, 'for I :=', RULE_FOR);
  var L: Integer:= TT2a1.LineOf(Before, 'Str := Str + AItems[I]');
  Assert.AreEqual(Before[L - 1], After[L - 1], 'the body marker (own real hash) must stay byte for byte');
  Assert.IsTrue(After[TT2a1.LineOf(After, 'for I :=') - 1].Contains('dl:ok ' + RULE_FOR + '@'), 'POSITIVE CONTROL: anchor got a marker');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169AllowFixNonUsesTest);

end.
