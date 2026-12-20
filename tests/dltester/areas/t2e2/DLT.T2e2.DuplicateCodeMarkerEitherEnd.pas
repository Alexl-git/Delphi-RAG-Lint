unit DLT.T2e2.DuplicateCodeMarkerEitherEnd;

/// <summary>A dl:ok duplicate-code marker on EITHER end of a cross-file clone pair suppresses the finding (and is not reported unused), the other pair is still reported, an unrelated marker is still unused, single-file lint stays within its scope, and a marker with a stale hash on the partner end suppresses nothing and is reported review-marker-stale.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (18 Checks -> 18 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_duplicate_code_marker_either_end.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fDuplicateCodeMarkerEitherEndTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRE: per-file lint anchors a within-file pair in uAlpha.</summary>
    [Test] procedure PerFileLintAnchorsWithinFilePair;
    /// <summary>PRE: the per-file pair is AlphaTwo (L2) also at AlphaOne (L1 < L2).</summary>
    [Test] procedure PerFilePairIsAlphaTwo;
    /// <summary>PRE: lint-all anchors the pair in uZeta naming uAlpha:L2 as the other end.</summary>
    [Test] procedure LintAllAnchorsPairInZeta;
    /// <summary>PRE: lint-all reports no duplicate-code anchored in uAlpha.</summary>
    [Test] procedure LintAllNoAnchorInAlpha;
    /// <summary>Control a: without a marker lint-all reports uZeta:Lz.</summary>
    [Test] procedure ControlNoMarkerReportsZeta;
    /// <summary>allow wrote a duplicate-code marker on uAlpha:L2.</summary>
    [Test] procedure AllowWroteMarker;
    /// <summary>lint-all: the marker at uAlpha:L2 is not reported unused.</summary>
    [Test] procedure PartnerMarkerNotUnused;
    /// <summary>lint-all: the uZeta:Lz finding is suppressed by its partner's marker.</summary>
    [Test] procedure ZetaFindingSuppressedByPartnerMarker;
    /// <summary>Control: the other uZeta pair is still reported.</summary>
    [Test] procedure ControlOtherPairStillReported;
    /// <summary>Control b: the marker on an unrelated line is still reported unused.</summary>
    [Test] procedure ControlUnrelatedMarkerUnused;
    /// <summary>Control c: lint uAlpha.pas after allow reports no duplicate-code.</summary>
    [Test] procedure ControlPerFileNoDuplicate;
    /// <summary>Control c: lint uAlpha.pas does not call the L2 marker unused.</summary>
    [Test] procedure ControlPerFileMarkerNotUnused;
    /// <summary>Control c: lint uZeta.pas alone reports no cross-file pair.</summary>
    [Test] procedure ControlZetaAloneNoCrossFile;
    /// <summary>NEG setup: the anchor window hashes differently from the partner window.</summary>
    [Test] procedure NegSetupHashesDiffer;
    /// <summary>NEG: the pair is still anchored at uZeta:Lz with uAlpha:L2 as partner.</summary>
    [Test] procedure NegPairStillAnchored;
    /// <summary>NEG: a stale partner marker does not suppress the finding.</summary>
    [Test] procedure NegStaleMarkerDoesNotSuppress;
    /// <summary>NEG: the partner line is reported review-marker-stale.</summary>
    [Test] procedure NegStaleMarkerReported;
    /// <summary>NEG: and it is not reported unused.</summary>
    [Test] procedure NegStaleMarkerNotUnused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir,
  System.Math;

const
  CloneBody = '  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);' + #13#10 +
    '  if LTotal > FUpperBound then LTotal := FUpperBound;' + #13#10 +
    '  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;' + #13#10 +
    '  LBuffer.Append(Format(''%s=%d'', [ASource.Caption, LScaled]));' + #13#10 +
    '  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);' + #13#10 +
    '  LTarget.Rebind(LScaled, FUpperBound - LTotal);' + #13#10 +
    '  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));' + #13#10 +
    '  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);' + #13#10 +
    '  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);' + #13#10 +
    '  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);' + #13#10 +
    '  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);' + #13#10 +
    '  FLogger.Trace(''rebind'', LStatus, LTarget.Id, LScaled, LRatio);';
  TailText = '  LQuota := AllocateQuota(LTarget.Id, LScaled div 4, FRetentionLimit);' + #13#10 +
    '  if LQuota.Exhausted then NotifyQuota(ASource.Caption, LQuota.Remaining);' + #13#10 +
    '  FJournal.Record(LTarget.Id, LQuota.Remaining, LStatus, FEpochCounter);' + #13#10 +
    '  Inc(FEpochCounter, LQuota.Remaining + FOffsetBase);' + #13#10 +
    '  LDigest := HashCombine(LDigest, LQuota.Remaining xor LTarget.Id);' + #13#10 +
    '  FAudit.Push(LDigest, LStatus, FEpochCounter, ASource.Handle);';
  TailFText = '  LSpan := MeasureSpan(LTarget.Id, FWindowStart, FWindowEnd, LScaled);' + #13#10 +
    '  if LSpan.Overflow then ClampWindow(FWindowStart, FWindowEnd, LSpan.Width);' + #13#10 +
    '  FMonitor.Observe(LSpan.Width, LSpan.Height, ASource.Beta, FEpochCounter);' + #13#10 +
    '  LChecksum := Crc32Update(LChecksum, LSpan.Width * LSpan.Height);' + #13#10 +
    '  FTrail.Enqueue(LChecksum, LSpan, ASource.Alpha, LStatus);';

function RoutineText(const pName, pTail: string): string;
begin
  Result:= 'function ' + pName + '(const ASource: TSourceRec): Boolean;' + #13#10 + 'var' + #13#10 + '  LTotal, LScaled: Integer;' + #13#10 +
    '  LRatio: Double;' + #13#10 + '  LTarget: TTarget;' + #13#10 + '  LBuffer: TStringBuilder;' + #13#10 + '  LStatus: string;' + #13#10 +
    '  LQuota: TQuota;' + #13#10 + '  LDigest: Cardinal;' + #13#10 + 'begin' + #13#10 + '  Result := True;' + #13#10 + '  LTotal := 0;' + #13#10 +
    '  LDigest := 0;' + #13#10 + '  LBuffer := TStringBuilder.Create;' + #13#10 + CloneBody + #13#10 + pTail + #13#10 + '  LBuffer.Free;' + #13#10 + 'end;';
end;

function UnitText(const pUnit, pOne, pTwo, pTail1, pTail2: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + #13#10 + 'interface' + #13#10 + 'function ' + pOne + '(const ASource: TSourceRec): Boolean;' + #13#10 +
    'function ' + pTwo + '(const ASource: TSourceRec): Boolean;' + #13#10 + 'implementation' + #13#10 +
    'uses System.SysUtils, System.Classes, System.Generics.Collections, uShared;' + #13#10 +
    RoutineText(pOne, pTail1) + #13#10 + #13#10 + RoutineText(pTwo, pTail2) + #13#10 + 'end.' + #13#10;
end;

function DupAt(const pOut: string; const pFile: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pOut.Split([#10]) do
    if TRegEx.IsMatch(L, '\\' + TRegEx.Escape(pFile) + ':(\d+):\d+\s+\[info\] duplicate-code:') then
      Result:= Result + [L.TrimRight];
end;

function LineOfHit(const pHit, pFile: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pHit, '\\' + TRegEx.Escape(pFile) + ':(\d+):');
  Result:= 0;
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value);
end;

function CountMatch(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

function Joined(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

function MarkerLines(const pOut, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pOut.Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then
      Result:= Result + L.TrimRight + ' | ';
end;

procedure WriteLines(const pPath: string; const pLines: TList<string>);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines.ToArray) + #13#10, TEncoding.ASCII);
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dupmark');
  var Alpha: string:= TPath.Combine(FWork, 'uAlpha.pas');
  var Zeta: string:= TPath.Combine(FWork, 'uZeta.pas');
  var Db: string:= TPath.Combine(FWork, 'dup.sqlite');
  TT2e.Put(Alpha, UnitText('uAlpha', 'AlphaOne', 'AlphaTwo', TailFText, TailText));
  TT2e.Put(Zeta, UnitText('uZeta', 'ZetaOne', 'ZetaPlus', TailFText, TailText));
  TT2e.Eng(['index', FWork, '--db', Db]);
  var PerFile: string:= TT2e.Eng(['lint', Alpha, '--db', Db]).Both;
  var PfDup: TArray<string>:= DupAt(PerFile, 'uAlpha.pas');
  FO.Rec('PerFileLintAnchorsWithinFilePair', Length(PfDup) >= 1, PerFile);
  var L2: Integer:= 0;
  var L1: Integer:= 0;
  for var H: string in PfDup do
    begin
      L2:= Max(L2, LineOfHit(H, 'uAlpha.pas'));
      var M: TMatch:= TRegEx.Match(H, 'also at .*uAlpha\.pas:(\d+)$');
      if M.Success then
        L1:= StrToInt(M.Groups[1].Value);
    end;
  FO.Rec('PerFilePairIsAlphaTwo', (L1 > 0) and (L1 < L2), 'L1=' + IntToStr(L1) + ' L2=' + IntToStr(L2));
  var All0: string:= TT2e.Eng(['lint-all', '--db', Db, '--quiet']).Both;
  var ZDup0: TArray<string>:= [];
  for var H: string in DupAt(All0, 'uZeta.pas') do
    if TRegEx.IsMatch(H, 'also at .*uAlpha\.pas:' + IntToStr(L2) + '$') then
      ZDup0:= ZDup0 + [H];
  FO.Rec('LintAllAnchorsPairInZeta', Length(ZDup0) = 1, 'L2=' + IntToStr(L2) + ' :: ' + All0);
  FO.Rec('LintAllNoAnchorInAlpha', Length(DupAt(All0, 'uAlpha.pas')) = 0, Joined(DupAt(All0, 'uAlpha.pas')));
  var Lz: Integer:= 0;
  if Length(ZDup0) >= 1 then
    Lz:= LineOfHit(ZDup0[0], 'uZeta.pas');
  FO.Rec('ControlNoMarkerReportsZeta', Lz > 0, 'Lz=' + IntToStr(Lz));
  var Al: string:= TT2e.Eng(['allow', Alpha, '--fix-line', IntToStr(L2), '--fix-rule', 'duplicate-code', '--apply']).Both;
  var MarkerLine: string:= '';
  if (L2 > 0) and (L2 <= Length(TFile.ReadAllLines(Alpha))) then
    MarkerLine:= TFile.ReadAllLines(Alpha)[L2 - 1];
  FO.Rec('AllowWroteMarker', TRegEx.IsMatch(MarkerLine, 'dl:ok duplicate-code@[0-9a-f]{4}'), MarkerLine + ' :: ' + Al);
  var Ls: TList<string>:= TList<string>.Create;
  try
    Ls.AddRange(TFile.ReadAllLines(Alpha));
    var IfaceAt: Integer:= Ls.IndexOf('interface');
    Ls[IfaceAt]:= 'interface // dl:ok duplicate-code@1234 -- REVIEWED 2026-09-24 control: reviews nothing';
    WriteLines(Alpha, Ls);
    TT2e.Eng(['index', FWork, '--db', Db]);
    var All1: string:= TT2e.Eng(['lint-all', '--db', Db, '--quiet']).Both;
    var Rev: string:= MarkerLines(All1, 'review-marker');
    FO.Rec('PartnerMarkerNotUnused', not TRegEx.IsMatch(All1, 'uAlpha\.pas:' + IntToStr(L2) + ':\d+\s+\[hint\] review-marker-unused'), Rev);
    var ZDup1: TArray<string>:= [];
    for var H: string in DupAt(All1, 'uZeta.pas') do
      if TRegEx.IsMatch(H, 'uZeta\.pas:' + IntToStr(Lz) + ':') then
        ZDup1:= ZDup1 + [H];
    FO.Rec('ZetaFindingSuppressedByPartnerMarker', Length(ZDup1) = 0, Joined(ZDup1));
    FO.Rec('ControlOtherPairStillReported', CountMatch(DupAt(All1, 'uZeta.pas'), 'also at .*uAlpha\.pas:' + IntToStr(L1) + '$') = 1, Joined(DupAt(All1, 'uZeta.pas')));
    FO.Rec('ControlUnrelatedMarkerUnused', TRegEx.Matches(All1, 'uAlpha\.pas:' + IntToStr(IfaceAt + 1) + ':\d+\s+\[hint\] review-marker-unused').Count = 1, Rev);
    var Pf1: string:= TT2e.Eng(['lint', Alpha, '--db', Db]).Both;
    FO.Rec('ControlPerFileNoDuplicate', Length(DupAt(Pf1, 'uAlpha.pas')) = 0, Pf1);
    FO.Rec('ControlPerFileMarkerNotUnused', not TRegEx.IsMatch(Pf1, ':' + IntToStr(L2) + ':\d+\s+\[hint\] review-marker-unused'), Pf1);
    var Pz: string:= TT2e.Eng(['lint', Zeta, '--db', Db]).Both;
    FO.Rec('ControlZetaAloneNoCrossFile', CountMatch(DupAt(Pz, 'uZeta.pas'), 'uAlpha\.pas') = 0, Pz);
    var ZText: string:= TFile.ReadAllText(Zeta);
    TT2e.Eng(['allow', Zeta, '--fix-line', IntToStr(Lz), '--fix-rule', 'duplicate-code', '--apply']);
    var AnchorHash: string:= '';
    var ZLines: TArray<string>:= TFile.ReadAllLines(Zeta);
    if (Lz > 0) and (Lz <= Length(ZLines)) then  // Lz = 0: no Zeta finding (ControlNoMarkerReportsZeta already failed)
    begin
      var AM: TMatch:= TRegEx.Match(ZLines[Lz - 1], 'dl:ok duplicate-code@([0-9a-f]{4})');
      if AM.Success then
        AnchorHash:= AM.Groups[1].Value;
    end;
    TFile.WriteAllText(Zeta, ZText, TEncoding.ASCII);
    var PartnerHash: string:= '';
    var PM: TMatch:= TRegEx.Match(MarkerLine, 'dl:ok duplicate-code@([0-9a-f]{4})');
    if PM.Success then
      PartnerHash:= PM.Groups[1].Value;
    FO.Rec('NegSetupHashesDiffer', (AnchorHash <> '') and (PartnerHash <> '') and (AnchorHash <> PartnerHash), 'anchor=' + AnchorHash + ' partner=' + PartnerHash);
    Ls.Free;
    Ls:= TList<string>.Create;
    Ls.AddRange(TFile.ReadAllLines(Alpha));
    if (L2 > 0) and (L2 <= Ls.Count) then  // L2 = 0: no per-file pair (PerFilePairIsAlphaTwo already failed)
      Ls[L2 - 1]:= Ls[L2 - 1].Replace('duplicate-code@' + PartnerHash, 'duplicate-code@' + AnchorHash);
    WriteLines(Alpha, Ls);
    TT2e.Eng(['index', FWork, '--db', Db]);
    var All2: string:= TT2e.Eng(['lint-all', '--db', Db, '--quiet']).Both;
    var Rev2: string:= MarkerLines(All2, 'review-marker');
    FO.Rec('NegPairStillAnchored', CountMatch(DupAt(All2, 'uZeta.pas'), 'uZeta\.pas:' + IntToStr(Lz) + ':.*also at .*uAlpha\.pas:' + IntToStr(L2) + '$') = 1, Joined(DupAt(All2, 'uZeta.pas')));
    FO.Rec('NegStaleMarkerDoesNotSuppress', CountMatch(DupAt(All2, 'uZeta.pas'), 'uZeta\.pas:' + IntToStr(Lz) + ':') = 1, Joined(DupAt(All2, 'uZeta.pas')));
    FO.Rec('NegStaleMarkerReported', TRegEx.Matches(All2, 'uAlpha\.pas:' + IntToStr(L2) + ':\d+\s+\[hint\] review-marker-stale').Count = 1, Rev2);
    FO.Rec('NegStaleMarkerNotUnused', not TRegEx.IsMatch(All2, 'uAlpha\.pas:' + IntToStr(L2) + ':\d+\s+\[hint\] review-marker-unused'), Rev2);
  finally
    Ls.Free;
  end;
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.PerFileLintAnchorsWithinFilePair;
begin
  FO.Expect('PerFileLintAnchorsWithinFilePair');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.PerFilePairIsAlphaTwo;
begin
  FO.Expect('PerFilePairIsAlphaTwo');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.LintAllAnchorsPairInZeta;
begin
  FO.Expect('LintAllAnchorsPairInZeta');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.LintAllNoAnchorInAlpha;
begin
  FO.Expect('LintAllNoAnchorInAlpha');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlNoMarkerReportsZeta;
begin
  FO.Expect('ControlNoMarkerReportsZeta');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.AllowWroteMarker;
begin
  FO.Expect('AllowWroteMarker');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.PartnerMarkerNotUnused;
begin
  FO.Expect('PartnerMarkerNotUnused');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ZetaFindingSuppressedByPartnerMarker;
begin
  FO.Expect('ZetaFindingSuppressedByPartnerMarker');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlOtherPairStillReported;
begin
  FO.Expect('ControlOtherPairStillReported');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlUnrelatedMarkerUnused;
begin
  FO.Expect('ControlUnrelatedMarkerUnused');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlPerFileNoDuplicate;
begin
  FO.Expect('ControlPerFileNoDuplicate');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlPerFileMarkerNotUnused;
begin
  FO.Expect('ControlPerFileMarkerNotUnused');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.ControlZetaAloneNoCrossFile;
begin
  FO.Expect('ControlZetaAloneNoCrossFile');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.NegSetupHashesDiffer;
begin
  FO.Expect('NegSetupHashesDiffer');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.NegPairStillAnchored;
begin
  FO.Expect('NegPairStillAnchored');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.NegStaleMarkerDoesNotSuppress;
begin
  FO.Expect('NegStaleMarkerDoesNotSuppress');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.NegStaleMarkerReported;
begin
  FO.Expect('NegStaleMarkerReported');
end;

procedure TDLT2fDuplicateCodeMarkerEitherEndTest.NegStaleMarkerNotUnused;
begin
  FO.Expect('NegStaleMarkerNotUnused');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fDuplicateCodeMarkerEitherEndTest);

end.
