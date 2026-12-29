unit DLB.Tiers;

/// <summary>The two tiers of the battery: release (fast checks, the default) and weekly (slow, or bound to a GUI, a real database, node ...).</summary>
/// <remarks>Port of tests\autotest\lib\BatteryTier.ps1 and battery_tiers_build.ps1. The tier of every runner is DATA in tests\battery-tiers.tsv; the
/// rules here only GENERATE that file, exceptions are in tests\battery-tier-overrides.tsv. The battery reads the file and never classifies.</remarks>

interface

type
  /// <summary>One row of battery-tiers.tsv.</summary>
  TDLBTierRow = record
    /// <summary>Repo-relative path with forward slashes.</summary>
    Runner: string;
    /// <summary>release or weekly.</summary>
    Tier: string;
    /// <summary>Why.</summary>
    Reason: string;
    /// <summary>Measured seconds, -1 = none on record.</summary>
    Seconds: Double;
  end;

  /// <summary>Options of the tiers verb.</summary>
  TDLBTierOptions = record
    /// <summary>Repo root.</summary>
    Repo: string;
    /// <summary>results.csv files with timings; the first one that has the runner wins.</summary>
    Timings: TArray<string>;
    /// <summary>At or above this a runner is weekly.</summary>
    SlowSec: Double;
    /// <summary>The same for a runner that calls lint-all with extra rules.</summary>
    LintAllSec: Double;
    /// <summary>Keep the rows that exist, classify only what the file does not list.</summary>
    AddMissing: Boolean;
    /// <summary>'' = tests\battery-tiers.tsv.</summary>
    Manifest: string;
    /// <summary>'' = tests\battery-tier-overrides.tsv.</summary>
    Overrides: string;
    /// <summary>The defaults.</summary>
    /// <returns>30 s and 15 s, everything else empty.</returns>
    class function Defaults: TDLBTierOptions; static;
  end;

  /// <summary>Reading, checking and generating the tier file.</summary>
  TDLBTiers = class
  public
    /// <summary>Parses the text of battery-tiers.tsv or of the overrides (which have no seconds).</summary>
    /// <param name="pText">File text; # lines and the header are ignored.</param>
    /// <returns>The rows, duplicates kept.</returns>
    class function Parse(const pText: string): TArray<TDLBTierRow>; static;
    /// <summary>What is wrong with the rows, given the runners the battery finds.</summary>
    /// <param name="pRunners">Repo-relative paths.</param>
    /// <param name="pRows">The rows.</param>
    /// <returns>One line per problem: unlisted, listed twice, bad tier, no reason, stale row, empty tier.
    /// The weekly tier may be empty when the tester is the only runner: then there is nothing to split.</returns>
    class function Problems(const pRunners: TArray<string>; const pRows: TArray<TDLBTierRow>): TArray<string>; static;
    /// <summary>Classifies one runner by its text and its measured time.</summary>
    /// <param name="pRel">Repo-relative path.</param>
    /// <param name="pText">Its source ('' for an exe); comments are ignored.</param>
    /// <param name="pSeconds">Measured seconds, -1 = unknown.</param>
    /// <param name="pOpt">The two thresholds.</param>
    /// <param name="pOverrides">The exceptions; one that names the runner wins.</param>
    /// <returns>The row.</returns>
    class function Classify(const pRel, pText: string; pSeconds: Double; const pOpt: TDLBTierOptions;
      const pOverrides: TArray<TDLBTierRow>): TDLBTierRow; static;
    /// <summary>Writes the tier file.</summary>
    /// <param name="pOpt">Options.</param>
    /// <returns>0; the counts are printed.</returns>
    class function Generate(const pOpt: TDLBTierOptions): Integer; static;
  end;

const
  /// <summary>The fast tier.</summary>
  DLB_TIER_RELEASE = 'release';
  /// <summary>The slow tier.</summary>
  DLB_TIER_WEEKLY = 'weekly';
  /// <summary>Both.</summary>
  DLB_TIER_ALL = 'all';

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLB.Discover,  // dl:ok uses-global-census@f8e2 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Report;

type
  TRule = record
    Id: string;
    Name: string;
    Code: string;
    Reason: string;
  end;

const
  DEFAULT_SLOW_SEC = 30;
  DEFAULT_LINTALL_SEC = 15;
  NO_TIME = -1;
  HEADER_RUNNER = 'runner';
  COL_TIER = 1;
  COL_REASON = 2;
  COL_SECONDS = 3;
  CSV_RUNNER = 0;
  CSV_SECONDS = 3;
  RULES: array[0..4] of TRule = (
    (Id: 'gui'; Name: ''; Code: 'MainWindowHandle|SendKeys|UIAutomation|EnumWindows|FindWindow|LVM_GETITEMCOUNT|WM_GETTEXT|drive-[a-z-]+\.ps1|drag-lint-view\.exe|\bDLView\.exe'; Reason: 'GUI driver (window handles / a GUI exe)'),
    (Id: 'realdb'; Name: ''; Code: 'C:\\Projects\\(?!Delphi-RAG-lint\\)[^''"\r\n]*\.(sqlite|dproj)|src\\(cli|delphi-plugin)\\_D-RAG\\|\\\.drag-lint\\library-Win(32|64)[^''"\r\n]*\.sqlite|MicroniteMW1Service'; Reason: 'needs a real project or library DB'),  // dl:ok hardcoded-absolute-path@510e -- REVIEWED 2026-12-24 PSINFRA26: a deliberate developer machine default of the test driver
    (Id: 'python'; Name: ''; Code: 'Get-Command\s+python|&\s*[''"]?(python3?|py)(\.exe)?[''"]?\s|python3?\.exe|\bpy\.exe'; Reason: 'runs python'),
    (Id: 'node'; Name: ''; Code: 'Get-Command\s+(node|npm|npx)\b|&\s*[''"]?(node|npm|npx)(\.exe|\.cmd)?[''"]?\s|\bnode\.exe|\bnpm(\.cmd)?\s+(test|run|install|ci)\b|\bnpx\s'; Reason: 'runs node'),
    (Id: 'soak'; Name: 'soak|scaling|stress|_load_'; Code: ''; Reason: 'load / soak / scaling guard'));
  LINTALL_CODE = 'lint-all[^\r\n]*--enable|--enable[^\r\n]*lint-all';

function Sec(pValue: Double): string;
begin
  Result:= FormatFloat('0.0', pValue, TFormatSettings.Invariant);
end;

{ The runner's text without block comments and # lines: a rule must not match prose. }
function CodeOf(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(?s)<#.*?#>', '');
  Result:= TRegEx.Replace(Result, '(?m)^\s*#[^\r\n]*', '');
end;

function FindRow(const pRows: TArray<TDLBTierRow>; const pRunner: string; out pRow: TDLBTierRow): Boolean;
begin
  pRow:= Default(TDLBTierRow);
  for var R: TDLBTierRow in pRows do
    if SameText(R.Runner, pRunner) then
    begin
      pRow:= R;
      Exit(True);
    end;
  Result:= False;
end;

class function TDLBTierOptions.Defaults: TDLBTierOptions;
begin
  Result:= Default(TDLBTierOptions);
  Result.SlowSec:= DEFAULT_SLOW_SEC;
  Result.LintAllSec:= DEFAULT_LINTALL_SEC;
end;

class function TDLBTiers.Parse(const pText: string): TArray<TDLBTierRow>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13, '').Split([#10]) do
  begin
    if (L = '') or L.StartsWith('#') then Continue;
    var F: TArray<string>:= L.Split([#9]);
    if F[0] = HEADER_RUNNER then Continue;
    var R: TDLBTierRow:= Default(TDLBTierRow);
    R.Runner:= F[0];
    R.Seconds:= NO_TIME;
    if Length(F) > COL_TIER then R.Tier:= F[COL_TIER];
    if Length(F) > COL_REASON then R.Reason:= F[COL_REASON];
    if (Length(F) > COL_SECONDS) and (F[COL_SECONDS] <> '') then R.Seconds:= StrToFloat(F[COL_SECONDS], TFormatSettings.Invariant);
    Result:= Result + [R];
  end;
end;

class function TDLBTiers.Problems(const pRunners: TArray<string>; const pRows: TArray<TDLBTierRow>): TArray<string>;
begin
  Result:= nil;
  var Seen: TArray<string>:= nil;
  var Weekly: Integer:= 0;
  var Release: Integer:= 0;
  for var R: TDLBTierRow in pRows do
  begin
    if MatchText(R.Runner, Seen) then Result:= Result + ['listed twice: ' + R.Runner];
    Seen:= Seen + [R.Runner];
    if R.Tier = DLB_TIER_WEEKLY then Inc(Weekly)
    else if R.Tier = DLB_TIER_RELEASE then Inc(Release)
    else Result:= Result + [Format('bad tier ''%s'': %s', [R.Tier, R.Runner])];
    if R.Reason.Trim = '' then Result:= Result + ['no reason: ' + R.Runner];
    if not MatchText(R.Runner, pRunners) then Result:= Result + ['stale row (no such runner): ' + R.Runner];
  end;
  for var X: string in pRunners do
    if not MatchText(X, Seen) then Result:= Result + ['unlisted runner (no tier): ' + X];
  if (Weekly = 0) and (Length(pRunners) > 1) then Result:= Result + ['weekly tier is empty'];
  if Release = 0 then Result:= Result + ['release tier is empty'];
end;

class function TDLBTiers.Classify(const pRel, pText: string; pSeconds: Double; const pOpt: TDLBTierOptions;
  const pOverrides: TArray<TDLBTierRow>): TDLBTierRow;

  function Row(const pTier, pReason: string): TDLBTierRow;
  begin
    Result.Runner:= pRel;
    Result.Tier:= pTier;
    Result.Reason:= pReason;
    Result.Seconds:= pSeconds;
  end;

var
  O: TDLBTierRow;
begin
  if FindRow(pOverrides, pRel, O) then Exit(Row(O.Tier, 'override: ' + O.Reason));
  var Code: string:= CodeOf(pText);
  var Leaf: string:= pRel.Substring(pRel.LastIndexOf('/') + 1);
  for var R: TRule in RULES do
    if ((R.Name <> '') and TRegEx.IsMatch(Leaf, R.Name, [roIgnoreCase])) or ((R.Code <> '') and TRegEx.IsMatch(Code, R.Code, [roMultiLine])) then
      Exit(Row(DLB_TIER_WEEKLY, 'rule ' + R.Id + ': ' + R.Reason));
  if (pSeconds >= pOpt.LintAllSec) and TRegEx.IsMatch(Code, LINTALL_CODE) then
    Exit(Row(DLB_TIER_WEEKLY, Format('rule lintall: lint-all with extra rules, %s s >= %g s', [Sec(pSeconds), pOpt.LintAllSec], TFormatSettings.Invariant)));
  if pSeconds >= pOpt.SlowSec then Exit(Row(DLB_TIER_WEEKLY, Format('rule slow: %s s >= %g s', [Sec(pSeconds), pOpt.SlowSec], TFormatSettings.Invariant)));
  if pSeconds < 0 then Exit(Row(DLB_TIER_RELEASE, 'default: fast (no timing on record)'));
  Result:= Row(DLB_TIER_RELEASE, Format('default: fast (%s s)', [Sec(pSeconds)]));
end;

{ Runner -> seconds of the results.csv files; the first file that has a runner wins. }
procedure ReadTimings(const pFiles: TArray<string>; pInto: TDictionary<string, Double>);
begin
  for var F: string in pFiles do
    for var L: string in TFile.ReadAllLines(F) do
    begin
      var C: TArray<string>:= L.Split([','], '"');
      var S: Double;
      if (Length(C) > CSV_SECONDS) and TryStrToFloat(C[CSV_SECONDS].DeQuotedString('"'), S, TFormatSettings.Invariant) then
        pInto.TryAdd(C[CSV_RUNNER].DeQuotedString('"').ToLowerInvariant, S);
    end;
end;

class function TDLBTiers.Generate(const pOpt: TDLBTierOptions): Integer;
begin
  Result:= 0;
  var Target: string:= if pOpt.Manifest <> '' then pOpt.Manifest else TPath.Combine(pOpt.Repo, 'tests\battery-tiers.tsv');
  var OverFile: string:= if pOpt.Overrides <> '' then pOpt.Overrides else TPath.Combine(pOpt.Repo, 'tests\battery-tier-overrides.tsv');
  var Over: TArray<TDLBTierRow>:= nil;
  if TFile.Exists(OverFile) then Over:= Parse(TFile.ReadAllText(OverFile));
  var Keep: TArray<TDLBTierRow>:= nil;
  if pOpt.AddMissing and TFile.Exists(Target) then Keep:= Parse(TFile.ReadAllText(Target));
  var Lines: TStringList:= TStringList.Create;
  var Times: TDictionary<string, Double>:= TDictionary<string, Double>.Create;
  try
    ReadTimings(pOpt.Timings, Times);
    Lines.Add('# tests\battery-tiers.tsv -- the battery tier of every runner (1.68 BATTSPLIT). DATA, read by DLBattery.exe --tier.');
    Lines.Add('# Generated by `DLBattery.exe tiers` (rules in tests\dltester\battery\DLB.Tiers.pas, exceptions in');
    Lines.Add('# tests\battery-tier-overrides.tsv). New runner: DLBattery.exe tiers --add-missing. Guard: DLT.T4cs1.BatteryTierGuard.');
    Lines.Add(Format('# slow threshold %g s, lint-all-with-extra-rules threshold %g s; seconds = measured wall-clock in the battery named', [pOpt.SlowSec, pOpt.LintAllSec], TFormatSettings.Invariant));
    Lines.Add('# by --timings at generation (-1 = none on record).');
    Lines.Add('runner'#9'tier'#9'reason'#9'seconds');
    var Added: Integer:= 0;
    var Release: Integer:= 0;
    var Runners: TArray<string>:= TDLBDiscover.BatteryItems(pOpt.Repo, DLB_DEFAULT_TESTER);
    for var Rel: string in Runners do
    begin
      var R: TDLBTierRow;
      if not FindRow(Keep, Rel, R) then
      begin
        var S: Double;
        if not Times.TryGetValue(Rel.ToLowerInvariant, S) then S:= NO_TIME;
        var Text: string:= '';
        if Rel.EndsWith('.ps1', True) then Text:= TFile.ReadAllText(TPath.Combine(pOpt.Repo, Rel.Replace('/', '\')));
        R:= Classify(Rel, Text, S, pOpt, Over);
        Inc(Added);
      end;
      if R.Tier = DLB_TIER_RELEASE then Inc(Release);
      Lines.Add(string.Join(#9, [R.Runner, R.Tier, R.Reason, Sec(R.Seconds)]));
    end;
    Lines.LineBreak:= #13#10;
    Lines.SaveToFile(Target, TEncoding.ASCII);
    TDLBReport.Say(Format('battery-tiers: %d runners -- release %d, weekly %d; classified this run %d; written %s',
      [Length(Runners), Release, Length(Runners) - Release, Added, Target]));
  finally
    Times.Free;
    Lines.Free;
  end;
end;

end.
