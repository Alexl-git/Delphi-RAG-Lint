unit DRagLint.V311.FaultRules;

{ drag-lint 2.11, faults of the user interface: catalog and run. The checks are in DRagLint.V311.FormFaults, DRagLint.V311.InputFaults and
  DRagLint.V311.ModalFaults. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms and the code of the project, so they run in lint-all only.</remarks>
  TV311FaultRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project and the code that opens them.</summary>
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
  DRagLint.V311.ControlUse,
  DRagLint.V311.FormCode,
  DRagLint.V311.FormFaults,
  DRagLint.V311.InputFaults,
  DRagLint.V311.ModalFaults,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Model;

const
  CATEGORY_VISUAL = 'visual';
  CATEGORY_BUG = 'bug-patterns';
  HINT = 'hint';
  WARNING = 'warning';

type
  TFaultRule = record
    Id, Category, Severity, Title: string;
    IsOn: Boolean;
  end;

const
  FAULT_RULES: array[0..13] of TFaultRule = (
    (Id: RULE_WRONG_RESULT; Category: CATEGORY_VISUAL; Severity: WARNING; Title: 'A button says Cancel and closes the dialog with OK, or the reverse; lint-all only'; IsOn: False),
    (Id: RULE_NEVER_ON; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'A control is disabled or hidden in the form file, and no code names it: nobody can use it; lint-all only'; IsOn: False),
    (Id: RULE_DEFAULT_CAPTION; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'The user reads a text of the designer: Button1, Label1, Edit1, Form1; lint-all only'; IsOn: True),
    (Id: RULE_TEXT_TWICE; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'Two items of one menu, or two buttons beside each other, have the same text and do different things; lint-all only'; IsOn: False),
    (Id: RULE_RESIZE_EMPTY; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'The window can be made larger, but its grid, list or memo keeps its size; lint-all only'; IsOn: True),
    (Id: RULE_OFF_SCREEN; Category: CATEGORY_VISUAL; Severity: WARNING; Title: 'A form with Position = poDesigned was saved at a place outside the screen; lint-all only'; IsOn: False),
    (Id: RULE_NOT_SCALED; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'One form has Scaled = False, the others of the program do not: with large fonts it stays small beside them; lint-all only'; IsOn: False),
    (Id: RULE_INPUT_RAW; Category: CATEGORY_BUG; Severity: HINT; Title: 'StrToInt, StrToFloat or StrToDate on the text of an input control without a check: a typing mistake raises an exception; lint-all only'; IsOn: True),
    (Id: RULE_INDEX_RAW; Category: CATEGORY_BUG; Severity: WARNING; Title: 'Items[ItemIndex] in an event without a look at -1: an exception when nothing is selected; lint-all only'; IsOn: False),
    (Id: RULE_AMPERSAND; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'A caption takes a file name or a name from the database and swallows its ampersand: R&D reads RD; lint-all only'; IsOn: False),
    (Id: RULE_DATE_ORDER; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'The screen shows day and month in a fixed order, whatever the country setting says; lint-all only'; IsOn: False),
    (Id: RULE_MESSAGE_LOOP; Category: CATEGORY_VISUAL; Severity: HINT; Title: 'A message box in a loop: the user has to close one per pass; lint-all only'; IsOn: True),
    (Id: RULE_MODAL_KEPT; Category: CATEGORY_BUG; Severity: HINT; Title: 'A dialog is created with an owner, shown and not freed: every call leaves one more in memory; lint-all only'; IsOn: False),
    (Id: RULE_RESULT_IGNORED; Category: CATEGORY_BUG; Severity: WARNING; Title: 'A dialog has OK and Cancel, and no code looks which one was pressed; lint-all only'; IsOn: False));

type
  TFaultCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold;  // dl:ok field-could-be-local -- REVIEWED 2026-12-27 UIRULES311C: the interface reference keeps the shared run alive as long as the check uses it
    FCode: TFormCode;
    FUse: TControlUse;
    FForms: TFormFaults;
    FInputs: TInputFaults;
    FModals: TModalFaults;
    FFindings: TList<TLintFinding>;
    procedure Add(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
    function Wants(const pRule: string): Boolean;
    procedure CheckForm(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TFaultCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FFindings:= TList<TLintFinding>.Create;
  FHold:= TVisualSharing.Take(pCtx);
  FCode:= TFormCode.Create(FHold.Run);
  FUse:= TControlUse.Create(FCode);
  FForms:= TFormFaults.Create(FCode, FUse, Add);
  FInputs:= TInputFaults.Create(FCode, Add);
  FModals:= TModalFaults.Create(FCode, Add);
end;

destructor TFaultCheck.Destroy;
begin
  FModals.Free;
  FInputs.Free;
  FForms.Free;
  FUse.Free;
  FCode.Free;
  FFindings.Free;
  inherited;
end;

function SeverityOf(const pRule: string): string;
begin
  Result:= HINT;
  for var Rule in FAULT_RULES do
    if Rule.Id = pRule then
      Exit(Rule.Severity);
end;

procedure TFaultCheck.Add(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= SeverityOf(pRule);
  Finding.FilePath:= pPath;
  Finding.StartLine:= pLine;
  Finding.StartCol:= pCol;
  Finding.EndLine:= pLine;
  Finding.EndCol:= pCol;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

function TFaultCheck.Wants(const pRule: string): Boolean;
begin
  Result:= FCtx.Wants(pRule);
end;

procedure TFaultCheck.CheckForm(const pForm: TVisualForm);
begin
  FForms.CheckForm(pForm, Wants);
  FInputs.CheckForm(pForm, Wants);
  if Wants(RULE_MODAL_KEPT) or Wants(RULE_RESULT_IGNORED) then
    FModals.NoteForm(pForm);
end;

function TFaultCheck.Run: TArray<TLintFinding>;
begin
  FHold.Run.ForEach(CheckForm);
  FForms.Finish;
  FModals.Finish(Wants);
  Result:= FFindings.ToArray;
end;

class procedure TV311FaultRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var Rule in FAULT_RULES do
    ADecls.Add(V151Rule(Rule.Id, Rule.Category, Rule.Severity, Rule.Title, Rule.IsOn));
end;

class function TV311FaultRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Wanted:= '';
  for var Rule in FAULT_RULES do
    if (Wanted = '') and ACtx.Wants(Rule.Id) then
      Wanted:= Rule.Id;
  if (Wanted = '') or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Check:= TFaultCheck.Create(ACtx);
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
