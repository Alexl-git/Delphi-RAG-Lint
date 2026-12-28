unit DRagLint.Lint.Supersede;

/// <summary>2.4 MARKSUP24: drops the twin row a SUPERSEDED rule reports on a site its superseding rule also
/// reports, so one review marker for the superseding rule reviews the site.</summary>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model;

/// <summary>Drops every finding F whose rule gives way to another (PreferredRuleOf(F.RuleId) &lt;&gt; '') when a finding
/// of that rule exists in AFindings with the same file (case-insensitive) and start line, and, where the catalog asks for it, the same
/// column.</summary>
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
  DRagLint.Lint.RuleCatalog;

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
  try
    var AnySuperseded: Boolean:= False;
    var SameColumn: Boolean;
    for var F: TLintFinding in AFindings do
    begin
      Sites.Add(SiteKey(F.FilePath, F.StartLine, 0, F.RuleId));
      Sites.Add(SiteKey(F.FilePath, F.StartLine, F.StartCol, F.RuleId));
      AnySuperseded:= AnySuperseded or (PreferredRuleOf(F.RuleId, SameColumn) <> '');
    end;
    if not AnySuperseded then Exit;
    var Kept: TList<TLintFinding>:= TList<TLintFinding>.Create;
    try
      for var F: TLintFinding in AFindings do
      begin
        var Sup: string:= PreferredRuleOf(F.RuleId, SameColumn);
        if (Sup <> '') and Sites.Contains(SiteKey(F.FilePath, F.StartLine, if SameColumn then F.StartCol else 0, Sup))
           and (not Assigned(ARuleLive) or ARuleLive(Sup)) then Continue;
        Kept.Add(F);
      end;
      Result:= Kept.ToArray;
    finally
      Kept.Free;
    end;
  finally
    Sites.Free;
  end;
end;

end.
