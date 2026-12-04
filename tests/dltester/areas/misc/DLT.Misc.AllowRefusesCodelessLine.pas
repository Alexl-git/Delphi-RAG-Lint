unit DLT.Misc.AllowRefusesCodelessLine;

/// <summary>`allow --apply` never writes a marker into a /// doc comment (it lands on the documented
/// declaration), refuses a /// block with no declaration and a line with no code, and still writes on a real code line.</summary>
/// <remarks>Twin of tests\reviewmarker\run_allow_refuses_codeless_line.ps1 (16 checks -> 16 tests, same
/// expectations, each test on a fresh copy of the fixture). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_allow_refuses_codeless_line.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscAllowCodelessTest = class
  strict private
    FWork: string;
    FFixture: string;
    FDocLine: Integer;
    FCodeLine: Integer;
    function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
    procedure Fresh;
    function Allow(const pFile: string; pLine: Integer; const pRule: string; out pOut: string): Integer;
  public
    /// <summary>Makes the scratch folder and locates the anchor lines.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture lines were located.</summary>
    [Test] procedure FixtureLinesLocated;
    /// <summary>1: allow on the /// line exits 0 (redirected, not refused).</summary>
    [Test] procedure DocLineExitsZero;
    /// <summary>1: the doc comment line is byte-identical.</summary>
    [Test] procedure DocLineUnchanged;
    /// <summary>1: no dl:ok was written into any doc comment.</summary>
    [Test] procedure NoMarkerInDocComment;
    /// <summary>1: the marker is on the declaration the block documents.</summary>
    [Test] procedure MarkerOnDeclaration;
    /// <summary>1: the declaration hash is not the empty-string hash e3b0.</summary>
    [Test] procedure DeclarationHashNotEmpty;
    /// <summary>1: nothing else changed (line count).</summary>
    [Test] procedure LineCountUnchanged;
    /// <summary>1b: a trailing /// line is refused (non-zero exit).</summary>
    [Test] procedure TrailingDocRefused;
    /// <summary>1b: the file is byte-identical.</summary>
    [Test] procedure TrailingDocFileUnchanged;
    /// <summary>1b: the refusal explains itself.</summary>
    [Test] procedure TrailingDocExplains;
    /// <summary>1b: no dl:ok was written into the doc comment.</summary>
    [Test] procedure TrailingDocNoMarker;
    /// <summary>2: line 2 is refused.</summary>
    [Test] procedure BlankLineRefused;
    /// <summary>2: the file is byte-identical.</summary>
    [Test] procedure BlankLineFileUnchanged;
    /// <summary>3: POSITIVE CONTROL: a code line is accepted.</summary>
    [Test] procedure CodeLineAccepted;
    /// <summary>3: the marker was written to the code line.</summary>
    [Test] procedure CodeLineMarkerWritten;
    /// <summary>3: the hash is not the empty-string hash e3b0.</summary>
    [Test] procedure CodeLineHashNotEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

const
  DOC_TEXT = '/// <summary>Does the thing and returns whether it worked.</summary>';
  CODE_TEXT = 'S := ''C:\Temp\x.txt'';';  // dl-hyg:ok fixture source text, never written to
  BLANK_LINE = 2;

function TDLMiscAllowCodelessTest.LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLMiscAllowCodelessTest.Fresh;
begin
  TMisc.Put(FFixture, TMisc.Crlf(['unit DocLine;', '', 'interface', '', 'type', '  TThing = class', '  public',
    '    ' + DOC_TEXT, '    function DoThing(const AName: string): Boolean;', '  end;', '', 'implementation', '',
    'uses', '  System.SysUtils;', '', 'function TThing.DoThing(const AName: string): Boolean;', 'var', '  S: string;',
    'begin', '  ' + CODE_TEXT, '  Result := (AName <> '''') and (S <> '''');', 'end;', '', 'end.']));
end;

function TDLMiscAllowCodelessTest.Allow(const pFile: string; pLine: Integer; const pRule: string; out pOut: string): Integer;
begin
  var R: TDLRunResult:= TDLEngine.Run(['allow', pFile, '--fix-line', IntToStr(pLine), '--fix-rule', pRule, '--apply'], FWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLMiscAllowCodelessTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('allowcodeless');
  FFixture:= TPath.Combine(FWork, 'DocLine.pas');
  Fresh;
  var Lines: TArray<string>:= TFile.ReadAllLines(FFixture);
  FDocLine:= LineOf(Lines, DOC_TEXT);
  FCodeLine:= LineOf(Lines, CODE_TEXT);
end;

procedure TDLMiscAllowCodelessTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscAllowCodelessTest.FixtureLinesLocated;
begin
  Assert.IsTrue((FDocLine > 0) and (FCodeLine > 0), Format('doc=%d code=%d', [FDocLine, FCodeLine]));
end;

procedure TDLMiscAllowCodelessTest.DocLineExitsZero;
begin
  Fresh;
  var O: string;
  Assert.AreEqual(0, Allow(FFixture, FDocLine, 'doc-drift', O), O);
end;

procedure TDLMiscAllowCodelessTest.DocLineUnchanged;
begin
  Fresh;
  var Before: TArray<string>:= TFile.ReadAllLines(FFixture);
  var O: string;
  Allow(FFixture, FDocLine, 'doc-drift', O);
  Assert.AreEqual(Before[FDocLine - 1], TFile.ReadAllLines(FFixture)[FDocLine - 1], False, 'doc line');
end;

procedure TDLMiscAllowCodelessTest.NoMarkerInDocComment;
begin
  Fresh;
  var O: string;
  Allow(FFixture, FDocLine, 'doc-drift', O);
  Assert.IsFalse(TRegEx.IsMatch(TFile.ReadAllText(FFixture), '///.*dl:ok'), 'dl:ok inside a doc comment');
end;

procedure TDLMiscAllowCodelessTest.MarkerOnDeclaration;
begin
  Fresh;
  var O: string;
  Allow(FFixture, FDocLine, 'doc-drift', O);
  var Decl: string:= TFile.ReadAllLines(FFixture)[FDocLine];
  Assert.IsTrue(TRegEx.IsMatch(Decl, '^\s*function DoThing\(const AName: string\): Boolean;\s+// dl:ok doc-drift@[0-9a-f]{4}'), Decl);
end;

procedure TDLMiscAllowCodelessTest.DeclarationHashNotEmpty;
begin
  Fresh;
  var O: string;
  Allow(FFixture, FDocLine, 'doc-drift', O);
  var Decl: string:= TFile.ReadAllLines(FFixture)[FDocLine];
  Assert.IsFalse(Decl.Contains('doc-drift@e3b0'), Decl);
end;

procedure TDLMiscAllowCodelessTest.LineCountUnchanged;
begin
  Fresh;
  var Before: Integer:= Length(TFile.ReadAllLines(FFixture));
  var O: string;
  Allow(FFixture, FDocLine, 'doc-drift', O);
  var After: Integer:= Length(TFile.ReadAllLines(FFixture));
  Assert.AreEqual(Before, After, 'line count');
end;

procedure TDLMiscAllowCodelessTest.TrailingDocRefused;
begin
  Fresh;
  var Trailing: string:= TPath.Combine(FWork, 'Trailing.pas');
  TMisc.Put(Trailing, TFile.ReadAllText(FFixture).TrimRight + #13#10 + '/// <summary>Dangling: documents nothing.</summary>');
  var O: string;
  Assert.AreNotEqual(0, Allow(Trailing, Length(TFile.ReadAllLines(Trailing)), 'doc-drift', O), 'exit code: ' + O);
end;

procedure TDLMiscAllowCodelessTest.TrailingDocFileUnchanged;
begin
  Fresh;
  var Trailing: string:= TPath.Combine(FWork, 'Trailing.pas');
  TMisc.Put(Trailing, TFile.ReadAllText(FFixture).TrimRight + #13#10 + '/// <summary>Dangling: documents nothing.</summary>');
  var Before: TBytes:= TMisc.Bytes(Trailing);
  var O: string;
  Allow(Trailing, Length(TFile.ReadAllLines(Trailing)), 'doc-drift', O);
  Assert.IsTrue(TMisc.SameBytes(Before, TMisc.Bytes(Trailing)), 'file byte-identical');
end;

procedure TDLMiscAllowCodelessTest.TrailingDocExplains;
begin
  Fresh;
  var Trailing: string:= TPath.Combine(FWork, 'Trailing.pas');
  TMisc.Put(Trailing, TFile.ReadAllText(FFixture).TrimRight + #13#10 + '/// <summary>Dangling: documents nothing.</summary>');
  var O: string;
  Allow(Trailing, Length(TFile.ReadAllLines(Trailing)), 'doc-drift', O);
  Assert.IsTrue(O.Contains('no code') and O.Contains('dl:ok'), O);
end;

procedure TDLMiscAllowCodelessTest.TrailingDocNoMarker;
begin
  Fresh;
  var Trailing: string:= TPath.Combine(FWork, 'Trailing.pas');
  TMisc.Put(Trailing, TFile.ReadAllText(FFixture).TrimRight + #13#10 + '/// <summary>Dangling: documents nothing.</summary>');
  var O: string;
  Allow(Trailing, Length(TFile.ReadAllLines(Trailing)), 'doc-drift', O);
  Assert.IsFalse(TRegEx.IsMatch(TFile.ReadAllText(Trailing), '///.*dl:ok'), 'dl:ok inside the doc comment');
end;

procedure TDLMiscAllowCodelessTest.BlankLineRefused;
begin
  Fresh;
  var O: string;
  Assert.AreNotEqual(0, Allow(FFixture, BLANK_LINE, 'doc-drift', O), 'exit code: ' + O);
end;

procedure TDLMiscAllowCodelessTest.BlankLineFileUnchanged;
begin
  Fresh;
  var Before: TBytes:= TMisc.Bytes(FFixture);
  var O: string;
  Allow(FFixture, BLANK_LINE, 'doc-drift', O);
  Assert.IsTrue(TMisc.SameBytes(Before, TMisc.Bytes(FFixture)), 'file byte-identical');
end;

procedure TDLMiscAllowCodelessTest.CodeLineAccepted;
begin
  Fresh;
  var O: string;
  Assert.AreEqual(0, Allow(FFixture, FCodeLine, 'magic-literal', O), O);
end;

procedure TDLMiscAllowCodelessTest.CodeLineMarkerWritten;
begin
  Fresh;
  var O: string;
  Allow(FFixture, FCodeLine, 'magic-literal', O);
  Assert.IsTrue(TRegEx.IsMatch(TFile.ReadAllLines(FFixture)[FCodeLine - 1], 'dl:ok\s+magic-literal'), 'marker on the code line');
end;

procedure TDLMiscAllowCodelessTest.CodeLineHashNotEmpty;
begin
  Fresh;
  var O: string;
  Allow(FFixture, FCodeLine, 'magic-literal', O);
  var L: string:= TFile.ReadAllLines(FFixture)[FCodeLine - 1];
  Assert.IsFalse(TRegEx.IsMatch(L, 'dl:ok\s+magic-literal@e3b0'), L);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscAllowCodelessTest);

end.
