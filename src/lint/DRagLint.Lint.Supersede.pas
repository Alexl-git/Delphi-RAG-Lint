unit DRagLint.Lint.Supersede;

/// <summary>2.4 MARKSUP24: drops the twin row a SUPERSEDED rule reports on a site its superseding rule also
/// reports, so one review marker for the superseding rule reviews the site.</summary>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model;

/// <summary>Drops every finding F whose rule gives way to another (PreferredRuleOf(F.RuleId) &lt;&gt; '') when a finding
/// of that rule exists in AFindings with the same file (case-insensitive) and start line, and, where the catalog asks for it, the same
/// column. with-hides-outer-symbol goes only when self-assignment covers every name it lists.</summary>
/// <param name="AFindings">The run's findings BEFORE the review-marker pass, so a marked superseding finding still
/// removes its twin.</param>
/// <param name="ARuleLive">Optional: True when the run keeps the superseding rule's findings (enabled, not
/// narrowed away by --rule / config). A superseding finding whose rule is not live does not remove a twin. Pass nil
/// when every superseding rule is live.</param>
/// <returns>AFindings without the twins, order preserved. A superseded finding with no superseding twin (the
/// superseding rule is silent on that site or not running) is kept.</returns>
/// <remarks>Pure; O(n). Pinned by DLTester DLT.V240marksup24.MarkerSupersede.</remarks>
function DropSupersededTwins(const AFindings: TArray<TLintFinding>;
  const ARuleLive: TFunc<string, Boolean>): TArray<TLintFinding>;

implementation

uses
  System.Generics.Collections,
  System.RegularExpressions,
  DRagLint.Core.DelphiName,
  DRagLint.Lint.RuleCatalog;

const
  WITH_HIDES = 'with-hides-outer-symbol';
  { each assignment of a self-assignment finding has two names }
  NAMES_OF_A_PAIR = 2;

{ The number that APattern finds in a message, 0 without one. }
function MoreIn(const AMessage, APattern: string): Integer;
begin
  var Found: TMatch:= TNameRegEx.Match(AMessage, APattern);
  Result:= if Found.Success then StrToInt(Found.Groups[1].Value) else 0;
end;

{ with-hides-outer-symbol gives way only when every name it lists is a side of an assignment that copies nothing: a block that also hides
  another name has a second thing to say. }
function SaysTheSame(const AHides: TLintFinding; const ASelfCopy: string): Boolean;
begin
  Result:= AHides.Message.Contains('copies nothing') and
    (1 + MoreIn(AHides.Message, '\(\+(\d+) more: ') = NAMES_OF_A_PAIR * (1 + MoreIn(ASelfCopy, '\(and (\d+) more like it')));
end;

{ AColumn = 0: the whole line. }
function SiteKey(const APath: string; ALine, AColumn: Integer; const ARuleId: string): string;
begin
  Result:= LowerCase(APath) + '|' + IntToStr(ALine) + '|' + IntToStr(AColumn) + '|' + LowerCase(ARuleId);
end;

function DropSupersededTwins(const AFindings: TArray<TLintFinding>;
  const ARuleLive: TFunc<string, Boolean>): TArray<TLintFinding>;
begin
  Result:= AFindings;
  var Sites: THashSet<string>:= THashSet<string>.Create;
  var Texts: TDictionary<string, string>:= TDictionary<string, string>.Create;  { line -> message of the rule that stays }
  try
    var AnySuperseded: Boolean:= False;
    var SameColumn: Boolean;
    for var F: TLintFinding in AFindings do
    begin
      Sites.Add(SiteKey(F.FilePath, F.StartLine, 0, F.RuleId));
      Sites.Add(SiteKey(F.FilePath, F.StartLine, F.StartCol, F.RuleId));
      Texts.AddOrSetValue(SiteKey(F.FilePath, F.StartLine, 0, F.RuleId), F.Message);
      AnySuperseded:= AnySuperseded or (PreferredRuleOf(F.RuleId, SameColumn) <> '');
    end;
    if not AnySuperseded then Exit;
    var Kept: TList<TLintFinding>:= TList<TLintFinding>.Create;
    try
      for var F: TLintFinding in AFindings do
      begin
        var Sup: string:= PreferredRuleOf(F.RuleId, SameColumn);
        if (Sup <> '') and Sites.Contains(SiteKey(F.FilePath, F.StartLine, if SameColumn then F.StartCol else 0, Sup))
           and (not Assigned(ARuleLive) or ARuleLive(Sup))
           and (not SameText(F.RuleId, WITH_HIDES) or SaysTheSame(F, Texts[SiteKey(F.FilePath, F.StartLine, 0, Sup)])) then Continue;
        Kept.Add(F);
      end;
      Result:= Kept.ToArray;
    finally
      Kept.Free;
    end;
  finally
    Texts.Free;
    Sites.Free;
  end;
end;

end.
