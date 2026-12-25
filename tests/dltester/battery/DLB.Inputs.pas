unit DLB.Inputs;

/// <summary>The battery's data files: battery-inputs.tsv (build prerequisites + optional inputs) and shard-caps.tsv (per-shard caps).</summary>
/// <remarks>BATTERYPREREQ25. Pure parsing and path logic over text, so DLBatteryTests can plant a manifest without touching the repo.
/// A `prereq` row is an artifact a runner cannot start without: a missing one is listed ONCE before anything runs. An `input` row is
/// optional data whose absence makes checks SKIP: it is reported as its own category, never as a quiet skip. Columns of
/// battery-inputs.tsv (TAB): kind, name, env, path, provider, marker, scope; shard-caps.tsv: shard, minutes, why. Lines starting with # are
/// comments. Not thread-safe; used from the driver's main thread.</remarks>

interface

type
  /// <summary>prereq = needed to start; input = checks SKIP without it.</summary>
  TDLBInputKind = (ikPrereq, ikInput);

  /// <summary>One row of battery-inputs.tsv.</summary>
  TDLBInputRow = record
    /// <summary>prereq or input.</summary>
    Kind: TDLBInputKind;
    /// <summary>Display name.</summary>
    Name: string;
    /// <summary>Env var the twin reads ('' = none); input rows only.</summary>
    Env: string;
    /// <summary>prereq: relative to the repo. input: the same, or absolute; %INPUTS% = the battery-inputs root.</summary>
    Path: string;
    /// <summary>How it comes to exist (shown in the missing list).</summary>
    Provider: string;
    /// <summary>Text a [SKIP] reason contains when this input is absent ('' = none).</summary>
    Marker: string;
    /// <summary>Runner patterns (-Include style; - = every run); the row applies when a selected runner matches one.</summary>
    Scope: TArray<string>;
  end;

  /// <summary>Parsing and checks over the two data files.</summary>
  TDLBInputs = class
  public
    /// <summary>Parses battery-inputs.tsv text; comment, blank and short lines are ignored.</summary>
    /// <param name="pText">File text.</param>
    /// <returns>The rows in file order.</returns>
    class function Parse(const pText: string): TArray<TDLBInputRow>; static;
    /// <summary>The root %INPUTS% stands for: env DL_BATTERY_INPUTS, else C:\TEMP\battery-inputs.</summary>
    /// <returns>The folder, no trailing backslash.</returns>
    class function InputsRoot: string; static;
    /// <summary>Where the row's artifact is looked for.</summary>
    /// <param name="pRow">The row.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>An input whose env var is set resolves to that value; else its path (%INPUTS% expanded). A path that is not absolute is below the repo.</returns>
    class function Resolve(const pRow: TDLBInputRow; const pRepo: string): string; static;
    /// <summary>True when a selected runner matches a scope pattern of the row.</summary>
    /// <param name="pRow">The row.</param>
    /// <param name="pRunners">Repo-relative runner paths with forward slashes.</param>
    /// <returns>Whether the row matters for this run; a row with no scope always applies.</returns>
    class function Applies(const pRow: TDLBInputRow; const pRunners: array of string): Boolean; static;
    /// <summary>The applying rows of one kind whose artifact does not exist.</summary>
    /// <param name="pRows">All rows.</param>
    /// <param name="pKind">prereq or input.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pRunners">Selected runners.</param>
    /// <returns>The missing rows.</returns>
    class function Missing(const pRows: TArray<TDLBInputRow>; pKind: TDLBInputKind; const pRepo: string;
      const pRunners: array of string): TArray<TDLBInputRow>; static;
    /// <summary>Sets each input's env var to its default path when the var is unset and the path exists.</summary>
    /// <param name="pRows">All rows.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>How many variables were set.</returns>
    class function ExportEnv(const pRows: TArray<TDLBInputRow>; const pRepo: string): Integer; static;
    /// <summary>The input whose marker a [SKIP] reason contains.</summary>
    /// <param name="pRows">All rows.</param>
    /// <param name="pReason">The skip text (fixture, test, reason).</param>
    /// <returns>The input's name, '' when the skip is not for a missing input.</returns>
    class function SkipInput(const pRows: TArray<TDLBInputRow>; const pReason: string): string; static;
    /// <summary>The cap of a shard: max(requested, the shard-caps.tsv value of that shard).</summary>
    /// <param name="pCapsText">shard-caps.tsv text ('' = none).</param>
    /// <param name="pShard">Shard (DUnitX category) name.</param>
    /// <param name="pRequested">The cap asked for, in minutes.</param>
    /// <returns>Minutes. An unnamed shard keeps pRequested: there is no blanket raise.</returns>
    class function ShardCapMin(const pCapsText, pShard: string; pRequested: Integer): Integer; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  DLB.Glob;

const
  KIND_PREREQ = 'prereq';
  KIND_INPUT = 'input';
  NO_VALUE = '-';
  COL_COUNT = 7;
  INPUTS_VAR = 'DL_BATTERY_INPUTS';
  INPUTS_DEFAULT = 'C:\TEMP\battery-inputs';
  INPUTS_TOKEN = '%INPUTS%';

class function TDLBInputs.Parse(const pText: string): TArray<TDLBInputRow>;
begin
  Result:= nil;
  for var Line: string in pText.Replace(#13, '').Split([#10]) do
  begin
    if Line.Trim.StartsWith('#') or (Line.Trim = '') then Continue;
    var C: TArray<string>:= Line.Split([#9]);
    if Length(C) < COL_COUNT then Continue;
    var R: TDLBInputRow;
    if SameText(C[0].Trim, KIND_PREREQ) then R.Kind:= ikPrereq
    else if SameText(C[0].Trim, KIND_INPUT) then R.Kind:= ikInput
    else Continue;
    R.Name:= C[1].Trim;
    R.Env:= if C[2].Trim = NO_VALUE then '' else C[2].Trim;
    R.Path:= C[3].Trim;
    R.Provider:= C[4].Trim;
    R.Marker:= if C[5].Trim = NO_VALUE then '' else C[5].Trim;
    R.Scope:= if C[6].Trim = NO_VALUE then nil else SplitPatterns([C[6]]);
    Result:= Result + [R];
  end;
end;

class function TDLBInputs.InputsRoot: string;
begin
  Result:= GetEnvironmentVariable(INPUTS_VAR);
  if Result = '' then Result:= INPUTS_DEFAULT;
  Result:= ExcludeTrailingPathDelimiter(Result);
end;

class function TDLBInputs.Resolve(const pRow: TDLBInputRow; const pRepo: string): string;
begin
  if pRow.Kind = ikPrereq then Exit(TPath.Combine(pRepo, pRow.Path));
  if pRow.Env <> '' then
  begin
    Result:= GetEnvironmentVariable(pRow.Env);
    if Result <> '' then Exit;
  end;
  Result:= TPath.Combine(pRepo, pRow.Path.Replace(INPUTS_TOKEN, InputsRoot, [rfIgnoreCase])); { an absolute path stays what it is }
end;

class function TDLBInputs.Applies(const pRow: TDLBInputRow; const pRunners: array of string): Boolean;
begin
  if Length(pRow.Scope) = 0 then Exit(True);
  for var Rel: string in pRunners do
    if MatchesAny(Rel, pRow.Scope) then Exit(True);
  Result:= False;
end;

class function TDLBInputs.Missing(const pRows: TArray<TDLBInputRow>; pKind: TDLBInputKind; const pRepo: string;
  const pRunners: array of string): TArray<TDLBInputRow>;
begin
  Result:= nil;
  for var R: TDLBInputRow in pRows do
  begin
    if (R.Kind <> pKind) or not Applies(R, pRunners) then Continue;
    var P: string:= Resolve(R, pRepo);
    if not (TFile.Exists(P) or TDirectory.Exists(P)) then Result:= Result + [R];
  end;
end;

class function TDLBInputs.ExportEnv(const pRows: TArray<TDLBInputRow>; const pRepo: string): Integer;
begin
  Result:= 0;
  for var R: TDLBInputRow in pRows do
  begin
    if (R.Kind <> ikInput) or (R.Env = '') or (GetEnvironmentVariable(R.Env) <> '') then Continue;
    var P: string:= Resolve(R, pRepo);
    if TFile.Exists(P) or TDirectory.Exists(P) then
    begin
      SetEnvironmentVariable(PChar(R.Env), PChar(P));
      Inc(Result);
    end;
  end;
end;

class function TDLBInputs.SkipInput(const pRows: TArray<TDLBInputRow>; const pReason: string): string;
begin
  for var R: TDLBInputRow in pRows do
    if (R.Kind = ikInput) and (R.Marker <> '') and ContainsText(pReason, R.Marker) then Exit(R.Name);
  Result:= '';
end;

class function TDLBInputs.ShardCapMin(const pCapsText, pShard: string; pRequested: Integer): Integer;
begin
  Result:= pRequested;
  for var Line: string in pCapsText.Replace(#13, '').Split([#10]) do
  begin
    if Line.Trim.StartsWith('#') or (Line.Trim = '') then Continue;
    var C: TArray<string>:= Line.Split([#9]);
    var M: Integer;
    if (Length(C) >= 2) and SameText(C[0].Trim, pShard) and TryStrToInt(C[1].Trim, M) and (M > 0) then
      Exit(Max(pRequested, M));
  end;
end;

end.
