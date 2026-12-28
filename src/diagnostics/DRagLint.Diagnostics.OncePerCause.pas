unit DRagLint.Diagnostics.OncePerCause;

/// <summary>One finding for one cause: findings that one change repairs together become the first of them, which names the other lines.</summary>

interface

uses
  DRagLint.Core.Model;

/// <summary>Findings with one cause become one: the most severe, and of these the first in the file. Its text names the lines of the others.</summary>
/// <param name="AFindings">The findings of ONE file.</param>
/// <param name="ACauses">The cause of each finding, in the same order; '' leaves the finding as it is.</param>
/// <returns>The findings in their old order, without the folded ones.</returns>
/// <remarks>The text names up to three lines, then a number. A baseline does not change: it goes by rule, file and text of the line.</remarks>
function OncePerCause(const AFindings: TArray<TLintFinding>; const ACauses: TArray<string>): TArray<TLintFinding>;

/// <summary>The first names of a list and how many are left out: "A, B, C and 4 more".</summary>
/// <param name="ANames">The names, in the order in which they are shown.</param>
/// <returns>Up to three names; '' for an empty list.</returns>
function FewNames(const ANames: TArray<string>): string;

/// <summary>For a report that people read: a rule that says the same words five times or more in one file gets one line there.</summary>
/// <param name="AFindings">The findings of a run, of any number of files.</param>
/// <returns>The findings to print; the folded ones stand in the text of the first.</returns>
/// <remarks>For the text report only: JSON, SARIF, the baseline and the exit code see every finding.</remarks>
function ForReading(const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

const
  NAMED = 3;

{ 0 error, 1 warning, 2 info, 3 hint: a lower number weighs more. An unknown word weighs least. }
function RankOf(const ASeverity: string): Integer;
begin
  Result := IndexText(ASeverity, ['error', 'warning', 'info', 'hint', ASeverity]);
end;

function FewNames(const ANames: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(ANames, 0, NAMED));
  if Length(ANames) > NAMED then Result := Result + Format(' and %d more', [Length(ANames) - NAMED]);
end;

{ ' (the same at lines 12, 15, 20 and 4 more)' for the lines behind the first. }
function OtherLines(const ALines: TArray<Integer>): string;
begin
  var Names: TArray<string> := nil;
  for var Line: Integer in ALines do Names := Names + [Line.ToString];
  Result := ' (the same at line' + (if Length(ALines) > 1 then 's ' else ' ') + FewNames(Names) + ')';
end;

function OncePerCause(const AFindings: TArray<TLintFinding>; const ACauses: TArray<string>): TArray<TLintFinding>;
begin
  Result := nil;
  var Lines: TObjectDictionary<string, TList<Integer>> := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  var Kept: TDictionary<string, Integer> := TDictionary<string, Integer>.Create; { cause -> index of the finding that stays }
  try
    for var I: Integer := 0 to High(AFindings) do
    begin
      if ACauses[I] = '' then Continue;
      var Own: TList<Integer>;
      if not Lines.TryGetValue(ACauses[I], Own) then
      begin
        Own := TList<Integer>.Create;
        Lines.Add(ACauses[I], Own);
        Kept.Add(ACauses[I], I);
      end;
      if not Own.Contains(AFindings[I].StartLine) then Own.Add(AFindings[I].StartLine);
      var Best: Integer := Kept[ACauses[I]];
      var Heavier: Integer := RankOf(AFindings[Best].Severity) - RankOf(AFindings[I].Severity);
      if (Heavier > 0) or ((Heavier = 0) and (AFindings[I].StartLine < AFindings[Best].StartLine)) then Kept[ACauses[I]] := I;
    end;
    SetLength(Result, Length(AFindings));
    var Count: Integer := 0;
    for var I: Integer := 0 to High(AFindings) do
    begin
      var F: TLintFinding := AFindings[I];
      if ACauses[I] <> '' then
      begin
        if Kept[ACauses[I]] <> I then Continue;
        var Own: TList<Integer> := Lines[ACauses[I]];
        Own.Remove(F.StartLine);
        Own.Sort;
        if Own.Count > 0 then F.Message := F.Message + OtherLines(Own.ToArray);
      end;
      Result[Count] := F;
      Inc(Count);
    end;
    SetLength(Result, Count);
  finally
    Kept.Free;
    Lines.Free;
  end;
end;

function ForReading(const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
const
  MANY = 5;
begin
  var Causes: TArray<string>;
  SetLength(Causes, Length(AFindings));
  var Times: TDictionary<string, Integer> := TDictionary<string, Integer>.Create;
  try
    for var I: Integer := 0 to High(AFindings) do
    begin
      var F: TLintFinding := AFindings[I];
      Causes[I] := string.Join('|', [LowerCase(F.FilePath), F.RuleId, F.Severity, F.Message]);
      var Sofar: Integer := 0;
      Times.TryGetValue(Causes[I], Sofar);
      Times.AddOrSetValue(Causes[I], Sofar + 1);
    end;
    for var I: Integer := 0 to High(Causes) do
      if Times[Causes[I]] < MANY then Causes[I] := '';
    Result := OncePerCause(AFindings, Causes);
  finally
    Times.Free;
  end;
end;

end.