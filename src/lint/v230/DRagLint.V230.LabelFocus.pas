unit DRagLint.V230.LabelFocus;

{ Wave v230 (2.3) lane LABELFOCUS23 -- label-accelerator-without-focuscontrol (COMPETITOR-GAPS G-12).
  A TLabel or TcxLabel whose Caption holds an accelerator (a single & before a letter or digit) and which stores no
  FocusControl: Alt+letter does nothing, because a label has nothing to focus by itself. Reads the text form file
  through the object tree of DRagLint.V151.DFMB.Support; a binary form file keeps the rule silent.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  RULE_LABEL_FOCUS = 'label-accelerator-without-focuscontrol';

type
  /// <summary>Checker entry points of lane LABELFOCUS23; every method is called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. Only CheckDfm does work: the rule needs the sibling form file.</remarks>
  TV230LabelFocusRules = class
  public
    /// <summary>Declares the rule id this lane emits.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of the unit's sibling form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings located in the .dfm (one per label); nil when none or when the form file is binary.</returns>
    /// <remarks>Silent for a label with Visible = False, ShowAccelChar = False, a stored FocusControl, or only a
    /// doubled && (a literal ampersand). A label whose FocusControl is set only in code is a false positive that
    /// a dl:ok marker on the .pas (or a profile that turns the rule off) answers.</remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes
  , System.IOUtils
  , System.StrUtils
  , DRagLint.Lint.Config
  , DRagLint.V151.DFMB.Support
  , DRagLint.V154.DFM.Support
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  ;

class procedure TV230LabelFocusRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LABEL_FOCUS, 'bug-patterns', 'info',
    'A label caption has an accelerator (&Name) but no FocusControl -- Alt+letter does nothing'));
end;

function IsFocusableLabel(const AClass: string): Boolean;
begin
  var C: string:= ClassLeaf(AClass);
  Result:= SameText(C, 'TLabel') or SameText(C, 'TcxLabel');
end;

class function TV230LabelFocusRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.DfmPath = '') or not ACtx.Wants(RULE_LABEL_FOCUS) then Exit;
  var Model: TDfmModel;
  try
    Model:= TDfmModel.Parse(TEncoding.ANSI.GetString(ReadFormBytes(ACtx.DfmPath)));
  except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b -- REVIEWED 2026-12-21 LABELFOCUS23: an unreadable form file keeps the rule silent: no finding beats a false finding
    Exit;
  end;
  var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    for var K: TDfmObj in Model.All do
    begin
      if not IsFocusableLabel(K.ClsName) or not K.Has('Caption') or K.Has('FocusControl') then Continue;
      if BoolPropIs(K, 'Visible', False) or BoolPropIs(K, 'ShowAccelChar', False) then Continue;
      var Key: Char:= AcceleratorOf(DecodeDfmString(K.Val('Caption')));
      if Key = #0 then Continue;
      var I: Integer:= K.IndexOfProp('Caption');
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId   := RULE_LABEL_FOCUS;
      F.FilePath := ACtx.DfmPath;
      F.StartLine:= K.Props[I].Line;
      F.StartCol := K.Props[I].Col;
      F.EndLine  := F.StartLine;
      F.EndCol   := F.StartCol + 1;
      F.Severity := ACtx.Cfg.ApplySeverity(RULE_LABEL_FOCUS, 'info');
      F.Message  := Format('%s: %s has the accelerator Alt+%s but no FocusControl -- the key does nothing.',
        [K.ObjName, K.ClsName, Key]);
      Found.Add(F);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Model.Free;
  end;
end;

end.
