unit DRagLint.Lint.EffectFilter;

/// <summary>2.14 EFFECTS314: takes back a finding that rests on "the same text gives the same answer twice" when the index knows
/// that evaluating the text changes something, and says so in the message when that is not known.</summary>

interface

uses
  System.SysUtils
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

/// <summary>Judges the findings of repeated-else-if-condition, duplicate-logical-operand, contradictory-condition,
/// manual-min-max and manual-inrange by what the calls and properties in their text change.</summary>
/// <param name="AFindings">The findings of a run, before the review markers are read.</param>
/// <param name="AStore">The project index, or nil: AFindings come back as they are.</param>
/// <param name="AOpenLibrary">Gives the library index of the run or nil; asked only when there is something to judge. nil: no library.</param>
/// <returns>AFindings in their order, without those whose text is known to change something. A value that is only filled in on
/// first use is no change. Where it is not known, the first three rules say so at the end of the message. A finding in a file the
/// index does not hold as it is on disk stays as it is.</returns>
/// <remarks>Used by lint, lint-all and the editor service.</remarks>
function JudgeRepeatedReads(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore; const AOpenLibrary: TFunc<ISymbolStore>): TArray<TLintFinding>;

implementation

uses
  System.StrUtils
  , System.Generics.Collections
  , DRagLint.Query.Effects
  , DRagLint.Lint.EffectRules
  , DRagLint.Refactor.RedundantCast
  ;

const
  { these say that a second evaluation answers as the first did }
  SAME_ANSWER: array[0..2] of string = ('repeated-else-if-condition', 'duplicate-logical-operand', 'contradictory-condition');
  { these advise one evaluation where the code has two }
  ONE_EVALUATION: array[0..1] of string = ('manual-min-max', 'manual-inrange');

function JudgeRepeatedReads(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore; const AOpenLibrary: TFunc<ISymbolStore>): TArray<TLintFinding>;
var
  LFacts  : TDictionary<Int64, TSymbolFacts>;
  LFiles  : TDictionary<string, Int64>;
  LEffects: TEffects;
begin
  Result:= AFindings;
  if not Assigned(AStore) then Exit;
  var LHasOne: Boolean:= False;
  for var LFinding: TLintFinding in AFindings do
    if MatchText(LFinding.RuleId, SAME_ANSWER) or MatchText(LFinding.RuleId, ONE_EVALUATION) then LHasOne:= True;
  if not LHasOne then Exit;
  var LLibrary: ISymbolStore:= if Assigned(AOpenLibrary) then AOpenLibrary() else nil;
  Result:= nil;
  LEffects:= nil;
  LFiles:= nil;
  LFacts:= TDictionary<Int64, TSymbolFacts>.Create;
  try
    LFiles:= TDictionary<string, Int64>.Create;
    LEffects:= TEffects.Create(AStore, LLibrary,
      function(const ARoutine: TSymbol): Boolean
      begin
        if LFacts.Count = 0 then
          for var LFact: TSymbolFacts in PurityAllFacts(AStore) do LFacts.AddOrSetValue(LFact.SymbolId, LFact);
        Result:= WritesOnlyOwnMemo(AStore, LFacts, ARoutine, LLibrary);
      end);
    for var LFinding: TLintFinding in AFindings do
    begin
      var LSays: Boolean:= MatchText(LFinding.RuleId, SAME_ANSWER);
      var LFileId: Int64:= 0;
      if (LSays or MatchText(LFinding.RuleId, ONE_EVALUATION)) and not LFiles.TryGetValue(LFinding.FilePath, LFileId) then
      begin
        LFileId:= if IsFileCurrent(AStore, LFinding.FilePath) then AStore.FindFileIdByPath(LFinding.FilePath) else 0;
        LFiles.Add(LFinding.FilePath, LFileId);
      end;
      var LKept: TLintFinding:= LFinding;
      if LFileId > 0 then
      begin
        var LEffect: TRoutineEffect:= LEffects.OfRange(LFileId, LFinding.StartLine, LFinding.StartCol, LFinding.EndLine, LFinding.EndCol);
        if LEffect.MayDiffer = eaYes then Continue;
        if LSays and (LEffect.MayDiffer = eaNotKnown) then
          LKept.Message:= Format('%s, unless %s changes something, which is not known', [LFinding.Message, LEffect.Name]);
      end;
      Result:= Result + [LKept];
    end;
  finally
    LEffects.Free;
    LFiles.Free;
    LFacts.Free;
  end;
end;

end.
