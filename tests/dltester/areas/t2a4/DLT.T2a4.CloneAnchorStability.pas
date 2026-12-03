unit DLT.T2a4.CloneAnchorStability;

/// <summary>A duplicate-code finding must not move because some OTHER file changed: uKeepA / uKeepB are byte-identical in
/// five states and hold the only clones; uEdit (a disjoint vocabulary) only changes the token population. The uKeep
/// findings must be identical across all states, and every state must actually FIND clones (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_clone_anchor_stability.ps1 (2 checks -> 2 tests, same expectations; the fixture is
/// generated here exactly as the runner generates it: filler sizes 0, 7, 23, 40, 61). Category t2a4.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_clone_anchor_stability.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CloneAnchorStabilityTest = class
  strict private
    FWork: string;
    FFindings: TList<string>;
    FCounts: TList<Integer>;
    function CloneUnit(const pName: string; const pProcs: array of string): string;
    function OtherUnit(pFiller: Integer): string;
    function KeepFindings(const pDir: string): string;
  public
    /// <summary>Writes the five states, indexes and lints each once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>POSITIVE CONTROL: every state reports at least 2 uKeep clone findings.</summary>
    [Test] procedure EveryStateFindsClones;
    /// <summary>The uKeep findings are identical across all 5 states.</summary>
    [Test] procedure FindingsIdenticalAcrossStates;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a4.Common;

const
  CLONE_BODY: array[0..11] of string = (
    '  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);',
    '  if LTotal > FUpperBound then LTotal := FUpperBound;',
    '  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;',
    '  LBuffer.Append(Format(''%s=%d'', [ASource.Caption, LScaled]));',
    '  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);',
    '  LTarget.Rebind(LScaled, FUpperBound - LTotal);',
    '  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));',
    '  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);',
    '  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);',
    '  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);',
    '  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);',
    '  FLogger.Trace(''rebind'', LStatus, LTarget.Id, LScaled, LRatio);');
  FILLERS: array[0..4] of Integer = (0, 7, 23, 40, 61);

function TDLT2a4CloneAnchorStabilityTest.CloneUnit(const pName: string; const pProcs: array of string): string;
begin
  var S: string:= 'unit ' + pName + ';' + #13#10 + 'interface' + #13#10 + 'type' + #13#10 + '  TTarget = class' + #13#10 + '    Id: Integer;' + #13#10 +
    '    procedure Rebind(A, B: Integer);' + #13#10 + '  end;' + #13#10 + '  TSourceRec = record' + #13#10 + '    Alpha, Beta, Handle: Integer;' + #13#10 +
    '    Caption: string;' + #13#10 + '  end;' + #13#10;
  for var P: string in pProcs do
    S:= S + 'function ' + P + '(const ASource: TSourceRec): Boolean;' + #13#10;
  S:= S + 'implementation' + #13#10 + 'uses System.SysUtils, System.Classes, System.Generics.Collections;' + #13#10;
  for var P: string in pProcs do
  begin
    S:= S + 'function ' + P + '(const ASource: TSourceRec): Boolean;' + #13#10 + 'var' + #13#10 + '  LTotal, LScaled: Integer;' + #13#10 +
      '  LRatio: Double;' + #13#10 + '  LTarget: TTarget;' + #13#10 + '  LBuffer: TStringBuilder;' + #13#10 + '  LStatus: string;' + #13#10 +
      'begin' + #13#10 + '  Result := True;' + #13#10 + '  LTotal := 0;' + #13#10 + '  LBuffer := TStringBuilder.Create;' + #13#10;
    for var L: string in CLONE_BODY do
      S:= S + L + #13#10;
    S:= S + '  LBuffer.Free;' + #13#10 + 'end;' + #13#10 + #13#10;
  end;
  Result:= S + 'end.' + #13#10;
end;

function TDLT2a4CloneAnchorStabilityTest.OtherUnit(pFiller: Integer): string;
const
  MARKERS = 14;
begin
  var Marks, Zetas, Body, Pad: string;
  for var I: Integer:= 0 to MARKERS - 1 do
  begin
    Marks:= Marks + Format('    Marker%d: Integer;', [I]) + #13#10;
    Zetas:= Zetas + Format('  FZeta%d: Integer;', [I]) + #13#10;
    Body:= Body + Format('  FZeta%d := DecodeQuadrant(APacket.Marker%d, FEpoch);', [I, I]) + #13#10 +
      Format('  if FZeta%d > FCeiling then FCeiling := FZeta%d;', [I, I]) + #13#10;
  end;
  for var K: Integer:= 1 to pFiller do
    Pad:= Pad + Format('function Pad%d(A: Integer): Integer;', [K]) + #13#10 + 'begin' + #13#10 +
      Format('  Result := A * %d + %d;', [K + 2, K + 3]) + #13#10 + '  if Result < 0 then Result := 0;' + #13#10 +  // dl:ok magic-literal@9940 -- REVIEWED 2026-12-03 DTEST2a: filler arithmetic ported verbatim from the runner's generated unit
      Format('  Result := Result mod (%d + 1);', [K + 7]) + #13#10 + 'end;' + #13#10 + #13#10;  // dl:ok magic-literal@f01c -- REVIEWED 2026-12-03 DTEST2a: filler arithmetic ported verbatim from the runner's generated unit
  Result:= 'unit uEdit;' + #13#10 + 'interface' + #13#10 + 'type' + #13#10 + '  TPacket = record' + #13#10 + Marks + '  end;' + #13#10 + 'var' + #13#10 + Zetas +
    '  FCeiling, FEpoch: Integer;' + #13#10 + 'procedure Absorb0(const APacket: TPacket);' + #13#10 + 'procedure Absorb1(const APacket: TPacket);' + #13#10 +
    'implementation' + #13#10 + 'uses System.SysUtils;' + #13#10 + 'function DecodeQuadrant(A, B: Integer): Integer;' + #13#10 + 'begin' + #13#10 +
    '  Result := A * 3 + B;' + #13#10 + 'end;' + #13#10 + 'procedure Absorb0(const APacket: TPacket);' + #13#10 + 'begin' + #13#10 + Body + 'end;' + #13#10 +
    'procedure Absorb1(const APacket: TPacket);' + #13#10 + 'begin' + #13#10 + Body + 'end;' + #13#10 + Pad + 'end.' + #13#10;
end;

function TDLT2a4CloneAnchorStabilityTest.KeepFindings(const pDir: string): string;
begin
  var Db: string:= TPath.Combine(pDir, 'x.sqlite');
  TDLEngine.Run(['index', pDir, '--db', Db], FWork);
  var Out_: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--output', TPath.Combine(FWork, 'lint-report.txt')], FWork);
  var Keep: TList<string>:= TList<string>.Create;
  try
    for var L: string in Out_.OutLines do
      if L.Contains('duplicate-code') and L.Contains('uKeep') then
        Keep.Add(L.Replace(pDir + '\', ''));
    Keep.Sort;
    FCounts.Add(Keep.Count);
    Result:= '';
    for var K: string in Keep do
      Result:= Result + K + #10;
  finally
    Keep.Free;
  end;
end;

procedure TDLT2a4CloneAnchorStabilityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cloneanchor');
  FFindings:= TList<string>.Create;
  FCounts:= TList<Integer>.Create;
  var KeepHashes: array[0..1] of string;
  for var F: Integer in FILLERS do
  begin
    var D: string:= TPath.Combine(FWork, 'S' + IntToStr(F));
    TDirectory.CreateDirectory(D);
    var A: string:= CloneUnit('uKeepA', ['AlphaOne', 'AlphaTwo']);
    var B: string:= CloneUnit('uKeepB', ['BetaOne', 'BetaTwo']);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(D, 'uKeepA.pas'), A);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(D, 'uKeepB.pas'), B);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(D, 'uEdit.pas'), OtherUnit(F));
    if F = FILLERS[0] then
    begin
      KeepHashes[0]:= THashMD5.GetHashString(A);
      KeepHashes[1]:= THashMD5.GetHashString(B);
    end
    else
      Assert.IsTrue((KeepHashes[0] = THashMD5.GetHashString(A)) and (KeepHashes[1] = THashMD5.GetHashString(B)),
        'uKeep files differ between states -- the fixture is broken');
    FFindings.Add(KeepFindings(D));
  end;
end;

procedure TDLT2a4CloneAnchorStabilityTest.TearDownFixture;
begin
  FFindings.Free;
  FCounts.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CloneAnchorStabilityTest.EveryStateFindsClones;
begin
  var Low: Integer:= 0;
  var Shown: string:= '';
  for var C: Integer in FCounts do
  begin
    if C < 2 then Inc(Low);
    Shown:= Shown + IntToStr(C) + ',';
  end;
  Assert.AreEqual(0, Low, 'states with fewer than 2 findings; counts=' + Shown);
end;

procedure TDLT2a4CloneAnchorStabilityTest.FindingsIdenticalAcrossStates;
begin
  var Distinct: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var S: string in FFindings do
      Distinct.AddOrSetValue(S, True);
    Assert.IsTrue(Distinct.Count = 1, Format('%d distinct result sets across 5 states', [Distinct.Count]));
  finally
    Distinct.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CloneAnchorStabilityTest);

end.
