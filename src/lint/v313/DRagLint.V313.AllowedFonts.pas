unit DRagLint.V313.AllowedFonts;

{ drag-lint 2.13: one list of fonts for the whole project. "allowed_fonts" in drag-lint-lint.json names them; every other font that a form or code
  sets is a finding. Without a list the rule reports nothing.

  A font is reported where it is SET: a control that takes the font of its parent (ParentFont) has no font line, so the font is reported once, at the
  form or panel it comes from; the same holds for a form that inherits from another one. A font line above `ParentFont = True` has no effect.

  Not judged: a font whose name only the running program knows, the desktop font of a form with ParentFont, the first
  font of a font dialog, and the cells of an Office document. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: a font that is not in the list of the project.</summary>
  RULE_FONT_NOT_ALLOWED = 'font-not-allowed';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  TV313AllowedFontRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one code file and the form beside it.</summary>
    /// <param name="ACtx">The file and its run. With an index a font name in a constant of another unit is known too.</param>
    /// <returns>One finding per place that sets another font; nil without the setting allowed_fonts.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.Report.Fonts,
  DRagLint.Report.FormSource,
  DRagLint.V280.FontRules,
  DRagLint.V280.FontSettings;

const
  WARNING = 'warning';
  PROP_FONT = 'Font';
  PROP_PARENT_FONT = 'ParentFont';
  VALUE_TRUE = 'True';
  FORM_ITSELF = 0;
  NAMES_SHOWN = 3;
  MSG = 'Font ''%s'' (%s) is not in "allowed_fonts": %s.%s drag-lint font-replace changes a font in the whole project.';
  MSG_FOLLOWERS = ' Controls with ParentFont take it from here.';

{ The list as the message shows it. }
function Shown(const pNames: TArray<string>): string;
begin
  Result:= string.Join(', ', Copy(pNames, 0, NAMES_SHOWN)) + (if Length(pNames) > NAMES_SHOWN then ' ...' else '');
end;

{ Does `ParentFont = True` below the font line give the control the font of its parent again? }
function IsUndone(const pPlace: TFontPlace; const pForm: TFormSource): Boolean;
begin
  Result:= False;
  if not SameText(pPlace.Prop, PROP_FONT) or (pPlace.ItemPath <> '') then
    Exit;
  for var Row in pForm.Rows do
    if (Row.ObjectOrdinal = pPlace.ObjectNo) and (Row.Parent < 0) and (Row.StartLine > pPlace.Line) and SameText(Row.Name, PROP_PARENT_FONT) then
      Result:= SameText(Row.ValueText.Trim, VALUE_TRUE);
end;

{ The font that a font dialog shows first is a choice of the user, and no control is drawn with it. }
function IsChoice(const pPlace: TFontPlace; const pForm: TFormSource): Boolean;
const
  DIALOG = 'FontDialog';
begin
  Result:= (pPlace.ObjectNo >= 0) and (pPlace.ObjectNo <= High(pForm.Objects)) and EndsText(DIALOG, pForm.Objects[pPlace.ObjectNo].ClassName);
end;

function FindingAt(const pPlace: TFontPlace; const pMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_FONT_NOT_ALLOWED;
  Result.Severity:= WARNING;
  Result.FilePath:= pPlace.FilePath;
  Result.StartLine:= pPlace.Line;
  Result.StartCol:= 1;
  Result.EndLine:= pPlace.Line;
  Result.EndCol:= 1;
  Result.Message:= pMessage;
end;

class procedure TV313AllowedFontRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FONT_NOT_ALLOWED, 'visual', WARNING, 'A form or code sets a font that is not in the list "allowed_fonts" of ' +
    'drag-lint-lint.json; without this list the rule reports nothing', False));
end;

class function TV313AllowedFontRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not (SameText(ACtx.NarrowRule, RULE_FONT_NOT_ALLOWED) or ACtx.Cfg.IsEnabled(RULE_FONT_NOT_ALLOWED)) or not ACtx.Wants(RULE_FONT_NOT_ALLOWED) then
    Exit;
  var Settings:= TFontSettings.Read(ACtx.Cfg);
  if Settings.Allowed = nil then
    Exit;
  var Own, ReadFiles: TArray<string>;
  var Form:= Default(TFormSource);
  for var Place in FontPlacesOf(ACtx, Own, ReadFiles) do
  begin
    if (Place.Kind <> fpkNamed) or (Place.Font.Trim = '') or not MatchText(Place.FilePath, Own) or Settings.Allows(Place.Font) or IsInOffice(Place) then
      Continue;
    if Place.Source <> fsoCode then
    begin
      if Form.Objects = nil then
        Form:= TFormSource.Read(Place.FilePath);
      if IsUndone(Place, Form) or IsChoice(Place, Form) then
        Continue;
    end;
    var Followers:= if (Place.Source <> fsoCode) and (Place.ObjectNo = FORM_ITSELF) and SameText(Place.Prop, PROP_FONT) then MSG_FOLLOWERS else '';
    Result:= Result + [FindingAt(Place, Format(MSG, [Place.Font, Place.Component, Shown(Settings.Allowed), Followers]))];
  end;
end;

end.
