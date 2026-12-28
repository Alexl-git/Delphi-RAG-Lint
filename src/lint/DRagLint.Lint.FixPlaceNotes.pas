unit DRagLint.Lint.FixPlaceNotes;

{ 2.8 FIXPROOF28. What a --fix run says on stderr about the fixes it holds back because the result may differ. }

interface

uses
  DRagLint.Core.Model
  ;

type
  /// <summary>The fixes a run holds back, each with its reason.</summary>
  /// <remarks>A plain value; the zero value is empty.</remarks>
  TNotWritten = record
  private
    FFindings: TArray<TLintFinding>;
    FReasons : TArray<string>      ;
  public
    /// <summary>Notes one fix that is not written.</summary>
    /// <param name="AFinding">The finding.</param>
    /// <param name="AReason">Why it is not certain; worded to follow a colon.</param>
    procedure Add(const AFinding: TLintFinding; const AReason: string);
    /// <summary>The lines to print.</summary>
    /// <param name="ARequested">The rule of --fix-rule, which is left out; '' for none.</param>
    /// <returns>One line per place of a rule that is proved at some places, one per rule for the others.</returns>
    function Lines(const ARequested: string): TArray<string>;
    /// <summary>How many fixes are noted.</summary>
    /// <param name="ARequested">The rule of --fix-rule, which is not counted; '' for none.</param>
    /// <returns>The number of findings.</returns>
    function Count(const ARequested: string): Integer;
  end;

implementation

uses
  System.SysUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Lint.FixPlace
  , DRagLint.Lint.FixProof
  ;

const
  AT_PLACE = 'drag-lint: %s:%d %s: possible, not written: %s';
  OF_RULE  = 'drag-lint: %s: %d possible fix(es) not written: %s. --fix-rule %0:s writes them.';

procedure TNotWritten.Add(const AFinding: TLintFinding; const AReason: string);
begin
  FFindings:= FFindings + [AFinding];
  FReasons := FReasons + [TRegEx.Replace(AReason, '\s+', ' ')];  { a quoted expression may span lines }
end;

function TNotWritten.Count(const ARequested: string): Integer;
begin
  Result:= 0;
  for var F: TLintFinding in FFindings do
    if not SameText(F.RuleId, ARequested) then Inc(Result);
end;

function TNotWritten.Lines(const ARequested: string): TArray<string>;
var
  Rule : string ;
  Same : Integer;
  First: Boolean;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(FFindings) do
  begin
    Rule:= FFindings[I].RuleId;
    if SameText(Rule, ARequested) then Continue;
    if IsProvedAtPlace(Rule) or IsProvedPerSite(Rule) then
    begin
      Result:= Result + [Format(AT_PLACE, [FFindings[I].FilePath, FFindings[I].StartLine, Rule, FReasons[I]])];
      Continue;
    end;
    Same:= 0;
    First:= True;
    for var J: Integer:= 0 to High(FFindings) do
      if SameText(FFindings[J].RuleId, Rule) then
      begin
        Inc(Same);
        First:= First and (J >= I);
      end;
    if First then Result:= Result + [Format(OF_RULE, [Rule, Same, FReasons[I]])];
  end;
end;

end.