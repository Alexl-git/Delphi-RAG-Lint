unit DRagLint.Lint.HouseStyle;

/// <summary>2.3 HOUSEPROF23: the house-style rule parameters that drop a finding after the rule ran --
/// missing-begin-end allow-same-line and nil-comparison prefer=equals.</summary>
/// <remarks>The two rules are tree-sitter queries, which cannot read the config, so the parameters act at the
/// one seam every lint verb shares (FinalizeAndOutput, after the line markers). A house profile
/// (rules\house-profiles.json) or a project config sets them under "params".</remarks>

interface

uses
  DRagLint.Core.Model,
  DRagLint.Lint.Config;  // dl:ok uses-global-census@7de6 -- REVIEWED 2026-12-21 HOUSEPROF23: the unit reads the rule-id and param-name consts of the config unit by design (one place names them)

type
  /// <summary>Drops the findings a house-style parameter accepts. One per lint run.</summary>
  /// <remarks>Not thread-safe: it caches the lines of the last file it read. The config is read once, at Create.</remarks>
  THouseStyleFilter = class
  strict private
    FAllowSameLine: Boolean;
    FPreferEquals : Boolean;
    FPath         : string;
    FLines        : TArray<string>;
    function LineOf(const pPath: string; pLine: Integer): string;
  public
    /// <summary>Reads the house-style parameters of the run's config.</summary>
    /// <param name="pCfg">The run's effective config (after --profile).</param>
    constructor Create(const pCfg: TLintConfig);
    /// <summary>True when any house-style parameter is set, so the filter can drop something.</summary>
    /// <returns>False for a config without the parameters: the caller may skip the filter.</returns>
    function Active: Boolean;
    /// <summary>True when the house style accepts the finding.</summary>
    /// <param name="pFinding">A finding of the run.</param>
    /// <returns>True for a missing-begin-end finding whose body starts on the line of its then / else / do
    /// (allow-same-line), and for every nil-comparison finding (prefer=equals); False otherwise.</returns>
    /// <remarks>A file that cannot be read keeps its findings.</remarks>
    function Drops(const pFinding: TLintFinding): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Math,
  System.IOUtils,
  System.RegularExpressions;

const
  { the body follows its head keyword on the same line: only blanks between them }
  SAME_LINE_HEAD = '(?i)\b(then|else|do)[ \t]*$';

constructor THouseStyleFilter.Create(const pCfg: TLintConfig);
begin
  inherited Create;
  FAllowSameLine:= SameText(pCfg.RuleParam(RULE_MISSING_BEGIN_END, PARAM_ALLOW_SAME_LINE, 'false'), 'true');
  FPreferEquals:= SameText(pCfg.RuleParam(RULE_NIL_COMPARISON, PARAM_PREFER, PREFER_ASSIGNED), PREFER_EQUALS);
end;

function THouseStyleFilter.Active: Boolean;
begin
  Result:= FAllowSameLine or FPreferEquals;
end;

function THouseStyleFilter.LineOf(const pPath: string; pLine: Integer): string;
begin
  Result:= '';
  if not SameText(pPath, FPath) then
  begin
    FPath:= pPath;
    FLines:= nil;
    try
      if TFile.Exists(pPath) then FLines:= TFile.ReadAllLines(pPath);  // dl:ok taint-path-traversal@4554 -- REVIEWED 2026-12-21 HOUSEPROF23: the path is a linted source file of this run (a finding's own FilePath), read back to see the line; no outside input picks it
    except  // dl:ok try-except-swallowed@6b90 -- REVIEWED 2026-12-21 HOUSEPROF23: a file locked or re-encoded since the lint keeps its findings (documented fallback, nil lines)
      on EFOpenError do FLines:= nil;  { locked or vanished since the lint: the finding is kept }
      on EEncodingError do FLines:= nil;
    end;
  end;
  if InRange(pLine, 1, Length(FLines)) then Result:= FLines[pLine - 1];
end;

function THouseStyleFilter.Drops(const pFinding: TLintFinding): Boolean;
begin
  Result:= False;
  if FPreferEquals and SameText(pFinding.RuleId, RULE_NIL_COMPARISON) then Exit(True);
  if not (FAllowSameLine and SameText(pFinding.RuleId, RULE_MISSING_BEGIN_END)) then Exit;
  var LText: string:= LineOf(pFinding.FilePath, pFinding.StartLine);
  if (LText = '') or (pFinding.StartCol <= 1) then Exit;
  Result:= TRegEx.IsMatch(Copy(LText, 1, pFinding.StartCol - 1), SAME_LINE_HEAD);
end;

end.
