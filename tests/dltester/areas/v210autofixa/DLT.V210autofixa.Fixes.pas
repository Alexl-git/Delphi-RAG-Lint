unit DLT.V210autofixa.Fixes;

/// <summary>Autofix defects F1, F3, F4 and F5 of the v167 LoopZero run on DL itself (lane 2.1 N30). Each case writes a
/// unit to a scratch folder, runs `lint --in &lt;unit&gt; --fix --apply --no-backup` and checks the bytes left behind:
/// the expected text shape AND a dcc64 build of the unit (a dry run proves the plan, never the bytes).</summary>
/// <remarks>F1: the uses insert must see a unit already listed after an entry whose comment holds a semicolon.
/// F3: index-loop-to-for-in declines a TCollection-typed collection (its enumerator yields TCollectionItem, not the
/// default property's type). F4: dropping the counter removes only its own declaration from a line that declares
/// another variable. F5: dropping the counter removes a statement-level inline `var I: Integer;` too. Positive controls:
/// a uses clause without System.Math gets it exactly once; a TStringList Count loop is still rewritten. The build
/// check passes as SKIPPED without rsvars.bat (TFix.Compiles).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per autofix defect plus the positive controls.</summary>
  [TestFixture]
  [Category('v210autofixa')]
  TDLV210AutofixATest = class
  public
    /// <summary>F1: System.Math is already the last entry of a leading-comma uses clause whose first entry carries a
    /// comment with a semicolon; the float-equality fix calls System.Math.SameValue and adds no second System.Math.</summary>
    [Test] procedure F1UsesInsertSeesUnitAfterCommentSemicolon;
    /// <summary>Positive control for F1: the same unit without System.Math gets it inserted exactly once and builds.</summary>
    [Test] procedure F1UsesInsertAddsMissingUnitOnce;
    /// <summary>F3: a Count loop over a TFDParams parameter is left as it is (for-in would yield TCollectionItem).</summary>
    [Test] procedure F3ForInDeclinesTCollection;
    /// <summary>F4: `var I: Integer; N: Integer;` loses only `I: Integer;`; N stays declared and the unit builds.</summary>
    [Test] procedure F4CounterRemovalKeepsSharedLine;
    /// <summary>F5: the statement-level inline `var I: Integer;` of a rewritten loop is removed with it.</summary>
    [Test] procedure F5InlineCounterDeclarationRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common;

/// <summary>Writes pLines as pName.pas into a new work folder, applies the fix of pRule and returns the fixed text.</summary>
/// <param name="pName">Unit name (and file base name).</param>
/// <param name="pRule">The rule asked for; its fix changes a result, so a batch without --fix-rule leaves it (2.7).</param>
/// <param name="pLines">The unit's source lines.</param>
/// <param name="pWork">Out: the work folder; the caller drops it.</param>
/// <param name="pLog">Out: the engine's output.</param>
/// <returns>The unit text after `lint --fix --apply`.</returns>
function FixUnit(const pName, pRule: string; const pLines: array of string; out pWork, pLog: string): string;
begin
  pWork:= TDLWorkDir.New('v210afxa');
  var Path: string:= TPath.Combine(pWork, pName + '.pas');
  TDLWorkDir.WriteAsciiCrlf(Path, string.Join(sLineBreak, pLines) + sLineBreak);
  pLog:= TDLEngine.Run(['lint', '--in', Path, '--fix', '--fix-rule', pRule, '--apply', '--no-compile-gate', '--no-backup'], pWork).Both;
  Result:= TFile.ReadAllText(Path);
end;

/// <summary>Asserts the fixed unit builds with dcc64.</summary>
/// <param name="pWork">The work folder.</param>
/// <param name="pName">Unit name.</param>
/// <param name="pText">The fixed text, shown on failure.</param>
procedure AssertBuilds(const pWork, pName, pText: string);
begin
  var Detail: string;
  Assert.IsTrue(TFix.Compiles(pWork, pName + '.pas', '-B -Q', Detail), 'dcc64: ' + Detail + sLineBreak + pText);
end;

/// <summary>Number of uses-entry lines naming System.Math (a body call `System.Math.SameValue(` is not one).</summary>
/// <param name="pText">Unit text.</param>
/// <returns>The count.</returns>
function MathEntries(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '(?mi)^\s*,?\s*System\.Math\s*([,;{]|//|$)').Count;
end;

// positive-control: F1UsesInsertAddsMissingUnitOnce
procedure TDLV210AutofixATest.F1UsesInsertSeesUnitAfterCommentSemicolon;
begin
  var Work, Log: string;
  var Txt: string:= FixUnit('F1Semi', 'float-equality-comparison', ['unit F1Semi;', '', 'interface', '', 'implementation', '', 'uses',
    '    System.Classes   // dl:unit System.Classes kept; this comment holds a semicolon',
    '  , System.SysUtils',
    '  , System.Math      { SameValue }',
    '  ;', '',
    'function AtUpper(const A, B: Double): Boolean;', 'begin', '  Result := (A > 0) and (A = B);', 'end;', '',
    'function Up(const A: string): string;', 'begin', '  Result := UpperCase(A);', 'end;', '', 'end.'], Work, Log);
  try
    Assert.Contains(Txt, 'System.Math.SameValue(A, B)', 'the float-equality fix ran: ' + Log);
    Assert.AreEqual(1, MathEntries(Txt), 'System.Math listed once in the uses clause:' + sLineBreak + Txt);
    AssertBuilds(Work, 'F1Semi', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210AutofixATest.F1UsesInsertAddsMissingUnitOnce;
begin
  var Work, Log: string;
  var Txt: string:= FixUnit('F1Ins', 'float-equality-comparison', ['unit F1Ins;', '', 'interface', '', 'implementation', '', 'uses',
    '    System.Classes   // dl:unit System.Classes kept; this comment holds a semicolon',
    '  , System.SysUtils',
    '  ;', '',
    'function AtUpper(const A, B: Double): Boolean;', 'begin', '  Result := (A > 0) and (A = B);', 'end;', '',
    'function Up(const A: string): string;', 'begin', '  Result := UpperCase(A);', 'end;', '', 'end.'], Work, Log);
  try
    Assert.Contains(Txt, 'System.Math.SameValue(A, B)', 'the float-equality fix ran: ' + Log);
    Assert.AreEqual(1, MathEntries(Txt), 'System.Math inserted once:' + sLineBreak + Txt);
    AssertBuilds(Work, 'F1Ins', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210AutofixATest.F3ForInDeclinesTCollection;
begin
  var Work, Log: string;
  var Txt: string:= FixUnit('F3Params', 'index-loop-to-for-in', ['unit F3Params;', '', 'interface', '', 'uses', '  FireDAC.Stan.Param;', '',
    'function Count(const AParams: TFDParams): Integer;', '', 'implementation', '',
    'function Count(const AParams: TFDParams): Integer;', 'var', '  I: Integer;', '  P: TFDParam;', 'begin',
    '  Result := 0;',
    '  for I := 0 to AParams.Count - 1 do', '  begin', '    P := AParams.Items[I];',
    '    if P.IsNull then', '      Inc(Result);', '  end;', 'end;', '', 'end.'], Work, Log);
  try
    Assert.DoesNotContain(Txt, 'in AParams do', 'a TFDParams loop stays an index loop:' + sLineBreak + Txt);
    AssertBuilds(Work, 'F3Params', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: F4CounterRemovalKeepsSharedLine
procedure TDLV210AutofixATest.F4CounterRemovalKeepsSharedLine;
begin
  var Work, Log: string;
  var Txt: string:= FixUnit('F4Shared', 'index-loop-to-for-in', ['unit F4Shared;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Total(const L: TStringList): Integer;', '', 'implementation', '',
    'function Total(const L: TStringList): Integer;', 'var I: Integer; N: Integer;', 'begin', '  N := 0;',
    '  for I := 0 to L.Count - 1 do', '    N := N + Length(L[I]);', '  Result := N;', 'end;', '', 'end.'], Work, Log);
  try
    Assert.Contains(Txt, 'for var LItem in L do', 'the TStringList loop is rewritten (positive control): ' + Log);
    Assert.IsTrue(TRegEx.IsMatch(Txt, '(?m)^var\s+N: Integer;'), 'N stays declared on the var line:' + sLineBreak + Txt);
    Assert.IsFalse(TRegEx.IsMatch(Txt, '\bI: Integer'), 'the counter declaration is gone:' + sLineBreak + Txt);
    AssertBuilds(Work, 'F4Shared', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210AutofixATest.F5InlineCounterDeclarationRemoved;
begin
  var Work, Log: string;
  var Txt: string:= FixUnit('F5Inline', 'index-loop-to-for-in', ['unit F5Inline;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Total(const L: TStringList): Integer;', '', 'implementation', '',
    'function Total(const L: TStringList): Integer;', 'begin', '  Result := 0;', '  var I: Integer;',
    '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);', 'end;', '', 'end.'], Work, Log);
  try
    Assert.Contains(Txt, 'for var LItem in L do', 'the loop is rewritten: ' + Log);
    Assert.IsFalse(TRegEx.IsMatch(Txt, '\bvar I: Integer;'), 'the inline counter declaration is gone:' + sLineBreak + Txt);
    AssertBuilds(Work, 'F5Inline', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210AutofixATest);

end.
