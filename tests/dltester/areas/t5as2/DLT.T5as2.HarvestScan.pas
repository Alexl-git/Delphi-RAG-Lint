unit DLT.T5as2.HarvestScan;

/// <summary>Auto-Document phase 3: the harvest scanner (selftest harvest). Ten fixture cases yield their ACCEPTED, BANNER, COMMENTEDCODE, NONE, EMPTY, NESTEDBRACE or TRAILER verdicts, line numbers delimit the accepted comment, a non-ASCII comment is rejected, and bad probes fail cleanly.</summary>
/// <remarks>Twin of tests\autodoc$RUNNER (33 checks -> 33 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_harvest_scan.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@d598 -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2HarvestScanTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>FIXTURE: CaseAdjacent's declaration resolved to a line</summary>
    [Test] procedure FxCaseAdjacent;
    /// <summary>FIXTURE: CaseBlankGap's declaration resolved to a line</summary>
    [Test] procedure FxCaseBlankGap;
    /// <summary>FIXTURE: CaseBanner's declaration resolved to a line</summary>
    [Test] procedure FxCaseBanner;
    /// <summary>FIXTURE: CaseCommentedCode's declaration resolved to a line</summary>
    [Test] procedure FxCaseCommentedCode;
    /// <summary>FIXTURE: CaseNoComment's declaration resolved to a line</summary>
    [Test] procedure FxCaseNoComment;
    /// <summary>FIXTURE: CaseEmptyComment's declaration resolved to a line</summary>
    [Test] procedure FxCaseEmptyComment;
    /// <summary>FIXTURE: CaseNestedBrace's declaration resolved to a line</summary>
    [Test] procedure FxCaseNestedBrace;
    /// <summary>FIXTURE: CaseAlreadyDoc's declaration resolved to a line</summary>
    [Test] procedure FxCaseAlreadyDoc;
    /// <summary>FIXTURE: CaseTrailer's declaration resolved to a line</summary>
    [Test] procedure FxCaseTrailer;
    /// <summary>FIXTURE: CaseAfterEnd's declaration resolved to a line</summary>
    [Test] procedure FxCaseAfterEnd;
    /// <summary>CONTROL: every invocation exited 0 and printed a parseable REASON line</summary>
    [Test] procedure ControlParsed;
    /// <summary>CONTROL: the observed verdicts cover more than one value</summary>
    [Test] procedure ControlDistinct;
    /// <summary>CaseAdjacent yields the expected verdict</summary>
    [Test] procedure VerdictCaseAdjacent;
    /// <summary>CaseBlankGap yields the expected verdict</summary>
    [Test] procedure VerdictCaseBlankGap;
    /// <summary>CaseBanner yields the expected verdict</summary>
    [Test] procedure VerdictCaseBanner;
    /// <summary>CaseCommentedCode yields the expected verdict</summary>
    [Test] procedure VerdictCaseCommentedCode;
    /// <summary>CaseNoComment yields the expected verdict</summary>
    [Test] procedure VerdictCaseNoComment;
    /// <summary>CaseEmptyComment yields the expected verdict</summary>
    [Test] procedure VerdictCaseEmptyComment;
    /// <summary>CaseNestedBrace yields the expected verdict</summary>
    [Test] procedure VerdictCaseNestedBrace;
    /// <summary>CaseAlreadyDoc yields the expected verdict</summary>
    [Test] procedure VerdictCaseAlreadyDoc;
    /// <summary>CaseTrailer yields the expected verdict</summary>
    [Test] procedure VerdictCaseTrailer;
    /// <summary>CaseAfterEnd yields the expected verdict</summary>
    [Test] procedure VerdictCaseAfterEnd;
    /// <summary>CaseAdjacent: the accepted block is exactly one line</summary>
    [Test] procedure AdjacentOneLine;
    /// <summary>CaseAdjacent: the raw text carries the comment it harvested</summary>
    [Test] procedure AdjacentRawCarries;
    /// <summary>CaseAdjacent: START/END delimit the comment line in the file</summary>
    [Test] procedure AdjacentStartEnd;
    /// <summary>CaseBlankGap: the accepted block is the comment alone</summary>
    [Test] procedure BlankGapCommentAlone;
    /// <summary>CaseNoComment: NONE reports an empty block and zeroed line numbers</summary>
    [Test] procedure NoneCaseNoComment;
    /// <summary>CaseAlreadyDoc: NONE reports an empty block and zeroed line numbers</summary>
    [Test] procedure NoneCaseAlreadyDoc;
    /// <summary>CONTROL: the shipped fixture is 7-bit ASCII</summary>
    [Test] procedure ControlFixtureAscii;
    /// <summary>CONTROL: the scratch copy carries exactly one byte >= 128</summary>
    [Test] procedure ControlOneHighByte;
    /// <summary>NONASCII: the same comment plus one Latin-1 byte is rejected</summary>
    [Test] procedure NonAsciiRejected;
    /// <summary>PROBE: a missing --file exits 2</summary>
    [Test] procedure ProbeMissingFileExit2;
    /// <summary>PROBE: a --line past end-of-file is NONE, not a crash</summary>
    [Test] procedure ProbeLineBeyondEof;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.FX,
  DLT.Process,
  DLT.T5as2.Common,
  DLT.WorkDir;

type
  TCaseDef = record
    Name: string;
    Section: string;
    Want: string;
  end;

  THarvest = record
    Exit: Integer;
    Reason: string;
    Lines: Integer;
    Start: Integer;
    EndLine: Integer;
    Raw: string;
    Out: string;
  end;

const
  CASES: array[0..9] of TCaseDef = (
    (Name: 'CaseAdjacent'; Section: 'interface'; Want: 'ACCEPTED'),
    (Name: 'CaseBlankGap'; Section: 'interface'; Want: 'ACCEPTED'),
    (Name: 'CaseBanner'; Section: 'interface'; Want: 'BANNER'),
    (Name: 'CaseCommentedCode'; Section: 'interface'; Want: 'COMMENTEDCODE'),
    (Name: 'CaseNoComment'; Section: 'interface'; Want: 'NONE'),
    (Name: 'CaseEmptyComment'; Section: 'interface'; Want: 'EMPTY'),
    (Name: 'CaseNestedBrace'; Section: 'interface'; Want: 'NESTEDBRACE'),
    (Name: 'CaseAlreadyDoc'; Section: 'interface'; Want: 'NONE'),
    (Name: 'CaseTrailer'; Section: 'implementation'; Want: 'TRAILER'),
    (Name: 'CaseAfterEnd'; Section: 'implementation'; Want: 'ACCEPTED'));
  LATIN1_E_ACUTE = $E9;
  CODEPAGE_LATIN1 = 1252;
  MISSING_FILE_EXIT = 2;
  LINES_BEYOND_EOF = 500;

function FixtureDeclLine(const pLines: TArray<string>; const pName, pSection: string): Integer;
begin
  Result:= 0;
  var ImplIdx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], '^implementation\s*$') then
    begin
      ImplIdx:= I;
      Break;
    end;
  if ImplIdx < 0 then
    Exit;
  var Rx: string:= '^function\s+' + TRegEx.Escape(pName) + '\s*:\s*Integer;\s*$';
  for var I: Integer:= 0 to High(pLines) do
  begin
    if not TRegEx.IsMatch(pLines[I], Rx) then
      Continue;
    if (pSection = 'interface') and (I < ImplIdx) then
      Exit(I + 1);
    if (pSection = 'implementation') and (I > ImplIdx) then
      Exit(I + 1);
  end;
end;

function Harvest(const pFile: string; pLine: Integer; const pWork: string): THarvest;
begin
  var R: TDLProcResult:= T5S2.Spawn(['selftest', 'harvest', '--file', pFile, '--line', IntToStr(pLine)], pWork);
  Result:= Default(THarvest);
  Result.Exit:= R.ExitCode;
  Result.Lines:= -1;
  Result.Start:= -1;
  Result.EndLine:= -1;
  Result.Out:= R.Both.Replace(#13, '').Replace(#10, ' | ');
  for var L: string in R.Both.Replace(#13, '').Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^REASON=(\S+)\s+LINES=(-?\d+)\s+START=(-?\d+)\s+END=(-?\d+)\s*$');
    if M.Success then
    begin
      Result.Reason:= M.Groups[1].Value;
      Result.Lines:= StrToInt(M.Groups[2].Value);
      Result.Start:= StrToInt(M.Groups[3].Value);
      Result.EndLine:= StrToInt(M.Groups[4].Value);
    end
    else if L.StartsWith('RAW: ') then
      Result.Raw:= Result.Raw + L.Substring(5) + ' / ';  // dl:ok magic-literal@0ce2 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  end;
end;

function HighBytes(const pBytes: TArray<Byte>): Integer;
begin
  Result:= 0;
  for var B: Byte in pBytes do
    if B >= 128 then  // dl:ok magic-literal@b4b7 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
      Inc(Result);
end;

procedure TDLT5as2HarvestScanTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2HarvestScanTest.SetupFixture;  // dl:ok too-many-exit-points@9b3c -- REVIEWED 2026-12-07 DTEST5A: guard-clause scanner transcribed from the runner
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2harvestscan', ['tests\autodoc\fixtures\docp3\harvest_scan.pas'], Src);
  var Fx: string:= TPath.Combine(Src, 'harvest_scan.pas');
  var Lines: TArray<string>:= TFile.ReadAllLines(Fx);
  var Res: array[0..9] of THarvest;
  var Lns: array[0..9] of Integer;
  for var I: Integer:= 0 to High(CASES) do
  begin
    Lns[I]:= FixtureDeclLine(Lines, CASES[I].Name, CASES[I].Section);
    FRec.Check('Fx' + CASES[I].Name, Lns[I] > 0, 'line=' + IntToStr(Lns[I]));
  end;
  for var I: Integer:= 0 to High(CASES) do
    Res[I]:= Harvest(Fx, Lns[I], FWork);
  var NoRun: string:= '';
  var Distinct: string:= '|';
  for var I: Integer:= 0 to High(CASES) do
  begin
    if (Res[I].Exit <> 0) or (Res[I].Reason = '') then
      NoRun:= NoRun + CASES[I].Name + ':exit=' + IntToStr(Res[I].Exit) + ':[' + Res[I].Out + '] || ';
    if not Distinct.Contains('|' + Res[I].Reason + '|') then
      Distinct:= Distinct + Res[I].Reason + '|';
  end;
  FRec.Check('ControlParsed', NoRun = '', NoRun);
  FRec.Check('ControlDistinct', Distinct.CountChar('|') >= 3, 'distinct=' + Distinct);  // dl:ok magic-literal@b29e -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  for var I: Integer:= 0 to High(CASES) do
    FRec.Check('Verdict' + CASES[I].Name, Res[I].Reason = CASES[I].Want, 'got=' + Res[I].Reason + ' lines=' + IntToStr(Res[I].Lines) + ' raw=[' + Res[I].Raw + ']');
  var Adj: THarvest:= Res[0];
  FRec.Check('AdjacentOneLine', Adj.Lines = 1, 'LINES=' + IntToStr(Adj.Lines));
  FRec.Check('AdjacentRawCarries', Adj.Raw.Contains('plain adjacent header'), 'raw=[' + Adj.Raw + ']');
  FRec.Check('AdjacentStartEnd', (Adj.Start > 0) and (Adj.Start = Adj.EndLine) and Lines[Adj.Start - 1].Contains('plain adjacent header'), 'start=' + IntToStr(Adj.Start) + ' end=' + IntToStr(Adj.EndLine));
  var Gap: THarvest:= Res[1];
  FRec.Check('BlankGapCommentAlone', (Gap.Lines = 1) and Gap.Raw.Contains('separated from the declaration'), 'LINES=' + IntToStr(Gap.Lines) + ' raw=[' + Gap.Raw + ']');
  for var I: Integer:= 0 to High(CASES) do
    if CASES[I].Want = 'NONE' then
      FRec.Check('None' + CASES[I].Name, (Res[I].Lines = 0) and (Res[I].Start = 0) and (Res[I].EndLine = 0) and (Res[I].Raw = ''),
        'lines=' + IntToStr(Res[I].Lines) + ' start=' + IntToStr(Res[I].Start) + ' end=' + IntToStr(Res[I].EndLine));

  var HiBefore: Integer:= HighBytes(TFile.ReadAllBytes(Fx));
  FRec.Check('ControlFixtureAscii', HiBefore = 0, 'high_bytes=' + IntToStr(HiBefore));
  var Scratch: TArray<string>:= Copy(Lines);
  Scratch[Lns[0] - 2]:= Scratch[Lns[0] - 2].Replace('plain', 'plain' + Char(LATIN1_E_ACUTE));
  var Tgt: string:= TPath.Combine(Src, 'harvest_scan_latin1.pas');
  TFile.WriteAllText(Tgt, string.Join(#13#10, Scratch) + #13#10, TEncoding.GetEncoding(CODEPAGE_LATIN1));
  var HiAfter: Integer:= HighBytes(TFile.ReadAllBytes(Tgt));
  FRec.Check('ControlOneHighByte', HiAfter = 1, 'high_bytes=' + IntToStr(HiAfter));
  var La: THarvest:= Harvest(Tgt, Lns[0], FWork);
  FRec.Check('NonAsciiRejected', La.Reason = 'NONASCII', 'got=' + La.Reason + ' out=[' + La.Out + ']');
  var Missing: THarvest:= Harvest(TPath.Combine(Src, 'no_such_file.pas'), 5, FWork);  // dl:ok magic-literal@1910 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  FRec.Check('ProbeMissingFileExit2', Missing.Exit = MISSING_FILE_EXIT, 'exit=' + IntToStr(Missing.Exit) + ' out=[' + Missing.Out + ']');
  var Oob: THarvest:= Harvest(Fx, Length(Lines) + LINES_BEYOND_EOF, FWork);
  FRec.Check('ProbeLineBeyondEof', (Oob.Exit = 0) and (Oob.Reason = 'NONE'), 'exit=' + IntToStr(Oob.Exit) + ' reason=' + Oob.Reason);
end;

procedure TDLT5as2HarvestScanTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2HarvestScanTest.FxCaseAdjacent;
begin
  Expect('FxCaseAdjacent');
end;

procedure TDLT5as2HarvestScanTest.FxCaseBlankGap;
begin
  Expect('FxCaseBlankGap');
end;

procedure TDLT5as2HarvestScanTest.FxCaseBanner;
begin
  Expect('FxCaseBanner');
end;

procedure TDLT5as2HarvestScanTest.FxCaseCommentedCode;
begin
  Expect('FxCaseCommentedCode');
end;

procedure TDLT5as2HarvestScanTest.FxCaseNoComment;
begin
  Expect('FxCaseNoComment');
end;

procedure TDLT5as2HarvestScanTest.FxCaseEmptyComment;
begin
  Expect('FxCaseEmptyComment');
end;

procedure TDLT5as2HarvestScanTest.FxCaseNestedBrace;
begin
  Expect('FxCaseNestedBrace');
end;

procedure TDLT5as2HarvestScanTest.FxCaseAlreadyDoc;
begin
  Expect('FxCaseAlreadyDoc');
end;

procedure TDLT5as2HarvestScanTest.FxCaseTrailer;
begin
  Expect('FxCaseTrailer');
end;

procedure TDLT5as2HarvestScanTest.FxCaseAfterEnd;
begin
  Expect('FxCaseAfterEnd');
end;

procedure TDLT5as2HarvestScanTest.ControlParsed;
begin
  Expect('ControlParsed');
end;

procedure TDLT5as2HarvestScanTest.ControlDistinct;
begin
  Expect('ControlDistinct');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseAdjacent;
begin
  Expect('VerdictCaseAdjacent');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseBlankGap;
begin
  Expect('VerdictCaseBlankGap');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseBanner;
begin
  Expect('VerdictCaseBanner');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseCommentedCode;
begin
  Expect('VerdictCaseCommentedCode');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseNoComment;
begin
  Expect('VerdictCaseNoComment');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseEmptyComment;
begin
  Expect('VerdictCaseEmptyComment');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseNestedBrace;
begin
  Expect('VerdictCaseNestedBrace');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseAlreadyDoc;
begin
  Expect('VerdictCaseAlreadyDoc');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseTrailer;
begin
  Expect('VerdictCaseTrailer');
end;

procedure TDLT5as2HarvestScanTest.VerdictCaseAfterEnd;
begin
  Expect('VerdictCaseAfterEnd');
end;

procedure TDLT5as2HarvestScanTest.AdjacentOneLine;
begin
  Expect('AdjacentOneLine');
end;

procedure TDLT5as2HarvestScanTest.AdjacentRawCarries;
begin
  Expect('AdjacentRawCarries');
end;

procedure TDLT5as2HarvestScanTest.AdjacentStartEnd;
begin
  Expect('AdjacentStartEnd');
end;

procedure TDLT5as2HarvestScanTest.BlankGapCommentAlone;
begin
  Expect('BlankGapCommentAlone');
end;

procedure TDLT5as2HarvestScanTest.NoneCaseNoComment;
begin
  Expect('NoneCaseNoComment');
end;

procedure TDLT5as2HarvestScanTest.NoneCaseAlreadyDoc;
begin
  Expect('NoneCaseAlreadyDoc');
end;

procedure TDLT5as2HarvestScanTest.ControlFixtureAscii;
begin
  Expect('ControlFixtureAscii');
end;

procedure TDLT5as2HarvestScanTest.ControlOneHighByte;
begin
  Expect('ControlOneHighByte');
end;

procedure TDLT5as2HarvestScanTest.NonAsciiRejected;
begin
  Expect('NonAsciiRejected');
end;

procedure TDLT5as2HarvestScanTest.ProbeMissingFileExit2;
begin
  Expect('ProbeMissingFileExit2');
end;

procedure TDLT5as2HarvestScanTest.ProbeLineBeyondEof;
begin
  Expect('ProbeLineBeyondEof');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2HarvestScanTest);

end.
