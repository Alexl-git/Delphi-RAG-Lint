unit DLT.V210tailse.Tails;

/// <summary>2.1 tails of lane TAILS21E. N30B: a var section emptied by fixes and followed by a nested routine (or a
/// const/type section) kept its bare `var` header, which Delphi rejects (E2029 Identifier expected).</summary>
/// <remarks>The positive control is a class whose `var` field section is legally empty before a method: the applier must
/// leave that `var` alone while it fixes a loop elsewhere in the unit. The build check passes as SKIPPED without
/// rsvars.bat (TFix.Compiles).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per tail plus its positive control.</summary>
  [TestFixture]
  [Category('v210tailse')]
  TDLV210TailsETest = class
  public
    /// <summary>N30B: both counters of a routine converted, a nested function follows the var section: the emptied
    /// `var` goes, the unit builds and a further pass changes nothing.</summary>
    [Test] procedure EmptiedVarBeforeNestedFunctionIsDropped;
    /// <summary>N30B: an emptied var section followed by a local const section loses its `var`.</summary>
    [Test] procedure EmptiedVarBeforeConstIsDropped;
    /// <summary>Positive control: a legal bare `var` in a class body (before a method) is kept while a loop elsewhere
    /// in the unit is fixed.</summary>
    [Test] procedure ClassBareVarBeforeMethodIsKept;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common;

/// <summary>Writes pLines as pName.pas into a new work folder.</summary>
/// <param name="pName">Unit name (and file base name).</param>
/// <param name="pLines">The unit's source lines.</param>
/// <param name="pWork">Out: the work folder; the caller drops it.</param>
/// <returns>The path of the unit.</returns>
function WriteUnit(const pName: string; const pLines: array of string; out pWork: string): string;
begin
  pWork:= TDLWorkDir.New('v210tailse');
  Result:= TPath.Combine(pWork, pName + '.pas');
  TDLWorkDir.WriteAsciiCrlf(Result, string.Join(sLineBreak, pLines) + sLineBreak);
end;

/// <summary>One `lint --fix --apply` pass over a unit.</summary>
/// <param name="pPath">The unit.</param>
/// <param name="pWork">The work folder (the engine's cwd).</param>
/// <returns>The unit text after the pass.</returns>
function FixPass(const pPath, pWork: string): string;
begin
  TDLEngine.Run(['lint', '--in', pPath, '--fix', '--apply', '--no-backup'], pWork);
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

/// <summary>Asserts no `var` header stands alone before a section keyword or a statement part.</summary>
/// <param name="pText">Unit text.</param>
procedure AssertNoBareVar(const pText: string);
begin
  Assert.IsFalse(TRegEx.IsMatch(pText, '(?mi)^\s*var\s*\r?\n(\s*\r?\n)*\s*(begin|function|procedure|const|type)\b'),
    'a bare var before a section:' + sLineBreak + pText);
end;

procedure TDLV210TailsETest.EmptiedVarBeforeNestedFunctionIsDropped;
begin
  var Work: string;
  var Path: string:= WriteUnit('E41Nested', ['unit E41Nested;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Both(const L, M: TStringList): Integer;', '', 'implementation', '',
    'function Both(const L, M: TStringList): Integer;', 'var', '  I: Integer;', '  J: Integer;',
    '  function Twice(const S: string): Integer;', '  begin', '    Result := 2 * Length(S);', '  end;', 'begin',
    '  Result := 0;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Twice(L[I]);',
    '  for J := 0 to M.Count - 1 do', '    Result := Result + Twice(M[J]);', 'end;', '', 'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.Contains(Txt, 'for var LItem in L do', 'first loop rewritten:' + sLineBreak + Txt);
    Assert.Contains(Txt, 'for var LItem in M do', 'second loop rewritten:' + sLineBreak + Txt);
    AssertNoBareVar(Txt);
    Assert.Contains(Txt, 'function Twice(const S: string): Integer;', 'the nested function stays:' + sLineBreak + Txt);
    AssertBuilds(Work, 'E41Nested', Txt);
    Assert.AreEqual(Txt, FixPass(Path, Work), 'a second fix pass changes nothing');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV210TailsETest.EmptiedVarBeforeConstIsDropped;
begin
  var Work: string;
  var Path: string:= WriteUnit('E41Const', ['unit E41Const;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'function Both(const L, M: TStringList): Integer;', '', 'implementation', '',
    'function Both(const L, M: TStringList): Integer;', 'var', '  I: Integer;', '  J: Integer;',
    'const', '  CStep = 2;', 'begin',
    '  Result := 0;', '  for I := 0 to L.Count - 1 do', '    Result := Result + CStep * Length(L[I]);',
    '  for J := 0 to M.Count - 1 do', '    Result := Result + CStep * Length(M[J]);', 'end;', '', 'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.Contains(Txt, 'for var LItem in M do', 'second loop rewritten:' + sLineBreak + Txt);
    AssertNoBareVar(Txt);
    AssertBuilds(Work, 'E41Const', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: EmptiedVarBeforeNestedFunctionIsDropped
procedure TDLV210TailsETest.ClassBareVarBeforeMethodIsKept;
begin
  var Work: string;
  var Path: string:= WriteUnit('E41Class', ['unit E41Class;', '', 'interface', '', 'uses', '  System.Classes;', '',
    'type', '  TFoo = class', '  private', '  var', '    procedure X;', '  end;', '',
    'function Total(const L: TStringList): Integer;', '', 'implementation', '',
    'procedure TFoo.X;', 'begin', 'end;', '',
    'function Total(const L: TStringList): Integer;', 'var', '  I: Integer;', '  K: Integer;', 'begin',
    '  K := 1;', '  Result := K;', '  for I := 0 to L.Count - 1 do', '    Result := Result + Length(L[I]);', 'end;', '',
    'end.'], Work);
  try
    var Txt: string:= FixPass(Path, Work);
    Assert.Contains(Txt, 'for var LItem in L do', 'the loop is rewritten (the applier ran):' + sLineBreak + Txt);
    Assert.IsTrue(TRegEx.IsMatch(Txt, '(?m)^  private\r?\n  var\r?\n    procedure X;'),
      'the class keeps its legal bare var:' + sLineBreak + Txt);
    AssertBuilds(Work, 'E41Class', Txt);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TailsETest);

end.
