unit DLT.V230g3ifdef.EmptyBranchFp;

/// <summary>2.3 lane G3IFDEF (finding G3 of COPYSEL2): the active-code fingerprint (TPPReport.ActiveFp,
/// file_build.active_fp, the value the project-copy stage compares with the library's) must not depend on
/// whether an EMPTY conditional branch is taken. The preprocessor blanks an inactive branch byte for byte
/// to spaces and keeps only LF, so the CR (and any tab) of the blank lines inside a multi-line empty
/// {$IFDEF} block survived when the branch was active and became a space when it was not: the same file
/// got two fingerprints under two profiles that compile it identically.</summary>
/// <remarks>White-box: PreprocessReport over in-memory CRLF sources, the same file under a profile that
/// defines the branch symbol and one that does not. F1/F2 are the contract (RED on the base), P1 the
/// positive control (a branch with code still changes the fingerprint), P2 a guard (the output buffer the
/// parser sees is unchanged: the fix is in the fingerprint only). Category v230g3ifdef.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Active-code fingerprint versus empty and non-empty conditional branches.</summary>
  [TestFixture]
  [Category('v230g3ifdef')]
  TDLV230G3IfdefFpTest = class
  public
    /// <summary>An empty multi-line IFDEF block (blank CRLF lines) gives one fingerprint whether or not
    /// its symbol is defined.</summary>
    [Test] procedure F1_EmptyMultiLineBlockSameFp;
    /// <summary>The same with tab / space-only lines inside the empty block and an ELSE half.</summary>
    [Test] procedure F2_WhitespaceOnlyBranchesSameFp;
    /// <summary>Positive control: a branch holding code still changes the fingerprint.</summary>
    [Test] procedure P1_NonEmptyBranchChangesFp;
    /// <summary>Guard: an inactive branch still blanks CR to a space in the parser's buffer (offsets and
    /// bytes the parser sees are unchanged by the fix).</summary>
    [Test] procedure P2_OutputBufferUnchanged;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Preprocess.Types,
  DRagLint.Preprocess;

const
  MODE_DEFINES_ONLY = 'defines-only';
  SYM = 'DL_G3_X';
  HEAD = 'unit G3U;'#13#10'interface'#13#10;
  TAIL = 'implementation'#13#10'end.'#13#10;

function Fp(const pSrc: string; const pDefines: TArray<string>; out pOut: TBytes): string;
var
  Opts: TPPOptions;
  Rep : TPPReport;
begin
  Opts:= TPPOptionsDefault;
  Opts.Profile.Defines:= pDefines;
  Opts.IncludeMode    := MODE_DEFINES_ONLY;
  pOut  := PreprocessReport(TEncoding.UTF8.GetBytes(pSrc), Opts, Rep);
  Result:= Rep.ActiveFp;
end;

function FpOf(const pSrc: string; const pDefines: TArray<string>): string;
var
  Discard: TBytes;
begin
  Result:= Fp(pSrc, pDefines, Discard);
end;

procedure TDLV230G3IfdefFpTest.F1_EmptyMultiLineBlockSameFp;
const
  SRC = HEAD + '{$IFDEF ' + SYM + '}'#13#10#13#10#13#10'{$ENDIF}'#13#10 + TAIL;
var
  Def, Undef: string;
begin
  Def  := FpOf(SRC, [SYM]);
  Undef:= FpOf(SRC, []);
  Assert.IsTrue(Def <> '', 'no fingerprint');
  Assert.AreEqual(Undef, Def, 'empty multi-line IFDEF: fp depends on the branch taken');
end;

procedure TDLV230G3IfdefFpTest.F2_WhitespaceOnlyBranchesSameFp;
const
  SRC = HEAD + '{$IFDEF ' + SYM + '}'#13#10#9#13#10'   '#13#10'{$ELSE}'#13#10#9#9#13#10'{$ENDIF}'#13#10 + TAIL;
begin
  Assert.AreEqual(FpOf(SRC, []), FpOf(SRC, [SYM]), 'whitespace-only IFDEF/ELSE: fp depends on the branch taken');
end;

procedure TDLV230G3IfdefFpTest.P1_NonEmptyBranchChangesFp;
const
  SRC = HEAD + '{$IFDEF ' + SYM + '}'#13#10'const G3C = 1;'#13#10'{$ENDIF}'#13#10 + TAIL;
begin
  Assert.AreNotEqual(FpOf(SRC, []), FpOf(SRC, [SYM]), 'a branch with code must change the fp');
end;

procedure TDLV230G3IfdefFpTest.P2_OutputBufferUnchanged;
const
  SRC = HEAD + '{$IFDEF ' + SYM + '}'#13#10#13#10'{$ENDIF}'#13#10 + TAIL;
var
  OutBytes: TBytes;
  Pos     : Integer;
begin
  Fp(SRC, [], OutBytes);
  Assert.AreEqual(Length(TEncoding.UTF8.GetBytes(SRC)), Length(OutBytes), 'length identity');
  // the blank line inside the inactive block: its CR is a space, its LF kept
  Pos:= Length(HEAD) + Length('{$IFDEF ' + SYM + '}'#13#10);
  if (Pos < 0) or (Pos + 1 >= Length(OutBytes)) then
  begin
    Assert.Fail('output shorter than the fixture');
    Exit;
  end;
  Assert.AreEqual(32, Integer(OutBytes[Pos]), 'inactive CR -> space');
  Assert.AreEqual(10, Integer(OutBytes[Pos + 1]), 'inactive LF kept');
  // an active CR outside any block is copied verbatim
  Assert.AreEqual(13, Integer(OutBytes[Length(HEAD) - 2]), 'active CR kept');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230G3IfdefFpTest);

end.
