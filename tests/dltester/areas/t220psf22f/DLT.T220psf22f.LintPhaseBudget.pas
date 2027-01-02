unit DLT.T220psf22f.LintPhaseBudget;

/// <summary>Twin of run_v1511_lint_phase_budget.ps1: no lint phase of a big unit may dominate (15 s per phase, 60 s total), and a 0.0001 s threshold must trip on the very same [lint-phase] table (the check can fail).</summary>
/// <remarks>Category timing: the shard of that name runs when no other one does, the limits are seconds. The runner SKIPped (exit 77) without a big project index (DL_V1511_DB), so it guarded nothing here. The twin indexes a copy of src\storage\DRagLint.Storage.SQLite.pas into a scratch DB itself, lints a second copy of that unit against it with DRAGLINT_PROFILE=1 and reads the [lint-phase] table from stderr. One test per Check of the runner (same ids). The scenario runs once in SetupFixture. Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_lint_phase_budget.ps1 twin.</summary>
  [TestFixture]
  [Category('timing')]
  TDLT220psf22fLintPhaseBudgetTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintPhaseBudgetCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.Temp,
  DLT.T3s1.Common;

const
  MAX_PHASE_S = 15.0;
  MAX_TOTAL_S = 60.0;
  TINY_S = 0.0001;
  RUN_TIMEOUT_MS = 600000;
  { The same limits as shares of the time in which the frozen release 1.62 lints the same file: measured 0.26 and 0.45 of it on 2027-01-01. }
  PHASE_SHARE = 0.3;
  TOTAL_SHARE = 0.8;
  ID_RATIO = 'control: a slow phase and a slow total are red by the yardstick too';

type
  TLintTimes = record
    Names: TArray<string>;
    Seconds: TArray<Double>;
    Total: Double;
    /// What is over the limits, '' = nothing.
    function Over(pMaxPhase, pMaxTotal: Double): string;
  end;

function TLintTimes.Over(pMaxPhase, pMaxTotal: Double): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(Seconds) do
    if Seconds[I] > pMaxPhase then Result:= Result + Format('%s %.1f s (limit %.1f) ', [Names[I], Seconds[I], pMaxPhase]);
  if Total > pMaxTotal then Result:= Result + Format('total %.1f s (limit %.1f)', [Total, pMaxTotal]);
end;

{ The seconds the frozen release needs for the same file at this moment: a slow or full machine slows both engines. 0 = it is not installed. }
function Yardstick(pFx: TC4Fx): Double;
begin
  if TDLPaths.FrozenEngineMissing <> '' then Exit(0);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.FrozenEngine, ['lint', pFx.P('lint\Big.pas')], pFx.P('lint'), RUN_TIMEOUT_MS);
  Result:= if R.TimedOut or (R.ExitCode > 1) then 0 else R.ElapsedMs / MSecsPerSec;
end;

{ Seconds first. Only what is over them is judged by the yardstick, which costs a minute. }
function Judge(const pTimes: TLintTimes; const pYardstick: TFunc<Double>): string;
begin
  Result:= pTimes.Over(MAX_PHASE_S, MAX_TOTAL_S);
  if Result = '' then Exit;
  var Yard: Double:= pYardstick();
  if Yard <= 0 then Exit(Result + ' (no frozen release to compare with)');
  var Slow: string:= pTimes.Over(Yard * PHASE_SHARE, Yard * TOTAL_SHARE);
  TDLTemp.Say(Format('DLT.Note: lint phase budget: over the seconds (%s); release 1.62 needs %.1f s now, by that measure: %s', [Result.Trim, Yard, if Slow = '' then 'in budget' else 'RED']));
  Result:= Slow;
end;

procedure TDLT220psf22fLintPhaseBudgetTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22flpb');
  try
    var Source: string:= TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas');
    TDirectory.CreateDirectory(Fx.P('idx'));
    TDirectory.CreateDirectory(Fx.P('lint'));
    TFile.Copy(Source, Fx.P('idx\DRagLint.Storage.SQLite.pas'), True);
    TFile.Copy(Source, Fx.P('lint\Big.pas'), True);
    var Db: string:= Fx.P('idx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('idx'), '--db', Db]);

    FRec.Timed('lint phase budget',
    procedure(pRec: TC4Rec)
    begin
    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    var Text: string;
    var Done: Boolean;
    var SW: TStopwatch:= TStopwatch.StartNew;
    try
      var R: TDLProcResult:= TT3.Go(Fx, ['lint', Fx.P('lint\Big.pas'), '--db', Db, '--enable',
        'multiple-statements-per-line,magic-literal,commented-out-code,review-marker-stale,review-marker-unused'], False, RUN_TIMEOUT_MS);
      Text:= R.StdErr;
      Done:= not R.TimedOut;
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    end;
    SW.Stop;
    var Total: Double:= Round(SW.Elapsed.TotalSeconds * 10) / 10;

    var Times: TLintTimes:= Default(TLintTimes);
    Times.Total:= Total;
    for var M: TMatch in TRegEx.Matches(Text, '\[lint-phase\]\s+(\S+)\s+([\d\.,]+) s') do
    begin
      var S: Double:= StrToFloat(StringReplace(M.Groups[2].Value, ',', '.', []), TFormatSettings.Invariant);
      Times.Seconds:= Times.Seconds + [S];
      Times.Names:= Times.Names + [M.Groups[1].Value];
    end;
    var Slow: string:= Judge(Times, function: Double begin Result:= Yardstick(Fx) end);

    pRec.Add('the profile run printed [lint-phase] lines', Length(Times.Seconds) > 0, 'stderr: ' + Copy(Text, 1, 300));  // dl:ok large-magic-number@27cc -- test code: size/timeout literal used once in this check, a named constant adds nothing
    pRec.Add('budget: every phase <= 15 s, total <= 60 s', Done and (Slow = ''),
      'over budget: [' + Slow + '] total ' + FloatToStr(Total, TFormatSettings.Invariant) + ' s done=' + BoolToStr(Done, True));
    var Tripped: Boolean:= False;
    for var S: Double in Times.Seconds do
      if S > TINY_S then
        Tripped:= True;
    pRec.Add('control: a 0.0001 s threshold fails the same table', Tripped, 'phases: ' + string.Join(' ', Times.Names));
    var Planted: TLintTimes;
    Planted.Names:= ['quick', 'asleep'];
    Planted.Seconds:= [1, 20];
    Planted.Total:= 21;
    var Free: TFunc<Double>:= function: Double begin Result:= 50 end;
    var Full: TFunc<Double>:= function: Double begin Result:= 100 end;
    var None: TFunc<Double>:= function: Double begin Result:= 0 end;
    var ByPhase: Boolean:= Judge(Planted, Free).Contains('asleep') and (Judge(Planted, Full) = '') and Judge(Planted, None).Contains('asleep');
    Planted.Seconds:= [1, 2];
    Planted.Total:= 61;
    pRec.Add(ID_RATIO, ByPhase and Judge(Planted, Free).Contains('total 61') and (Judge(Planted, Full) = ''), Judge(Planted, Free));
    end);
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fLintPhaseBudgetTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fLintPhaseBudgetTest.T1LintPhaseBudgetCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintPhaseBudgetCheck', ['the profile run printed [lint-phase] lines', 'budget: every phase <= 15 s, total <= 60 s', 'control: a 0.0001 s threshold fails the same table', ID_RATIO]);
  TDUnitX.RegisterTestFixture(TDLT220psf22fLintPhaseBudgetTest);

end.
