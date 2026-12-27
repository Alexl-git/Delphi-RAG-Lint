unit DRagLint.V311.UiRulesB;

{ drag-lint 2.11, second half of the rules from public UI guidelines: catalog and run. The checks are in DRagLint.V311.CaptionRules and
  DRagLint.V311.LayoutRules. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms and the code of the project, so they run in lint-all only.</remarks>
  TV311UiRulesB = class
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
  DRagLint.V311.CaptionRules,
  DRagLint.V311.FormCode,
  DRagLint.V311.LayoutRules,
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
  UI_RULES: array[0..16] of TUiRule = (
    (Id: RULE_DOTS; Title: 'A caption ends in two or four dots instead of an ellipsis; lint-all only'; IsOn: False),
    (Id: RULE_NO_ELLIPSIS; Title: 'A command starts by asking for a file, colour or printer, and its caption has no ellipsis; lint-all only'; IsOn: False),
    (Id: RULE_PUNCTUATION; Title: 'The caption of a button, menu item or tab ends in a full stop or colon; lint-all only'; IsOn: False),
    (Id: RULE_ALT_LETTER; Title: 'A shortcut Alt and a letter or digit takes the key away from menus and underlined letters; lint-all only'; IsOn: False),
    (Id: RULE_KNOWN_KEY; Title: 'A shortcut everybody knows, Ctrl+C or Ctrl+S, does something else; lint-all only'; IsOn: False),
    (Id: RULE_MENU_LONG; Title: 'A menu has more than 25 items on one level, or a menu bar more than 10; lint-all only'; IsOn: False),
    (Id: RULE_MENU_DEEP; Title: 'A menu has three or more levels below the menu bar; lint-all only'; IsOn: False),
    (Id: RULE_HINT_LONG; Title: 'A hint has more than 25 words; lint-all only'; IsOn: False),
    (Id: RULE_RADIO_COUNT; Title: 'A single radio button, or more than seven in one group; lint-all only'; IsOn: False),
    (Id: RULE_POSITION; Title: 'A dialog opens at a fixed point of the screen instead of over its owner; lint-all only'; IsOn: False),
    (Id: RULE_TOPMOST; Title: 'A dialog stays on top of all other programs; lint-all only'; IsOn: False),
    (Id: RULE_NO_CLOSE; Title: 'A dialog has no close box in its title bar; lint-all only'; IsOn: False),
    (Id: RULE_TOO_BIG; Title: 'A window of fixed size does not fit on a screen of 1366 x 768; lint-all only'; IsOn: False),
    (Id: RULE_GROUP_NESTED; Title: 'A group box lies in another group box; lint-all only'; IsOn: False),
    (Id: RULE_TABS_NESTED; Title: 'Tabs lie on a page of other tabs; lint-all only'; IsOn: False),
    (Id: RULE_TABS_SINGLE; Title: 'A page control has a single tab, and no code adds another; lint-all only'; IsOn: False),
    (Id: RULE_CRAMPED; Title: 'Controls are less than 5 pixels apart without touching: one finding per form; lint-all only'; IsOn: False));

type
  TUiCheckB = class
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold;  // dl:ok field-could-be-local -- REVIEWED 2026-12-27 UIRULES311B: the interface reference keeps the shared run alive as long as the check uses it
    FCode: TFormCode;
    FCaptions: TCaptionRules;
    FLayout: TLayoutRules;
    FFindings: TList<TLintFinding>;
    procedure Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
    function Wants(const pRule: string): Boolean;
    procedure CheckForm(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TUiCheckB.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FFindings:= TList<TLintFinding>.Create;
  FHold:= TVisualSharing.Take(pCtx);
  FCode:= TFormCode.Create(FHold.Run);
  FCaptions:= TCaptionRules.Create(FCode, Add);
  FLayout:= TLayoutRules.Create(FCode, Add);
end;

destructor TUiCheckB.Destroy;
begin
  FLayout.Free;
  FCaptions.Free;
  FCode.Free;
  FFindings.Free;
  inherited;
end;

procedure TUiCheckB.Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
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

function TUiCheckB.Wants(const pRule: string): Boolean;
begin
  Result:= FCtx.Wants(pRule);
end;

procedure TUiCheckB.CheckForm(const pForm: TVisualForm);
begin
  FCaptions.CheckForm(pForm, Wants);
  if pForm.RootKind <> rkDataModule then
    FLayout.CheckForm(pForm, Wants);
end;

function TUiCheckB.Run: TArray<TLintFinding>;
begin
  FHold.Run.ForEach(CheckForm);
  Result:= FFindings.ToArray;
end;

class procedure TV311UiRulesB.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var Rule in UI_RULES do
    ADecls.Add(V151Rule(Rule.Id, CATEGORY_VISUAL, HINT, Rule.Title, Rule.IsOn));
end;

class function TV311UiRulesB.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Wanted:= '';
  for var Rule in UI_RULES do
    if (Wanted = '') and ACtx.Wants(Rule.Id) then
      Wanted:= Rule.Id;
  if (Wanted = '') or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Check:= TUiCheckB.Create(ACtx);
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