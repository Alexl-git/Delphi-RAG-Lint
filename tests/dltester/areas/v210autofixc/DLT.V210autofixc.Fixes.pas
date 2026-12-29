unit DLT.V210autofixc.Fixes;

/// <summary>Autofix defects found by lane N30 and left open (lane 2.1 N30B). Each case writes a unit to a scratch folder,
/// runs `lint --in &lt;unit&gt; --fix --apply --no-backup` (as many passes as the case names) and checks the bytes left
/// behind: the expected text shape, a dcc64 build of the unit, and that one more fix pass changes nothing.</summary>
/// <remarks>D1: two separate fixes that each remove one declaration of one var section (two converted loops, or a converted
/// loop plus an unused-variable fix) leave a bare `var` before `begin` (E2029); the applier drops a `var` header it has
/// left without a declaration. D2: `var I, J: Integer;` with two convertible loops -- the edits of the two fixes clash on
/// the one line, the second is deferred to the next pass, and that pass declined it because the first loop's `LItem` was
/// in the routine; a name used only by an earlier sibling for-in loop is free again. Positive control: a var section that keeps a declaration
/// keeps its `var`. The build check passes as SKIPPED without rsvars.bat (TFix.Compiles).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per defect plus the positive control.</summary>
  [TestFixture]
  [Category('v210autofixc')]
  TDLV210AutofixCTest = class
  public
    /// <summary>D1: `I: Integer;` and `J: Integer;` on rows of their own, both loops converted in ONE pass: the emptied
    /// var section loses its `var` too, the unit builds and a further pass changes nothing.</summary>
    [Test] procedure D1TwoLoopsEmptyVarSectionLosesVar;
    /// <summary>D1: a converted loop counter plus an unused local, both the only declarations: no bare `var`.</summary>
    [Test] procedure D1LoopCounterPlusUnusedLocalLosesVar;
    /// <summary>D2: `var I, J: Integer;` with two loops: both rewritten within two passes (LItem twice, sibling scopes), unit builds,
    /// the third pass changes nothing and the declaration is gone.</summary>
    [Test] procedure D2SharedVarLineBothLoopsRewritten;
    /// <summary>Positive control for D1: a var section that still holds a declaration keeps its `var` header.</summary>
    [Test] procedure D1VarSectionWithRemainingDeclarationKeepsVar;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common;

/// <summary>Writes pLines as pName.pas into a new work folder and applies every fix once.</summary>
/// <param name="pName">Unit name (and file base name).</param>
/// <param name="pLines">The unit's source lines.</param>
/// <param name="pWork">Out: the work folder; the caller drops it.</param>
/// <returns>The path of the unit.</returns>
function WriteUnit(const pName: string; const pLines: array of string; out pWork: string): string;
begin
  pWork:= TDLWorkDir.New('v210afxc');
  Result:= TPath.Combine(pWork, pName + '.pas');
  TDLWorkDir.WriteAsciiCrlf(Result, string.Join(sLineBreak, pLines) + sLineBreak);
end;

/// <summary>One `lint --fix --fix-rule --apply` pass over a unit.</summary>
/// <param name="pPath">The unit.</param>
/// <param name="pWork">The work folder (the engine's cwd).</param>
/// <param name="pRule">The rule asked for; a batch leaves index-loop-to-for-in alone since 2.7.</param>
/// <returns>The unit text after the pass.</returns>
function FixPass(const pPath, pWork: string; const pRule: string = 'index-loop-to-for-in'): string;
begin
  TDLEngine.Run(['lint', '--in', pPath, '--fix', '--fix-rule', pRule, '--apply', '--no-compile-gate', '--no-backup'], pWork);
  Result:= TFile.ReadAllText(pPath);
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

/// <summary>Asserts no `var` header stands alone before a statement part.</summary>
/// <param name="pText">Unit text.</param>
procedure AssertNoBareVar(const pText: string);
begin
  Assert.IsFalse(TRegEx.IsMatch(pText, '(?mi)^\s*var\s*\r?\n(\s*\r?\n)*\s*begin\b'), 'a bare var before begin:' + sLineBreak + pText);
end;

procedure TDLV210AutofixCTest.D1TwoLoopsEmptyVarSectionLosesVar;
begin
  var Work: string;
  var Path: string:= WriteUnit('D1Two', ['unit D1Two;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Both(const L, M: TStringList): Integer;', '', 'implementation', '',
    'function Both(const L, M: TStringList): Integer;', 'var', '  I: Integer;', '  J: Integer;', 'begin',
    '  Result := 0;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);',
    '  for J := 0 to M.Count - 1 do', '    Result := Result + Length(M[J]);', 'end;', '', 'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.Contains(Txt, 'for var LItem in L do', 'first loop rewritten:' + sLineBreak + Txt);
    Assert.Contains(Txt, 'for var LItem in M do', 'second loop rewritten:' + sLineBreak + Txt);
    AssertNoBareVar(Txt);
    AssertBuilds(Work, 'D1Two', Txt);
    Assert.AreEqual(Txt, FixPass(Path, Work), 'a second fix pass changes nothing');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210AutofixCTest.D1LoopCounterPlusUnusedLocalLosesVar;
begin
  var Work: string;
  var Path: string:= WriteUnit('D1Unused', ['unit D1Unused;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Total(const L: TStringList): Integer;', '', 'implementation', '',
    'function Total(const L: TStringList): Integer;', 'var', '  I: Integer;', '  Dead: Integer;', 'begin',
    '  Result := 0;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);', 'end;', '', 'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.Contains(Txt, 'for var LItem in L do', 'the loop is rewritten:' + sLineBreak + Txt);
    Txt:= FixPass(Path, Work, 'unused-local');
    AssertNoBareVar(Txt);
    Assert.DoesNotContain(Txt, 'Dead', 'the unused local is gone:' + sLineBreak + Txt);
    AssertBuilds(Work, 'D1Unused', Txt);
    Assert.AreEqual(Txt, FixPass(Path, Work), 'a further fix pass changes nothing');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210AutofixCTest.D2SharedVarLineBothLoopsRewritten;
begin
  var Work: string;
  var Path: string:= WriteUnit('D2Shared', ['unit D2Shared;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Both(const L, M: TStringList): Integer;', '', 'implementation', '',
    'function Both(const L, M: TStringList): Integer;', 'var', '  I, J: Integer;', 'begin',
    '  Result := 0;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);',
    '  for J := 0 to M.Count - 1 do', '    Result := Result + Length(M[J]);', 'end;', '', 'end.'], Work);
  try
    FixPass(Path, Work);
    var Txt: string:= FixPass(Path, Work);
    Assert.IsFalse(TRegEx.IsMatch(Txt, '(?m)^\s*for\s+[IJ]\s*:='), 'both index loops are rewritten:' + sLineBreak + Txt);
    Assert.Contains(Txt, 'for var LItem in L do', 'first loop:' + sLineBreak + Txt);
    Assert.Contains(Txt, 'for var LItem in M do', 'second loop (sibling scope, same name):' + sLineBreak + Txt);
    Assert.IsFalse(TRegEx.IsMatch(Txt, '\b[IJ](, [IJ])?: Integer'), 'the counter declaration is gone:' + sLineBreak + Txt);
    AssertNoBareVar(Txt);
    AssertBuilds(Work, 'D2Shared', Txt);
    Assert.AreEqual(Txt, FixPass(Path, Work), 'the third fix pass changes nothing');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: D1TwoLoopsEmptyVarSectionLosesVar
procedure TDLV210AutofixCTest.D1VarSectionWithRemainingDeclarationKeepsVar;
begin
  var Work: string;
  var Path: string:= WriteUnit('D1Keep', ['unit D1Keep;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Both(const L, M: TStringList): Integer;', '', 'implementation', '',
    'function Both(const L, M: TStringList): Integer;', 'var', '  I: Integer;', '  J: Integer;', '  K: Integer;', 'begin',
    '  K := 1;', '  Result := K;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);',
    '  for J := 0 to M.Count - 1 do', '    Result := Result + Length(M[J]);', 'end;', '', 'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.IsTrue(TRegEx.IsMatch(Txt, '(?m)^var\s*\r?\n\s+K: Integer;'), 'var keeps K:' + sLineBreak + Txt);
    Assert.DoesNotContain(Txt, 'I: Integer', 'the counters are gone:' + sLineBreak + Txt);
    AssertBuilds(Work, 'D1Keep', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210AutofixCTest);

end.
