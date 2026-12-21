unit DLT.T4cs1.BatterySkipVerifiedGuard;

/// <summary>Twin of run_battery_skipverified_guard.ps1 (1.67 TWINVERIFY): `tests\run_battery.ps1 -SkipVerified &lt;file&gt;`
/// leaves out every runner the file lists (an absolute path, a repo-relative path; a comment, a blank line and a runner
/// that does not exist are tolerated) and prints how many it skipped and how many it could not find; without the switch
/// the selection is unchanged; a missing file is exit 2, never a silent full run.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). The two planted runners are the first two
/// runners `-List` prints (the old runner named two fixed runner files, which a retirement would delete); the
/// positive control (both are listed without the switch) proves their absence under the switch is the switch's doing.
/// Spawns pwsh against the PowerShell driver tests\run_battery.ps1 (PWSH-ALLOW row, retires with the driver).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_skipverified_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatterySkipVerifiedGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the driver's -List five times (plain, with the switch, with a missing file).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SkipVerifiedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_CONTROL = 'positive control: -List without the switch lists both planted runners';
  ID_NO_LINE = 'default run prints no skipped-by-twin line';
  ID_EXIT0 = '-SkipVerified exits 0';
  ID_ABS = '-SkipVerified drops the runner named by an absolute path';
  ID_REL = '-SkipVerified drops the runner named by a relative path';
  ID_KEEPS = '-SkipVerified keeps every other runner';
  ID_COUNT = '-SkipVerified prints how many it skipped (2)';
  ID_NOTFOUND = '-SkipVerified reports the listed runner it could not find (1)';
  ID_MISSING = 'a missing -SkipVerified file is an error (exit 2), never a silent full run';
  RUNNER_LINE_RX = '^tests/.+\.ps1$';
  PLANTED = 2;
  MISSING_EXIT = 2;

/// <summary>The lines of pText that are a listed runner (tests/...ps1).</summary>
function Listed(const pText: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pText.Split([#10]) do
    if TT4cs1.Rx(Trim(L), RUNNER_LINE_RX) then
      Result:= Result + [Trim(L)];
end;

/// <summary>True when pList holds pItem.</summary>
function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then
      Exit(True);
end;

/// <summary>Number of lines of pText matching pPattern.</summary>
function CountMatching(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if TT4cs1.Rx(L, pPattern) then
      Inc(Result);
end;

procedure TDLT4cs1BatterySkipVerifiedGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1skipver');
  try
    var Bat: string:= TDLPaths.Repo('tests\run_battery.ps1');
    var R0: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List']);
    var Base: TArray<string>:= Listed(R0.Both);
    var A: string:= '';
    var B: string:= '';
    if Length(Base) >= PLANTED then
    begin
      A:= Base[0];
      B:= Base[1];
    end;
    FRec.Add(ID_CONTROL, (A <> '') and (B <> '') and Has(Base, A) and Has(Base, B), 'listed=' + IntToStr(Length(Base)));
    FRec.Add(ID_NO_LINE, CountMatching(R0.Both, 'skipped \d+ runner') = 0);
    // one absolute Windows path, one repo-relative path, a comment, a blank line and a runner that does not exist
    var Abs: string:= TDLPaths.Repo(A.Replace('/', '\'));
    var F: string:= TPath.Combine(Fx.Work, 'VERIFIED.txt');
    TFile.WriteAllText(F, '# proven twins'#13#10 + Abs + #13#10#13#10 + B + #13#10'tests/autotest/run_no_such_runner_xyz.ps1'#13#10, TEncoding.ASCII);
    var R1: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-SkipVerified', F]);
    var Skip: TArray<string>:= Listed(R1.Both);
    FRec.Add(ID_EXIT0, R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add(ID_ABS, (A <> '') and not Has(Skip, A));
    FRec.Add(ID_REL, (B <> '') and not Has(Skip, B));
    FRec.Add(ID_KEEPS, Length(Skip) = Length(Base) - PLANTED, 'base=' + IntToStr(Length(Base)) + ' skip=' + IntToStr(Length(Skip)));
    FRec.Add(ID_COUNT, CountMatching(R1.Both, 'SkipVerified.*skipped 2 runner') = 1);
    FRec.Add(ID_NOTFOUND, CountMatching(R1.Both, 'not found.*: 1\b') = 1);
    var R2: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-SkipVerified', TPath.Combine(Fx.Work, 'nope.txt')]);
    FRec.Add(ID_MISSING, R2.ExitCode = MISSING_EXIT, 'exit=' + IntToStr(R2.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatterySkipVerifiedGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatterySkipVerifiedGuardTest.T1SkipVerifiedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SkipVerifiedCheck', [ID_CONTROL, ID_NO_LINE, ID_EXIT0, ID_ABS, ID_REL, ID_KEEPS, ID_COUNT, ID_NOTFOUND, ID_MISSING]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatterySkipVerifiedGuardTest);

end.
