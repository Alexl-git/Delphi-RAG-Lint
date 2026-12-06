unit DLT.T3s6.GrammarGapsJedi;

/// <summary>Twin of run_grammar_gaps_jedi.ps1: the three JEDI / JVCL grammar gaps must stay parseable (1. subrange bound = nested const-expr call `2..Succ(High(TDigitValue))`, 2. the `at` soft keyword as an INHERITED method name `inherited At(x)`, 3. `Operator:` as a class field name), with the two controls that make the zero findings mean something: genuinely invalid Delphi MUST report a syntax-error / parser-error line and ordinary valid Delphi must report none.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. The five fixture units are written into the scratch folder with CRLF line ends (as the runner), `lint &lt;unit&gt;` runs as a SPAWNED engine (text output, stdout and stderr merged as 2&gt;&amp;1) and only the lines matching "[error] syntax-error|parser-error" count: other rules (inherited-bare) are unrelated to grammar coverage. The runner prefers the exe's own tree-sitter DLL; the twin runs the engine copy named by DLTESTER_ENGINE_EXE, as the runner gets it with -Exe. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_gaps_jedi.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6GrammarGapsJediTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GapsJediCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

/// <summary>Writes a fixture unit: the lines joined with CRLF and a closing CRLF (7-bit ASCII, no BOM).</summary>
procedure WriteFixture(const pDir, pName: string; const pLines: array of string);
begin
  var T: string:= '';
  for var L: string in pLines do
    T:= T + L + #13#10;
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), T, TEncoding.ASCII);
end;

/// <summary>The parse-level diagnostics of `lint &lt;unit&gt;` (merged output): the lines with "[error] syntax-error" or "[error] parser-error".</summary>
function SyntaxFindings(pFx: TC4Fx; const pPas: string; out pJoined: string): Integer;
begin
  Result:= 0;
  pJoined:= '';
  for var L: string in TT3.Go(pFx, ['lint', pPas]).Both.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, '\[error\]\s+(syntax-error|parser-error)') then
    begin
      Inc(Result);
      pJoined:= pJoined + (if pJoined = '' then '' else ' | ') + L;
    end;
end;

procedure TDLT3s6GrammarGapsJediTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6gapsjedi');
  try
    var Dir: string:= Fx.Work;
    WriteFixture(Dir, 'Fixture0Control', ['unit Fixture0Control;', 'interface', 'type', '  TControl1 = class', '    Field: string;', '    function Plain(pIndex: Integer): Integer;', '  end;',
      'implementation', 'function TControl1.Plain(pIndex: Integer): Integer;', 'begin', '  Result := pIndex;', 'end;', 'end.']);
    WriteFixture(Dir, 'Fixture1Subrange', ['unit Fixture1Subrange;', 'interface', 'type', '  TDigitValue = -1..35;', '  TDigitCount = 2..Succ(High(TDigitValue));', 'var', '  GCount: TDigitCount;',
      'implementation', 'end.']);
    WriteFixture(Dir, 'Fixture2InheritedAt', ['unit Fixture2InheritedAt;', 'interface', 'type', '  TBase = class', '    function At(pIndex: Integer): Integer; virtual;', '  end;', '  TDerived = class(TBase)',
      '    function At(pIndex: Integer): Integer; override;', '  end;', 'implementation', 'function TBase.At(pIndex: Integer): Integer;', 'begin', '  Result := pIndex;', 'end;',
      'function TDerived.At(pIndex: Integer): Integer;', 'begin', '  Result := inherited At(pIndex);', 'end;', 'end.']);
    WriteFixture(Dir, 'Fixture3OperatorField', ['unit Fixture3OperatorField;', 'interface', 'type', '  TJvXmlSQLOperator = (xoEqual, xoLess, xoGreater);', '  TJvXmlCriteria = class', '    Field: string;',
      '    Operator: TJvXmlSQLOperator;', '    Value: string;', '  end;', 'implementation', 'end.']);
    // Genuinely invalid Delphi. Never make this parse.
    WriteFixture(Dir, 'Fixture9KnownBad', ['unit Fixture9KnownBad;', 'interface', 'type', '  TBroken = class', '    procedure Oops(;', '  end', 'implementation', 'begin end end.']);

    var Joined: string;
    // 1. mechanism reachable: invalid Delphi still reports
    var Bad: Integer:= SyntaxFindings(Fx, TPath.Combine(Dir, 'Fixture9KnownBad.pas'), Joined);
    FRec.Add('NEGATIVE CONTROL: invalid Delphi still reports syntax/parser errors', Bad >= 1, 'findings=' + IntToStr(Bad));
    // 2. ordinary valid Delphi is clean
    var Ctl: Integer:= SyntaxFindings(Fx, TPath.Combine(Dir, 'Fixture0Control.pas'), Joined);
    FRec.Add('CONTROL: ordinary valid Delphi parses clean', Ctl = 0, 'findings=' + IntToStr(Ctl) + '; ' + Joined);
    // 3. the three JEDI/JVCL gaps
    var G1: Integer:= SyntaxFindings(Fx, TPath.Combine(Dir, 'Fixture1Subrange.pas'), Joined);
    FRec.Add('GAP 1: subrange bound `2..Succ(High(TDigitValue))` parses (JCL JclSysUtils)', G1 = 0, 'findings=' + IntToStr(G1) + '; ' + Joined);
    var G2: Integer:= SyntaxFindings(Fx, TPath.Combine(Dir, 'Fixture2InheritedAt.pas'), Joined);
    FRec.Add('GAP 2: `inherited At(x)` -- at-soft-keyword as inherited method parses (JCL JclCLR)', G2 = 0, 'findings=' + IntToStr(G2) + '; ' + Joined);
    var G3: Integer:= SyntaxFindings(Fx, TPath.Combine(Dir, 'Fixture3OperatorField.pas'), Joined);
    FRec.Add('GAP 3: `Operator:` as a class field name parses (JVCL JvXmlDatabase)', G3 = 0, 'findings=' + IntToStr(G3) + '; ' + Joined);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6GrammarGapsJediTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6GrammarGapsJediTest.T1GapsJediCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1GapsJediCheck', [
    'NEGATIVE CONTROL: invalid Delphi still reports syntax/parser errors', 'CONTROL: ordinary valid Delphi parses clean',
    'GAP 1: subrange bound `2..Succ(High(TDigitValue))` parses (JCL JclSysUtils)',
    'GAP 2: `inherited At(x)` -- at-soft-keyword as inherited method parses (JCL JclCLR)',
    'GAP 3: `Operator:` as a class field name parses (JVCL JvXmlDatabase)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6GrammarGapsJediTest);

end.
