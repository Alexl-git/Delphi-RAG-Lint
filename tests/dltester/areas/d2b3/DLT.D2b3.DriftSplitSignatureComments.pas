unit DLT.D2b3.DriftSplitSignatureComments;

/// <summary>doc-drift reads a routine's parameters with the comments inside its parameter list removed (run_doc_drift_split_signature_comments.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_split_signature_comments.ps1 (17 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>doc-drift on a split signature with comments inside the list; writer agrees with the checker.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3DriftSplitSignatureCommentsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIdxExit: Integer;
    FW1: string;
    FW2: string;
    function ParamCount(const pQ: string): Integer;
    function KindCount(const pQ, pKind, pDetail: string): Integer;
  public
    /// <summary>Stages the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>P1 undocumented ACodeUses -> ddParamMissing.</summary>
    [Test] procedure P1ParamMissing;
    /// <summary>P1 nothing else.</summary>
    [Test] procedure P1NothingElse;
    /// <summary>P2 ghost param -> ddParamRenamedOrRemoved.</summary>
    [Test] procedure P2GhostParam;
    /// <summary>P2 nothing else.</summary>
    [Test] procedure P2NothingElse;
    /// <summary>P3 comment before the first param, B undocumented.</summary>
    [Test] procedure P3ParamMissing;
    /// <summary>P3 nothing else.</summary>
    [Test] procedure P3NothingElse;
    /// <summary>S1 no param finding.</summary>
    [Test] procedure S1NoFinding;
    /// <summary>S2 no param finding.</summary>
    [Test] procedure S2NoFinding;
    /// <summary>S3 no param finding.</summary>
    [Test] procedure S3NoFinding;
    /// <summary>S4 no param finding.</summary>
    [Test] procedure S4NoFinding;
    /// <summary>S5 no param finding.</summary>
    [Test] procedure S5NoFinding;
    /// <summary>S6 no param finding.</summary>
    [Test] procedure S6NoFinding;
    /// <summary>W1 document proposes the ACodeUses param.</summary>
    [Test] procedure W1ProposesParam;
    /// <summary>W1 document proposes no comment-text param.</summary>
    [Test] procedure W1NoCommentParam;
    /// <summary>W2 document proposes the B param for S6's shape.</summary>
    [Test] procedure W2ProposesParam;
    /// <summary>W2 document proposes no comment-text param.</summary>
    [Test] procedure W2NoCommentParam;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

const
  CBody = '''
unit SplitSig;
interface
type
  TReader = class
  end;
/// <summary>S1: split list with a trailing line comment.</summary>
/// <param name="AUnitPas">The unit.</param>
/// <param name="AReader">The reader.</param>
/// <param name="ACodeUses">Lookup.</param>
/// <returns>A count.</returns>
function S1(const AUnitPas: string; const AReader: TReader;  // DLOKX x -- REVIEWED; a; b drop this marker when they do
  const ACodeUses: TObject = nil): Integer;
/// <summary>S2: brace comment inside the list.</summary>
/// <param name="A">First.</param>
/// <param name="C">Second.</param>
/// <returns>A count.</returns>
function S2(const A: Integer; { note; x } const C: Integer): Integer;
/// <summary>S3: paren-star comment inside the list.</summary>
/// <param name="A">First.</param>
/// <param name="C">Second.</param>
/// <returns>A count.</returns>
function S3(const A: Integer; (* note; y *) const C: Integer): Integer;
/// <summary>S4: a string default that contains two slashes.</summary>
/// <param name="AUrl">The url.</param>
/// <param name="ATries">How many.</param>
procedure S4(const AUrl: string = 'http://x'; ATries: Integer = 0);
/// <summary>P1: split list, a real parameter left undocumented.</summary>
/// <param name="AUnitPas">The unit.</param>
/// <param name="AReader">The reader.</param>
/// <returns>A count.</returns>
function P1(const AUnitPas: string; const AReader: TReader;  // note; a; b
  const ACodeUses: TObject = nil): Integer;
/// <summary>P2: split list, a documented parameter that does not exist.</summary>
/// <param name="AUnitPas">The unit.</param>
/// <param name="AReader">The reader.</param>
/// <param name="ACodeUses">Lookup.</param>
/// <param name="AGhost">Gone.</param>
/// <returns>A count.</returns>
function P2(const AUnitPas: string; const AReader: TReader;  // note; a; b
  const ACodeUses: TObject = nil): Integer;
/// <summary>S5: a line comment, then a parameter the preprocessor drops.</summary>
/// <param name="A">First.</param>
/// <param name="B">Second.</param>
procedure S5(const A: Integer; // one; two
  {$IFDEF NEVERDEF} Z: Integer; {$ENDIF}
  B: Integer);
/// <summary>S6: a line comment before the first parameter.</summary>
/// <param name="A">First.</param>
/// <param name="B">Second.</param>
procedure S6( // leading note; x
  const A: Integer;
  B: Integer);
/// <summary>P3: S6's shape, B undocumented.</summary>
/// <param name="A">First.</param>
procedure P3( // leading note; x
  const A: Integer;
  B: Integer);
implementation
function S1(const AUnitPas: string; const AReader: TReader;
  const ACodeUses: TObject = nil): Integer;
begin
  Result := 0;
end;
function S2(const A: Integer; const C: Integer): Integer;
begin
  Result := A + C;
end;
function S3(const A: Integer; const C: Integer): Integer;
begin
  Result := A + C;
end;
procedure S4(const AUrl: string = 'http://x'; ATries: Integer = 0);
begin
end;
function P1(const AUnitPas: string; const AReader: TReader;
  const ACodeUses: TObject = nil): Integer;
begin
  Result := 0;
end;
function P2(const AUnitPas: string; const AReader: TReader;
  const ACodeUses: TObject = nil): Integer;
begin
  Result := 0;
end;
procedure S5(const A: Integer; B: Integer);
begin
end;
procedure S6(const A: Integer; B: Integer);
begin
end;
procedure P3(const A: Integer; B: Integer);
begin
end;
end.
''';

function TDLD2b3DriftSplitSignatureCommentsTest.KindCount(const pQ, pKind, pDetail: string): Integer;
begin
  Result:= 0;
  for var R: TD1Drift in TD1.Drift(FDb, FWork, 'SplitSig.' + pQ) do
    if (R.Kind = pKind) and TD1.M(R.Detail, pDetail) then Inc(Result);
end;

function TDLD2b3DriftSplitSignatureCommentsTest.ParamCount(const pQ: string): Integer;
begin
  Result:= 0;
  for var R: TD1Drift in TD1.Drift(FDb, FWork, 'SplitSig.' + pQ) do
    if (R.Kind = 'ddParamMissing') or (R.Kind = 'ddParamRenamedOrRemoved') then Inc(Result);
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b3splitsig', Src);
  FDb:= FWork + '\splitsig.sqlite';
  TD1.Put(Src + '\SplitSig.pas', CBody.Replace('DLOKX', 'dl:ok'));
  FIdxExit:= TD1.Idx(Src, FDb, FWork);
  FW1:= TD1.Spawn(['document', '--qname', 'SplitSig.P1', '--db', FDb], FWork).StdOut;
  FW2:= TD1.Spawn(['document', '--qname', 'SplitSig.P3', '--db', FDb], FWork).StdOut;
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit code');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P1ParamMissing;
begin
  Assert.AreEqual(1, KindCount('P1', 'ddParamMissing', '"ACodeUses"'), 'ddParamMissing "ACodeUses" rows');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P1NothingElse;
begin
  Assert.AreEqual(1, ParamCount('P1'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P2GhostParam;
begin
  Assert.AreEqual(1, KindCount('P2', 'ddParamRenamedOrRemoved', '"AGhost"'), 'ddParamRenamedOrRemoved "AGhost" rows');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P2NothingElse;
begin
  Assert.AreEqual(1, ParamCount('P2'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P3ParamMissing;
begin
  Assert.AreEqual(1, KindCount('P3', 'ddParamMissing', '"B"'), 'ddParamMissing "B" rows');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.P3NothingElse;
begin
  Assert.AreEqual(1, ParamCount('P3'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S1NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S1'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S2NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S2'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S3NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S3'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S4NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S4'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S5NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S5'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.S6NoFinding;
begin
  Assert.AreEqual(0, ParamCount('S6'), 'param findings');
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.W1ProposesParam;
begin
  Assert.IsTrue(TD1.M(FW1, '<param name="ACodeUses">'), FW1);
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.W1NoCommentParam;
begin
  Assert.IsFalse(TD1.M(FW1, '<param name="(b|a|note)\b'), FW1);
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.W2ProposesParam;
begin
  Assert.IsTrue(TD1.M(FW2, '<param name="B">'), FW2);
end;

procedure TDLD2b3DriftSplitSignatureCommentsTest.W2NoCommentParam;
begin
  Assert.IsFalse(TD1.M(FW2, '<param name="(x|note|leading)\b'), FW2);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3DriftSplitSignatureCommentsTest);

end.
