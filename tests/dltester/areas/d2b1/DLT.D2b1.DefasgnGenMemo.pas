unit DLT.D2b1.DefasgnGenMemo;

/// <summary>The memoised gen-set of the definite-assignment lattice agrees with a direct transfer:
/// DRAGLINT_VERIFY_GEN=1 reports no EDefAsgnGenMismatch and leaves the findings identical; the
/// deliberately corrupted DRAGLINT_VERIFY_GEN=break IS caught (the self-check is not inert); a run
/// without the variable is clean; and the fixture re-visits blocks so the memo is actually used.</summary>
/// <remarks>Twin of tests\autotest\run_defasgn_gen_memo.ps1 (8 checks -> 8 tests, same expectations; the
/// fixture text is areas\d2b1\fixtures\uGen.pas.txt; the environment variables are set around each
/// in-process lint-all and removed afterwards). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_defasgn_gen_memo.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDefAsgnMemoTest = class
  strict private
    FWork: string;
    FDb: string;
    FPlain: string;
    FPlainProf: string;
    FVerified: string;
    FBroken: string;
    function RunLint(const pVerify: string; pProfile: Boolean): string;
    function FindingsOnly(const pText: string): string;
    function FindingCount(const pText: string): Integer;
  public
    /// <summary>Indexes the fixture and runs the four lint-all variants once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V1 the fixture produces findings at all.</summary>
    [Test] procedure V1FixtureHasFindings;
    /// <summary>V1 definite-assignment actually ran (a flow finding is present).</summary>
    [Test] procedure V1FlowFindingPresent;
    /// <summary>V1 the per-lattice profile line was parsed.</summary>
    [Test] procedure V1ProfileLineParsed;
    /// <summary>V1 the fixture RE-VISITS blocks (ratio above 1.0).</summary>
    [Test] procedure V1FixtureRevisitsBlocks;
    /// <summary>V2 no gen-set mismatch under DRAGLINT_VERIFY_GEN=1.</summary>
    [Test] procedure V2NoMismatchWhenVerified;
    /// <summary>V2 findings are identical with and without the self-check.</summary>
    [Test] procedure V2FindingsIdentical;
    /// <summary>V3 CONTROL an injected fault IS caught (DRAGLINT_VERIFY_GEN=break).</summary>
    [Test] procedure V3InjectedFaultCaught;
    /// <summary>V3 CONTROL the fault mode is not the default (plain run is clean).</summary>
    [Test] procedure V3PlainRunClean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.D2b1.Common,
  DLT.FX,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  ENV_VERIFY = 'DRAGLINT_VERIFY_GEN';
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  MISMATCH = 'EDefAsgnGenMismatch';
  SPAWN_TIMEOUT_MS = 300000;  // lint-all of the one-unit fixture; a hard cap, not a pace

function TDLD2bDefAsgnMemoTest.RunLint(const pVerify: string; pProfile: Boolean): string;
begin
  SetEnvironmentVariable(ENV_VERIFY, nil);
  SetEnvironmentVariable(ENV_PROFILE, nil);
  if pVerify <> '' then
    SetEnvironmentVariable(ENV_VERIFY, PChar(pVerify));
  if pProfile then
    SetEnvironmentVariable(ENV_PROFILE, '1');
  try
    // SPAWNED (TDLProcess, not TFX.Document, which runs in-process since 1.66 INPROC): the engine reads both
    // variables once per process, so an in-process run would not see the change (TAILS166-D: V3 went RED).
    var Exe: string:= TDLPaths.EngineExe;
    if Exe = '' then
      raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE or build src\cli)');
    var P: TDLProcResult:= TDLProcess.Run(Exe, ['lint-all', '--db', FDb, '--rules-dir', TDLPaths.Repo('rules')], FWork, SPAWN_TIMEOUT_MS);
    Result:= P.StdOut + P.StdErr;
  finally
    SetEnvironmentVariable(ENV_VERIFY, nil);
    SetEnvironmentVariable(ENV_PROFILE, nil);
  end;
end;

function TDLD2bDefAsgnMemoTest.FindingsOnly(const pText: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var Line: string in pText.Split([#10]) do
      if TRegEx.IsMatch(Line, ':\d+:\d+\s+\[(error|warning|info|hint)\]') then
        L.Add(Line.TrimRight([#13]));
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareStr(pA, pB);
      end));
    Result:= string.Join(#10, L.ToArray);
  finally
    L.Free;
  end;
end;

function TDLD2bDefAsgnMemoTest.FindingCount(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, ':\d+:\d+\s+\[(error|warning|info|hint)\]').Count;
end;

procedure TDLD2bDefAsgnMemoTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('defasgnmemo', ['uGen.pas.txt'], Src);
  FDb:= TPath.Combine(FWork, 'gen.sqlite');
  TFX.Index(Src, FDb, FWork);
  FPlain:= RunLint('', False);
  FPlainProf:= RunLint('', True);
  FVerified:= RunLint('1', False);
  FBroken:= RunLint('break', False);
end;

procedure TDLD2bDefAsgnMemoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDefAsgnMemoTest.V1FixtureHasFindings;
begin
  Assert.IsTrue(FindingCount(FPlain) > 0, 'no findings: V2 would compare two empty sets');
end;

procedure TDLD2bDefAsgnMemoTest.V1FlowFindingPresent;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPlain, 'used-before-assignment|function-result-not-set|overwrite-before-read'),
    'no definite-assignment-driven rule fired: the memoised path may never have been entered');
end;

procedure TDLD2bDefAsgnMemoTest.V1ProfileLineParsed;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPlainProf, 'TDefiniteAssignment\s+[0-9.]+ s\s+\(([0-9.]+) visit'),
    'no TDefiniteAssignment line under DRAGLINT_PROFILE: the solver counters are gone');
end;

procedure TDLD2bDefAsgnMemoTest.V1FixtureRevisitsBlocks;
begin
  var M: TMatch:= TRegEx.Match(FPlainProf, 'TDefiniteAssignment\s+[0-9.]+ s\s+\(([0-9.]+) visit');
  Assert.IsTrue(M.Success, 'profile line present');
  var Ratio: Double:= StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant);
  Assert.IsTrue(Ratio > 1.0, Format('visits/block = %s: with one visit per block the memo tests nothing', [M.Groups[1].Value]));
end;

procedure TDLD2bDefAsgnMemoTest.V2NoMismatchWhenVerified;
begin
  Assert.IsFalse(FVerified.Contains(MISMATCH), 'the memoised gen-set disagreed with a direct transfer');
end;

procedure TDLD2bDefAsgnMemoTest.V2FindingsIdentical;
begin
  Assert.AreEqual(FindingsOnly(FPlain), FindingsOnly(FVerified), 'the self-check must observe, never change');
end;

procedure TDLD2bDefAsgnMemoTest.V3InjectedFaultCaught;
begin
  Assert.IsTrue(FBroken.Contains(MISMATCH), 'the deliberately corrupted value was NOT reported: the self-check is inert');
end;

procedure TDLD2bDefAsgnMemoTest.V3PlainRunClean;
begin
  Assert.IsFalse(FPlain.Contains(MISMATCH), 'a run with no DRAGLINT_VERIFY_GEN reported a mismatch');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDefAsgnMemoTest);

end.
