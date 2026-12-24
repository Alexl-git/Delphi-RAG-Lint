unit DLT.V260known26.ParseErrors;

/// <summary>KNOWN26 item 2: a syntax error nested deeper than 30 tree nodes is counted in parse-errors= and printed as a DIAG line,
/// for a unit and for a form.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>`index` of one file with an error at a chosen depth.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260ParseErrorsTest = class
  public
    /// <summary>A Delphi unit: the error sits inside pDepth nested ifs. Deep is the defect, Shallow and NoError are controls.</summary>
    /// <param name="pDepth">Number of nested ifs.</param>
    /// <param name="pStatement">The innermost statement.</param>
    /// <param name="pErrors">Expected parse-errors count.</param>
    [TestCase('Deep20', '20,A:= A B,1')]
    [TestCase('Deep60', '60,A:= A B,1')]
    [TestCase('Shallow', '3,A:= A B,1')]
    [TestCase('DeepNoError', '20,A:= 2,0')]
    procedure Pas(pDepth: Integer; const pStatement: string; pErrors: Integer);
    /// <summary>A form file: the error sits inside pDepth nested objects.</summary>
    /// <param name="pDepth">Number of nested objects.</param>
    /// <param name="pLeft">Value of the innermost Left property; empty is the error.</param>
    /// <param name="pErrors">Expected parse-errors count.</param>
    [TestCase('Deep40', '40,,1')]
    [TestCase('Shallow', '3,,1')]
    [TestCase('DeepNoError', '40,3,0')]
    procedure Dfm(pDepth: Integer; const pLeft: string; pErrors: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.V260known26.Common;

const
  { lines before the first nested line of the unit UnitText writes / of the form below }
  PAS_LEAD_LINES = 10;
  DFM_LEAD_LINES = 1;

{ Indexes the folder and checks the count and, when an error is expected, the DIAG line's source line. }
procedure CheckIndex(const pDir, pFile: string; pErrors, pLine: Integer);
begin
  var Output: string:= EngineExits(0, pDir, ['index', TPath.Combine(pDir, 'src'), '--db', TPath.Combine(pDir, 'x.sqlite')]).Both;
  Assert.Contains(Output, 'parse-errors=' + IntToStr(pErrors));
  if pErrors > 0 then Assert.Contains(Output, pFile + '(' + IntToStr(pLine) + ',')
  else Assert.DoesNotContain(Output, 'parse error [');
end;

function Repeated(const pLine: string; pCount: Integer): string;
begin
  Result:= DupeString(pLine + CRLF, pCount);
end;

procedure TDLTV260ParseErrorsTest.Pas(pDepth: Integer; const pStatement: string; pErrors: Integer);
begin
  var Dir: string:= TDLWorkDir.New('v260kpas');
  WriteSource(TPath.Combine(Dir, 'src\Deep.pas'), UnitText('Deep',
    Repeated('if Random(2) = 1 then begin', pDepth) + pStatement + ';' + CRLF + Repeated('end;', pDepth)));
  CheckIndex(Dir, 'Deep.pas', pErrors, PAS_LEAD_LINES + pDepth + 1);
end;

procedure TDLTV260ParseErrorsTest.Dfm(pDepth: Integer; const pLeft: string; pErrors: Integer);
begin
  var Dir: string:= TDLWorkDir.New('v260kdfm');
  WriteSource(TPath.Combine(Dir, 'src\Deep.dfm'), 'object F: TForm' + CRLF + Repeated('object P: TPanel', pDepth) +
    '  Left = ' + pLeft + CRLF + '  Top = 1' + CRLF + Repeated('end', pDepth) + 'end' + CRLF);
  CheckIndex(Dir, 'Deep.dfm', pErrors, DFM_LEAD_LINES + pDepth + 1 + 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260ParseErrorsTest);

end.