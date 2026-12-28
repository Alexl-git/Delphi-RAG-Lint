unit DRagLint.V311.UiRules;

{ drag-lint 2.11, rules from public UI guidelines that read forms: catalog and run. The checks are in DRagLint.V311.DialogRules,
  DRagLint.V311.LabelRules and DRagLint.V311.ControlRules. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms and the code of the project, so they run in lint-all only.</remarks>
  TV311UiRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>The findings; one 'info' finding 'NOT RUN' when the class table is missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.V300.VisualRun,
  DRagLint.V311.ControlRules, // dl:unit DRagLint.V311.ControlRules accepted -- the table of rules takes the rule ids from the unit that checks them
  DRagLint.V311.DialogRules, // dl:unit DRagLint.V311.DialogRules accepted -- the table of rules takes the rule ids from the unit that checks them
  DRagLint.V311.FormCode,
  DRagLint.V311.LabelRules, // dl:unit DRagLint.V311.LabelRules accepted -- the table of rules takes the rule ids from the unit that checks them
  DRagLint.V311.StyleRule, // dl:unit DRagLint.V311.StyleRule accepted -- the table of rules takes the rule ids from the unit that checks them
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Model;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';

type
  TUiRule = record
    Id, Title: string;
    IsOn: Boolean;
  end;

const
  UI_RULES: array[0..15] of TUiRule = (
    (Id: RULE_NO_ESCAPE; Title: 'Esc does nothing in a dialog: no button has Cancel = True and no code looks at the key; lint-all only'; IsOn: True),
    (Id: RULE_NO_DEFAULT; Title: 'Enter does nothing in a dialog with an OK button: no button has Default = True; lint-all only'; IsOn: True),
    (Id: RULE_DEFAULT_TWICE; Title: 'Two buttons of a form have Default = True: Enter presses only one of them; lint-all only'; IsOn: False),
    (Id: RULE_DESTRUCTIVE_DEFAULT; Title: 'A button that deletes, discards or overwrites has Default = True, so Enter does it; lint-all only'; IsOn: False),
    (Id: RULE_BUTTON_ORDER; Title: 'The buttons of a dialog are not in the order of Windows: OK, Cancel, Apply, Help; lint-all only'; IsOn: False),
    (Id: RULE_BUTTON_HEIGHTS; Title: 'Buttons beside each other in the button row of a dialog have different heights; lint-all only'; IsOn: False),
    (Id: RULE_ICON_NO_HINT; Title: 'A button shows a picture without a caption and has no hint; lint-all only'; IsOn: True),
    (Id: RULE_INPUT_NO_LABEL; Title: 'An edit, combo box or similar input has no label beside or above it and no TextHint; lint-all only'; IsOn: False),
    (Id: RULE_ACCESS_KEY_MISSING; Title: 'Most controls of a form can be reached with Alt and a letter, a few cannot: one finding per form; lint-all only'; IsOn: True),
    (Id: RULE_CTRL_ALT; Title: 'A shortcut Ctrl+Alt and a letter or digit: on many keyboards that is AltGr and types a character; lint-all only'; IsOn: False),
    (Id: RULE_SUBMENU_DOTS; Title: 'A menu item that opens a submenu ends in dots, which promise a dialog; lint-all only'; IsOn: False),
    (Id: RULE_NO_CHOICE; Title: 'A radio group opens without a selected option, and no code selects one; lint-all only'; IsOn: False),
    (Id: RULE_TARGET_SMALL; Title: 'A button is smaller than 16 x 16 pixels at 96 dpi and hard to hit; lint-all only'; IsOn: False),
    (Id: RULE_FONT_SMALL; Title: 'The text of a control is smaller than 8 points; lint-all only'; IsOn: False),
    (Id: RULE_TABSTOP_OFF; Title: 'Controls of a form cannot be reached with the keyboard: TabStop = False and no Alt key, one finding per form; lint-all only'; IsOn: False),
    (Id: RULE_STYLE_MIX; Title: 'A program with DevExpress controls sets a VCL style; the vendor calls the two not compatible; lint-all only'; IsOn: False));

type
  TUiCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold; { keeps the shared run alive as long as the check uses it }
    FCode: TFormCode;
    FDialogs: TDialogRules;
    FLabels: TLabelRules;
    FControls: TControlRules;
    FStyles: TStyleRule; { nil when the rule is off }
    FFindings: TList<TLintFinding>;
    procedure Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
    function Wants(const pRule: string): Boolean;
    procedure CheckForm(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TUiCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FFindings:= TList<TLintFinding>.Create;
  FHold:= TVisualSharing.Take(pCtx);
  FCode:= TFormCode.Create(FHold.Run);
  FDialogs:= TDialogRules.Create(FCode, Add);
  FLabels:= TLabelRules.Create(FCode, Add);
  FControls:= TControlRules.Create(FCode, Add);
  if Wants(RULE_STYLE_MIX) then
    FStyles:= TStyleRule.Create(FCode.Index);
end;

destructor TUiCheck.Destroy;
begin
  FStyles.Free;
  FControls.Free;
  FLabels.Free;
  FDialogs.Free;
  FCode.Free;
  FFindings.Free;
  inherited;
end;

procedure TUiCheck.Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= HINT;
  Finding.FilePath:= pForm.Path;
  Finding.StartLine:= pLine;
  Finding.StartCol:= 1;
  Finding.EndLine:= pLine;
  Finding.EndCol:= 1;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

function TUiCheck.Wants(const pRule: string): Boolean;
begin
  Result:= FCtx.Wants(pRule);
end;

procedure TUiCheck.CheckForm(const pForm: TVisualForm);
begin
  if pForm.RootKind <> rkDataModule then
  begin
    FDialogs.CheckForm(pForm, Wants);
    FLabels.CheckForm(pForm, Wants);
  end;
  FControls.CheckForm(pForm, Wants);
  if FStyles <> nil then
    FStyles.Visit(pForm);
end;

function TUiCheck.Run: TArray<TLintFinding>;
begin
  FHold.Run.ForEach(CheckForm);
  if FStyles <> nil then
    FFindings.AddRange(FStyles.Findings);
  Result:= FFindings.ToArray;
end;

class procedure TV311UiRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var Rule in UI_RULES do
    ADecls.Add(V151Rule(Rule.Id, CATEGORY_VISUAL, HINT, Rule.Title, Rule.IsOn));
end;

class function TV311UiRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Wanted:= '';
  for var Rule in UI_RULES do
    if (Wanted = '') and ACtx.Wants(Rule.Id) then
      Wanted:= Rule.Id;
  if (Wanted = '') or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Check:= TUiCheck.Create(ACtx);
    try
      Result:= Check.Run;
    finally
      Check.Free;
    end;
  except
    on E: EVisualClassTable do
      Result:= NotRunFinding(ACtx.Store, Wanted, 'the table of control classes: ' + E.Message);
  end;
end;

end.
