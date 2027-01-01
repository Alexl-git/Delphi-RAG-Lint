unit DLT.V230fpfix23a.Rules;

/// <summary>2.3 false-positive fixes (lane FPFIX23A): each rule keeps firing on its true case (positive control)
/// and is silent on the shape that was reported wrongly.</summary>
/// <remarks>Category v230fpfix23a. The case writes its fixture into its own folder, indexes it and removes it.
/// Fixture lines carry a trailing `// tag`; the assertions find the line by tag, not by number.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>missing-begin-end and grouped-declaration false-positive shapes of the 2.2 self LoopZero.</summary>
  [TestFixture]
  [Category('v230fpfix23a')]
  TDLV230FpFix23ATest = class
  public
    /// <summary>missing-begin-end is silent on a body that is Exit / Exit(x) / Continue / Break / raise on the
    /// same line as then / else / do; it still fires on a non-jump body (same line or next line) and on a jump
    /// that sits on the line after the then.</summary>
    [Test] procedure MissingBeginEndSameLineJump;
    /// <summary>grouped-declaration is silent on a grouped routine parameter list (interface and implementation);
    /// it still fires on a grouped var and a grouped field.</summary>
    [Test] procedure GroupedDeclarationParameters;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURE: array[0..36] of string = (
    'unit FpFix;',
    '',
    'interface',
    '',
    'procedure P(A, B: Integer);  // gp-intf',
    '',
    'type',
    '  TRec = class',
    '    FA, FB: Integer;  // gf-field',
    '  end;',
    '',
    'implementation',
    '',
    'procedure P(A, B: Integer);  // gp-impl',
    'var',
    '  I, J: Integer;  // gv-var',
    'begin',
    '  if A > 0 then Exit;  // s-exit',
    '  if A > 1 then raise Exception.Create(''x'');  // s-raise',
    '  while A > 2 do Break;  // s-break',
    '  for I := 1 to 3 do Continue;  // s-continue',
    '  if A > 3 then begin Inc(A); end else Exit;  // s-else-exit',
    '  if A > 4 then Inc(A);  // p-same-line',
    '  if A > 5 then',
    '    Exit;  // p-next-line-jump',
    '  if A > 6 then',
    '    Inc(A);  // p-next-line',
    '  Inc(I);',
    '  for J := 1 to 2 do Inc(A);  // p-for',
    '  while A > 7 do Inc(A);  // p-while',
    '  if A > 8 then Exit(1)  // s-exit-value-dummy',
    '  else Inc(J);  // p-else',
    '  J := I;',
    'end;',
    '',
    'end.',
    '');

function LintFixture(const pRule: string): string;
begin
  var LDir: string:= TDLWorkDir.New('v230fpfix23a');
  try
    var LFile: string:= TPath.Combine(LDir, 'FpFix.pas');
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    TFile.WriteAllText(LFile, string.Join(#13#10, FIXTURE), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), '{"params":{"missing-begin-end":{"bodies":"all"}}}', TEncoding.ASCII); { the bodies are simple }
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    Result:= TDLEngine.Run(['lint', LFile, '--db', LDb, '--enable', pRule], LDir).Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a pRule finding on the fixture line tagged pTag.</summary>
function Hit(const pOut, pRule, pTag: string): Boolean;
begin
  Result:= False;
  var LLine: Integer:= 0;
  for var LIdx: Integer:= 0 to High(FIXTURE) do
    if FIXTURE[LIdx].EndsWith('// ' + pTag) then LLine:= LIdx + 1;
  Assert.IsTrue(LLine > 0, 'fixture tag ' + pTag);
  for var LRow: string in pOut.Split([#10]) do
    if LRow.Contains('FpFix.pas:' + IntToStr(LLine) + ':') and LRow.Contains(' ' + pRule + ':') then Exit(True);
end;

procedure TDLV230FpFix23ATest.MissingBeginEndSameLineJump;
begin
  var LOut: string:= LintFixture('missing-begin-end');
  for var LTag: string in ['s-exit', 's-raise', 's-break', 's-continue', 's-else-exit'] do
    Assert.IsFalse(Hit(LOut, 'missing-begin-end', LTag), 'same-line jump silent (' + LTag + '): ' + LOut);
  for var LTag: string in ['p-same-line', 'p-next-line-jump', 'p-next-line', 'p-for', 'p-while', 'p-else'] do
    Assert.IsTrue(Hit(LOut, 'missing-begin-end', LTag), 'positive control (' + LTag + '): ' + LOut);
end;

procedure TDLV230FpFix23ATest.GroupedDeclarationParameters;
begin
  var LOut: string:= LintFixture('grouped-declaration');
  Assert.IsFalse(Hit(LOut, 'grouped-declaration', 'gp-intf'), 'interface parameter group silent: ' + LOut);
  Assert.IsFalse(Hit(LOut, 'grouped-declaration', 'gp-impl'), 'implementation parameter group silent: ' + LOut);
  Assert.IsTrue(Hit(LOut, 'grouped-declaration', 'gf-field'), 'positive control, grouped field: ' + LOut);
  Assert.IsTrue(Hit(LOut, 'grouped-declaration', 'gv-var'), 'positive control, grouped var: ' + LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230FpFix23ATest);

end.
