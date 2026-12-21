unit DLT.V210tailsh.RuleTails;

/// <summary>2.1 rule tails (lane TAILS21H): concat-in-loop sees `S := S + A + B` chains, and doc-drift resolves
/// `raise TFoo.MakeError(..)` to the factory's declared result class. Each keeps firing on its true case.</summary>
/// <remarks>Category v210tailsh. Every case writes its fixture into its own folder, indexes it and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Rule tails of the 2.1 wave, second batch.</summary>
  [TestFixture]
  [Category('v210tailsh')]
  TDLV210TailsHTest = class
  public
    /// <summary>concat-in-loop fires on a chained accumulation (`S := S + A + B`, three and four operands) and stays
    /// silent on numeric sums, a rebuilt-each-pass string and a prepend; the two-operand form still fires.</summary>
    [Test] procedure ConcatInLoopChain;
    /// <summary>doc-drift takes `raise TFoo.MakeError(..)` as the factory's declared result class, not TFoo; a
    /// constructor call still means its own class and a cref of another class still fires.</summary>
    [Test] procedure DocDriftRaiseClassFactory;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  { fixture line numbers the assertions name }
  CIL_TWO        = 14; { All:= All + S }
  CIL_THREE      = 21; { All:= All + S + ',' }
  CIL_FOUR       = 28; { All:= All + S + ', ' + S }
  CIL_NUM_LIT    = 35; { N:= N + 1 + K }
  CIL_NUM_VARS   = 42; { Total:= Total + A + B, all Integer }
  CIL_FRESH      = 52; { Line:= ''; Line:= Line + S + ',' }
  CIL_PREPEND    = 60; { All:= S + All }
  DRIFT_FACTORY  = 18; { cref ETailRefusal, raise TTailFactory.MakeError(..) }
  DRIFT_OTHER    = 22; { cref ETailOther, raise TTailFactory.MakeError(..) }
  DRIFT_CTOR     = 26; { cref ETailRefusal, raise ETailRefusal.Create(..) }

function FixtureCil: TArray<string>;
begin
  Result:= [
    'unit TailCil;',
    '',
    'interface',
    '',
    'procedure Two(AList: TArray<string>);',
    'procedure Three(AList: TArray<string>);',
    'procedure Four(AList: TArray<string>);',
    '',
    'implementation',
    '',
    'procedure Two(AList: TArray<string>);',
    'var All: string;',
    'begin',
    '  for var S in AList do All := All + S;',
    '  Writeln(All);',
    'end;',
    '',
    'procedure Three(AList: TArray<string>);',
    'var All: string;',
    'begin',
    '  for var S in AList do All := All + S + '','';',
    '  Writeln(All);',
    'end;',
    '',
    'procedure Four(AList: TArray<string>);',
    'var All: string;',
    'begin',
    '  for var S in AList do All := All + S + '', '' + S;',
    '  Writeln(All);',
    'end;',
    '',
    'procedure NumLit(K: Integer);',
    'var N: Integer;',
    'begin',
    '  for var I := 1 to 3 do N := N + 1 + K;',
    '  Writeln(N);',
    'end;',
    '',
    'procedure NumVars(A, B: Integer);',
    'var Total: Integer;',
    'begin',
    '  for var I := 1 to 3 do Total := Total + A + B;',
    '  Writeln(Total);',
    'end;',
    '',
    'procedure Fresh(AList: TArray<string>);',
    'var Line: string;',
    'begin',
    '  for var S in AList do',
    '  begin',
    '    Line := '''';',
    '    Line := Line + S + '','';',
    '    Writeln(Line);',
    '  end;',
    'end;',
    '',
    'procedure Prepend(AList: TArray<string>);',
    'var All: string;',
    'begin',
    '  for var S in AList do All := S + All;',
    '  Writeln(All);',
    'end;',
    '',
    'end.'];
end;

function FixtureDrift: TArray<string>;
begin
  Result:= [
    'unit TailRaise;',
    '',
    'interface',
    '',
    'uses System.SysUtils;',
    '',
    'type',
    '  /// <summary>Raised for a refused write.</summary>',
    '  ETailRefusal = class(Exception);',
    '  /// <summary>Raised for anything else.</summary>',
    '  ETailOther = class(Exception);',
    '  /// <summary>Builds the errors.</summary>',
    '  TTailFactory = class',
    '    /// <summary>Builds a refusal.</summary>',
    '    class function MakeError(ACode: Integer): ETailRefusal;',
    '  end;',
    '',
    '/// <summary>Writes the value.</summary>',
    '/// <exception cref="ETailRefusal">Raised when ACode is negative.</exception>',
    'procedure ThroughFactory(ACode: Integer);',
    '',
    '/// <summary>Writes the value too.</summary>',
    '/// <exception cref="ETailOther">Raised when ACode is negative.</exception>',
    'procedure WrongCref(ACode: Integer);',
    '',
    '/// <summary>Writes the value three.</summary>',
    '/// <exception cref="ETailRefusal">Raised when ACode is negative.</exception>',
    'procedure ThroughCtor(ACode: Integer);',
    '',
    'implementation',
    '',
    'class function TTailFactory.MakeError(ACode: Integer): ETailRefusal;',
    'begin',
    '  Result := ETailRefusal.CreateFmt(''refused %d'', [ACode]);',
    'end;',
    '',
    'procedure ThroughFactory(ACode: Integer);',
    'begin',
    '  if ACode < 0 then raise TTailFactory.MakeError(ACode);',
    'end;',
    '',
    'procedure WrongCref(ACode: Integer);',
    'begin',
    '  if ACode < 0 then raise TTailFactory.MakeError(ACode);',
    'end;',
    '',
    'procedure ThroughCtor(ACode: Integer);',
    'begin',
    '  if ACode < 0 then raise ETailRefusal.Create(''no'');',
    'end;',
    '',
    'end.'];
end;

/// <summary>Writes pLines as pUnit.pas in a fresh folder, indexes it and runs `lint` (or `lint-all` when pAll) with
/// pExtra; returns the combined output.</summary>
function LintFixture(const pUnit: string; const pLines: TArray<string>; const pExtra: TArray<string>;
  pAll: Boolean = False): string;
begin
  var LDir: string:= TDLWorkDir.New('v210tailsh');
  try
    var LFile: string:= TPath.Combine(LDir, pUnit + '.pas');
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    TFile.WriteAllText(LFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LArgs: TArray<string>:= ['lint', LFile, '--db', LDb];
    if pAll then
      LArgs:= ['lint-all', '--db', LDb];
    Result:= TDLEngine.Run(LArgs + pExtra, LDir).Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a finding of pRule at pUnit.pas line pLine whose text contains pText.</summary>
function Has(const pOut, pUnit: string; pLine: Integer; const pRule: string; const pText: string = ''): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains(pUnit + '.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + pRule + ':') and ((pText = '') or LLine.Contains(pText)) then Exit(True);
end;

procedure TDLV210TailsHTest.ConcatInLoopChain;
begin
  var LOut: string:= LintFixture('TailCil', FixtureCil, ['--rule', 'concat-in-loop']);
  Assert.IsTrue(Has(LOut, 'TailCil', CIL_TWO, 'concat-in-loop'), 'positive control, two operands: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailCil', CIL_THREE, 'concat-in-loop'), 'S := S + A + B: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailCil', CIL_FOUR, 'concat-in-loop'), 'S := S + A + B + C: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_NUM_LIT, 'concat-in-loop'), 'N := N + 1 + K, Integer: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_NUM_VARS, 'concat-in-loop'), 'Total := Total + A + B, Integer: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_FRESH, 'concat-in-loop'), 'string rebuilt each pass: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_PREPEND, 'concat-in-loop'), 'prepend S + All is out of scope: silent: ' + LOut);
end;

procedure TDLV210TailsHTest.DocDriftRaiseClassFactory;
begin
  var LOut: string:= LintFixture('TailRaise', FixtureDrift, ['--rule', 'doc-drift'], True);
  Assert.IsFalse(Has(LOut, 'TailRaise', DRIFT_FACTORY, 'doc-drift', 'never raises'), 'raise TFoo.MakeError(..) raises its result class: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailRaise', DRIFT_OTHER, 'doc-drift', 'never raises'), 'positive control, cref of another class: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailRaise', DRIFT_CTOR, 'doc-drift', 'never raises'), 'raise ETailRefusal.Create keeps its own class: silent: ' + LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TailsHTest);

end.
