unit DLT.V169lspvgdk.LspvDiag;

/// <summary>1.69 LSPV-SPIKE: the pure half of tools\lspv-spike (LspvSpike.Diag) -- reading publishDiagnostics,
/// the errors an edit introduced (multiset by code + message, position ignored), the verdict word.</summary>
/// <remarks>In-process, no DelphiLSP: the live half is measured by tools\lspv-spike\run-lspv-spike.ps1 and its table
/// is in docs\INBOX-delphilsp-verification-and-refactoring.md. Category v169lspvgdk.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>LspvSpike.Diag pure functions.</summary>
  [TestFixture]
  [Category('v169lspvgdk')]
  TDLV169LspvDiagTest = class
  public
    /// <summary>Two diagnostics read back: 1-based position, severity, string and numeric code, message, uri.</summary>
    [Test] procedure D1_ParseTwo;
    /// <summary>nil params and params without a diagnostics array give nothing.</summary>
    [Test] procedure D2_ParseEmpty;
    /// <summary>An error that only moved is not new; a new error is (positive control).</summary>
    [Test] procedure D3_NewIgnoresPosition;
    /// <summary>The same error twice after, once before: one new error (multiset).</summary>
    [Test] procedure D4_NewIsMultiset;
    /// <summary>A new warning is no new error; ErrorCount counts severity 1 only.</summary>
    [Test] procedure D5_WarningsNeverCount;
    /// <summary>no-answer / clean / breaks.</summary>
    [Test] procedure D6_Verdict;
    /// <summary>A tab or line break inside a message becomes a space in the TSV line.</summary>
    [Test] procedure D7_TsvFlattens;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  LspvSpike.Diag;

const
  URI_A: string = 'file:///C%3A/x/uA.pas';
  MSG_UNDECL: string = 'Undeclared identifier: ''Foo''';
  MSG_TYPES: string = 'Incompatible types: ''Integer'' and ''string''';
  CODE_UNDECL: string = 'E2003';
  CODE_TYPES: string = 'E2010';
  SEV_ERROR = 1;
  SEV_WARNING = 2;
  LINE_FIRST = 5;
  COL_FIRST = 3;

function Diag(pLine, pSeverity: Integer; const pCode, pMsg: string): TLspDiag;
begin
  Result:= Default(TLspDiag);
  Result.Line:= pLine;
  Result.Col:= 1;
  Result.Severity:= pSeverity;
  Result.Code:= pCode;
  Result.Message:= pMsg;
end;

procedure TDLV169LspvDiagTest.D1_ParseTwo;
var
  P  : TJSONValue;
  Uri: string;
  D  : TArray<TLspDiag>;
begin
  P:= TJSONObject.ParseJSONValue('{"uri":"' + URI_A + '","diagnostics":[' +
    '{"range":{"start":{"line":4,"character":2},"end":{"line":4,"character":5}},"severity":1,"code":"E2003",' +
    '"message":"Undeclared identifier: ''Foo''"},' +
    '{"range":{"start":{"line":9,"character":0},"end":{"line":9,"character":1}},"severity":2,"code":1234,' +
    '"message":"w"}]}');
  try
    D:= ParseDiagnostics(P, Uri);
  finally
    P.Free;
  end;
  Assert.AreEqual(URI_A, Uri, 'uri');
  Assert.AreEqual<Integer>(2, Length(D), 'two diagnostics');
  Assert.AreEqual(LINE_FIRST, D[0].Line, 'line is 1-based');
  Assert.AreEqual(COL_FIRST, D[0].Col, 'column is 1-based');
  Assert.AreEqual(SEV_ERROR, D[0].Severity, 'severity');
  Assert.AreEqual(CODE_UNDECL, D[0].Code, 'string code');
  Assert.AreEqual(MSG_UNDECL, D[0].Message, 'message');
  Assert.IsTrue(D[1].Code = '1234', 'numeric code as text: ' + D[1].Code);
  Assert.AreEqual(SEV_WARNING, D[1].Severity, 'warning severity');
end;

procedure TDLV169LspvDiagTest.D2_ParseEmpty;
var
  P  : TJSONValue;
  Uri: string;
begin
  Assert.AreEqual<Integer>(0, Length(ParseDiagnostics(nil, Uri)), 'nil params');
  Assert.IsTrue(Uri = '', 'no uri');
  P:= TJSONObject.ParseJSONValue('{"uri":"' + URI_A + '"}');
  try
    Assert.AreEqual<Integer>(0, Length(ParseDiagnostics(P, Uri)), 'no diagnostics array');
  finally
    P.Free;
  end;
end;

procedure TDLV169LspvDiagTest.D3_NewIgnoresPosition;
begin
  var Before: TArray<TLspDiag>:= [Diag(LINE_FIRST, SEV_ERROR, CODE_UNDECL, MSG_UNDECL)];
  var Moved: TArray<TLspDiag>:= [Diag(LINE_FIRST + 2, SEV_ERROR, CODE_UNDECL, MSG_UNDECL)];
  Assert.AreEqual<Integer>(0, Length(NewErrors(Before, Moved)), 'a moved error is not new');
  var After: TArray<TLspDiag>:= Moved + [Diag(1, SEV_ERROR, CODE_TYPES, MSG_TYPES)];
  var N:= NewErrors(Before, After);
  Assert.AreEqual<Integer>(1, Length(N), 'one new error');
  Assert.AreEqual(CODE_TYPES, N[0].Code, 'the new one is E2010');
end;

procedure TDLV169LspvDiagTest.D4_NewIsMultiset;
begin
  var Before: TArray<TLspDiag>:= [Diag(1, SEV_ERROR, CODE_UNDECL, MSG_UNDECL)];
  var After: TArray<TLspDiag>:= [Diag(1, SEV_ERROR, CODE_UNDECL, MSG_UNDECL), Diag(2, SEV_ERROR, CODE_UNDECL, MSG_UNDECL)];
  Assert.AreEqual<Integer>(1, Length(NewErrors(Before, After)), 'twice after, once before = one new');
end;

procedure TDLV169LspvDiagTest.D5_WarningsNeverCount;
begin
  var After: TArray<TLspDiag>:= [Diag(1, SEV_WARNING, 'W1000', 'w'), Diag(2, SEV_ERROR, CODE_TYPES, MSG_TYPES)];
  Assert.AreEqual<Integer>(1, Length(NewErrors(nil, After)), 'only the error is new');
  Assert.AreEqual<Integer>(1, ErrorCount(After), 'ErrorCount counts severity 1');
end;

procedure TDLV169LspvDiagTest.D6_Verdict;
begin
  Assert.AreEqual<string>('no-answer', EditVerdict(False, nil), 'nothing published');
  Assert.AreEqual<string>('clean', EditVerdict(True, nil), 'no new error');
  Assert.AreEqual<string>('breaks', EditVerdict(True, [Diag(1, SEV_ERROR, CODE_TYPES, MSG_TYPES)]), 'a new error');
end;

procedure TDLV169LspvDiagTest.D7_TsvFlattens;
begin
  Assert.AreEqual<string>('5'#9'1'#9'1'#9'E2003'#9'a b c', DiagTsv(Diag(LINE_FIRST, SEV_ERROR, CODE_UNDECL, 'a'#9'b'#13#10'c'))
    .Replace('  ', ' '), 'tsv line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LspvDiagTest);

end.
