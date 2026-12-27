unit DRagLint.V280.CompilerNeeds;

/// <summary>What the advice of each rule needs: the lowest compiler, as data (rules\compiler-needs.tsv).</summary>
/// <remarks><para>One row per rule at least, tab separated: rule, lowest CompilerVersion, form, find, replace. The forms:</para>
/// <para>`any` - finding, message and repair fit every compiler (version 0).</para>
/// <para>`silent` - the rule says nothing below the version: its only answer does not exist there.</para>
/// <para>`text` - below the version `find` in the message becomes `replace`; `find` = * replaces the whole message. A rule may
/// have several such rows; they apply in file order. A `find` that begins with / is a regular expression.</para>
/// <para>`fix` - the finding stays below the version, the repair is not offered.</para>
/// <para>A rule without a row is a defect: DLTester DLT.V280d5fix28.OldAdvice fails until its author has declared it.</para></remarks>

interface

type
  /// <summary>The table of the running engine. Read by the rule catalogue; empty until that was built.</summary>
  /// <remarks>Not thread-safe while Load runs; Load is called with the catalogue, before a file is linted.</remarks>
  TCompilerNeeds = class
  public const
    /// <summary>Name of the table in the rules folder.</summary>
    TABLE_FILE = 'compiler-needs.tsv';
  public
    /// <summary>Reads the table of a rules folder; the same folder is read once.</summary>
    /// <param name="pRulesDir">The rules folder. A folder without the table gives an empty one.</param>
    class procedure Load(const pRulesDir: string); static;
    /// <summary>The rules folder of the run, for a rule that reads another table there.</summary>
    /// <returns>As given to Load; '' before the catalogue was built.</returns>
    class function RulesFolder: string; static;
    /// <summary>Lowest compiler a rule speaks for.</summary>
    /// <param name="pRuleId">The rule.</param>
    /// <returns>A CompilerVersion; 0 = every compiler.</returns>
    class function SilentBelow(const pRuleId: string): Integer; static;
    /// <summary>Does the repair of a rule write what the target compiler lacks?</summary>
    /// <param name="pRuleId">The rule.</param>
    /// <returns>True when the repair must not be offered for ActiveTargetCompiler.</returns>
    class function FixIsGated(const pRuleId: string): Boolean; static;
    /// <summary>The message of a finding in the words of the target compiler.</summary>
    /// <param name="pRuleId">The rule.</param>
    /// <param name="pMessage">Its message.</param>
    /// <returns>The message, with the `text` rows applied that ActiveTargetCompiler is too old for.</returns>
    class function MessageFor(const pRuleId, pMessage: string): string; static;
    /// <summary>The name a repair writes into a uses clause.</summary>
    /// <param name="pUnit">The unit with its scope, `System.Math`.</param>
    /// <returns>`Math` for a target before Delphi XE2, which has no unit scopes; else pUnit.</returns>
    class function UnitFor(const pUnit: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Lint.TargetCompiler; // dl:unit DRagLint.Lint.TargetCompiler accepted -- the default target means that no row applies

const
  FORM_SILENT = 'silent';
  FORM_TEXT   = 'text';
  FORM_FIX    = 'fix';
  WHOLE_MESSAGE = '*';
  EXPRESSION = '/';
  UNIT_SCOPES_SINCE = 23; { Delphi XE2 }
  COL_RULE = 0;
  COL_NEEDS = 1;
  COL_FORM = 2;
  COL_FIND = 3;
  COL_REPLACE = 4;

type
  TNeed = record
    Needs: Integer;
    Form, Find, Replace: string;
  end;

var
  GDir: string = '';
  GRows: TDictionary<string, TArray<TNeed>> = nil; { lower-case rule id -> its rows; `any` rows are not kept }

function RowsOf(const pRuleId: string): TArray<TNeed>;
begin
  Result:= nil;
  if GRows <> nil then GRows.TryGetValue(LowerCase(pRuleId), Result);
end;

class procedure TCompilerNeeds.Load(const pRulesDir: string);
begin
  if (GRows <> nil) and SameText(GDir, pRulesDir) then Exit;
  GDir:= pRulesDir;
  FreeAndNil(GRows);
  GRows:= TDictionary<string, TArray<TNeed>>.Create;
  var FileName: string:= TPath.Combine(pRulesDir, TABLE_FILE);
  if not TFile.Exists(FileName) then Exit;
  for var Line: string in TSourceFile.ReadAllLines(FileName) do
  begin
    var Cells: TArray<string>:= Line.Split([#9]);
    if (Length(Cells) <= COL_FORM) or Line.StartsWith('#') then Continue;
    var Need: TNeed:= Default(TNeed);
    Need.Needs:= StrToIntDef(Cells[COL_NEEDS], 0);
    if Need.Needs = 0 then Continue;
    Need.Form:= Cells[COL_FORM];
    if Length(Cells) > COL_FIND then Need.Find:= Cells[COL_FIND];
    if Length(Cells) > COL_REPLACE then Need.Replace:= Cells[COL_REPLACE];
    GRows.AddOrSetValue(LowerCase(Cells[COL_RULE]), RowsOf(Cells[COL_RULE]) + [Need]);
  end;
end;

class function TCompilerNeeds.RulesFolder: string;
begin
  Result:= GDir;
end;

class function TCompilerNeeds.SilentBelow(const pRuleId: string): Integer;
begin
  Result:= 0;
  for var Need: TNeed in RowsOf(pRuleId) do
    if Need.Form = FORM_SILENT then Result:= Need.Needs;
end;

class function TCompilerNeeds.FixIsGated(const pRuleId: string): Boolean;
begin
  Result:= False;
  for var Need: TNeed in RowsOf(pRuleId) do
    if (Need.Form = FORM_FIX) and IsGatedByTarget(Need.Needs, ActiveTargetCompiler) then Exit(True);
end;

class function TCompilerNeeds.MessageFor(const pRuleId, pMessage: string): string;
begin
  Result:= pMessage;
  if ActiveTargetCompiler = DEFAULT_TARGET_COMPILER then Exit;
  for var Need: TNeed in RowsOf(pRuleId) do
    if (Need.Form = FORM_TEXT) and IsGatedByTarget(Need.Needs, ActiveTargetCompiler) then
      Result:= if Need.Find = WHOLE_MESSAGE then Need.Replace
        else if Need.Find.StartsWith(EXPRESSION) then TRegEx.Replace(Result, Need.Find.Substring(1), Need.Replace)
        else Result.Replace(Need.Find, Need.Replace);
end;

class function TCompilerNeeds.UnitFor(const pUnit: string): string;
begin
  Result:= if IsGatedByTarget(UNIT_SCOPES_SINCE, ActiveTargetCompiler) then TRegEx.Replace(pUnit, '^(System|Vcl|Winapi|Data|Xml)\.', '') else pUnit;
end;

initialization

finalization
  FreeAndNil(GRows);

end.