unit DragLint.Plugin.ExtractInterfaceModel;

{ The pure half of the Extract Interface dialog (2.1 row F08): default interface name, the plan command line, the
  extract-interface/1 plan parser (member candidates) and the field list the shared refactor dialog shows
  (interface name, member checklist, "own unit" toggle + unit name, reparent, retype consumer).

  No VCL and no ToolsAPI here: DLTester links it (area v210f08). The IDE half (class picker, caret class, active
  project, menu entry) is DragLint.Plugin.Cmd.ExtractInterface.

  Engine contract read here: `extract-interface --class A[,B,C] [--name I] [--members a,b] [--own-unit U]
  [--reparent-interfaced[=norefcount]] [--retype-consumer R.p] [--project X.dproj] --db D --plan --format json`
  (several classes and --own-unit are the F26 flags: an engine without them answers with a refusal, which the
  shared dialog shows verbatim). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>Index of the interface-name field in the spec BuildExtractInterfaceSpec returns.</summary>
  EI_FIELD_NAME = 0;  // dl:ok unused-global@3029 -- named by the DLTester area v210f08, which is not part of the plugin project
  /// <summary>Index of the member checklist.</summary>
  EI_FIELD_MEMBERS = 1;  // dl:ok unused-global@0f73 -- named by the DLTester area v210f08, which is not part of the plugin project
  /// <summary>Index of the "own unit" toggle + unit name field.</summary>
  EI_FIELD_OWN_UNIT = 2;  // dl:ok unused-global@ed91 -- named by the DLTester area v210f08, which is not part of the plugin project
  /// <summary>Index of the reparent combo.</summary>
  EI_FIELD_REPARENT = 3;  // dl:ok unused-global@f68f -- named by the DLTester area v210f08, which is not part of the plugin project
  /// <summary>Index of the retype-consumer edit (present for ONE class only).</summary>
  EI_FIELD_RETYPE = 4;  // dl:ok unused-global@485f -- named by the DLTester area v210f08, which is not part of the plugin project
  /// <summary>Reparent combo value: leave the class's parent alone.</summary>
  EI_REPARENT_NONE = '';
  /// <summary>Reparent combo value: TObject base becomes TInterfacedObject (the engine flag itself).</summary>
  EI_REPARENT_INTERFACED = '--reparent-interfaced';
  /// <summary>Reparent combo value: TObject base becomes TSingletonImplementation (the engine flag itself).</summary>
  EI_REPARENT_NOREFCOUNT = '--reparent-interfaced=norefcount';
  /// <summary>Why Preview and Apply are disabled without an active project.</summary>
  EI_NO_PROJECT_REASON = 'Extract Interface needs the active project (.dproj): the engine previews and applies it through ' +
    'the project''s compile gate. Open the project in the IDE, then run Extract Interface again.';

type
  /// <summary>One member of an extract-interface plan.</summary>
  TEiCandidate = record
    /// <summary>The member's name.</summary>
    Name: string;
    /// <summary>method | property | ...; '' when the plan does not say.</summary>
    Kind: string;
  end;

  /// <summary>One class of the current unit, as the class picker lists it.</summary>
  TEiClassRow = record
    /// <summary>The class name as the outline gives it (no unit prefix).</summary>
    Name: string;
    /// <summary>The caret line lies inside the class declaration: pre-checked in the picker.</summary>
    Checked: Boolean;
  end;
  /// <summary>A parsed extract-interface/1 plan.</summary>
  /// <remarks>Value type. Valid = False: ParseError says why. Refused: the plan itself is a refusal (RefusalKind /
  /// RefusalReason) and Members is empty.</remarks>
  TEiPlan = record
    /// <summary>The output held one extract-interface/1 object.</summary>
    Valid: Boolean;
    /// <summary>Why Valid is False.</summary>
    ParseError: string;
    /// <summary>The plan carries a refusal.</summary>
    Refused: Boolean;
    /// <summary>refusal.kind.</summary>
    RefusalKind: string;
    /// <summary>refusal.reason.</summary>
    RefusalReason: string;
    /// <summary>The interface name the plan chose.</summary>
    InterfaceName: string;
    /// <summary>The members the plan would put in the interface, in plan order.</summary>
    Members: TArray<TEiCandidate>;
  end;

/// <summary>The default interface name: I + the first class's name without its leading T.</summary>
/// <param name="pClasses">The chosen classes (a unit prefix is ignored).</param>
/// <returns>'IFoo' for TFoo; '' for no class.</returns>
function DefaultInterfaceName(const pClasses: TArray<string>): string;  // dl:ok unused-public-symbol@a259 -- named by the DLTester area v210f08, which is not part of the plugin project

/// <summary>The --class argument for the chosen classes.</summary>
/// <param name="pClasses">The class names.</param>
/// <returns>The names joined by comma ('TA,TB'); empty names are skipped.</returns>
function JoinClasses(const pClasses: TArray<string>): string;  // dl:ok unused-public-symbol@bb96 -- named by the DLTester area v210f08, which is not part of the plugin project

/// <summary>The command line that asks the engine for the plan (the member candidates).</summary>
/// <param name="pBase">The spec from NewIdeRefactorSpec: ExePath and FixedArgs (--db).</param>
/// <param name="pClasses">The chosen classes.</param>
/// <returns>`"exe" extract-interface fixed... --class A,B [--name IA] --plan --format json`; several classes pass the
/// default name because the engine has no natural one for them.</returns>
function EiPlanCmdLine(const pBase: TRefactorDialogSpec; const pClasses: TArray<string>): string;

/// <summary>Parses the engine's `--plan --format json` output.</summary>
/// <param name="pOutput">stdout and stderr interleaved; the JSON object runs from the first line starting with an
/// open brace to the last close brace.</param>
/// <returns>The plan; Valid = False with ParseError for no JSON or another schema.</returns>
function ParseEiPlan(const pOutput: string): TEiPlan;
/// <summary>The classes of a unit from `outline --in <file> --db <db> --json`, for the class picker.</summary>
/// <param name="pOutlineJson">The outline output: a JSON array of rows with kind, name, line, end_line.</param>
/// <param name="pCaretLine">1-based caret line in the unit; the class whose line range holds it is Checked.</param>
/// <returns>One row per row of kind `class`, in file order; empty for output that is not a JSON array.</returns>
function ParseOutlineClasses(const pOutlineJson: string; pCaretLine: Integer): TArray<TEiClassRow>;

/// <summary>The shared dialog's spec for extracting an interface.</summary>
/// <param name="pBase">The spec from NewIdeRefactorSpec (exe, db, title).</param>
/// <param name="pClasses">The chosen classes: one, or several for their common members.</param>
/// <param name="pProject">The active .dproj; '' = none: Preview and Apply are blocked with EI_NO_PROJECT_REASON, shown as the banner
/// when the dialog opens (the engine refuses an extract-interface preview without --project).</param>
/// <param name="pPlan">The parsed plan: its members fill the checklist, all checked.</param>
/// <returns>The spec. FixedArgs = base + --class + (--project); fields in the EI_FIELD_ order (the retype edit only for
/// one class).</returns>
function BuildExtractInterfaceSpec(const pBase: TRefactorDialogSpec; const pClasses: TArray<string>;
  const pProject: string; const pPlan: TEiPlan): TRefactorDialogSpec;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  DragLint.Plugin.CmdQuote;

const
  EI_SCHEMA = 'extract-interface/1';

function BareName(const pName: string): string;
begin
  var P: Integer:= pName.LastIndexOf('.');
  Result:= if P >= 0 then pName.Substring(P + 1) else pName;
end;

function DefaultInterfaceName(const pClasses: TArray<string>): string;
begin
  Result:= '';
  if Length(pClasses) = 0 then Exit;
  var N: string:= BareName(pClasses[0]);
  if N = '' then Exit;
  if (Length(N) > 1) and (N[1] = 'T') and (UpCase(N[2]) = N[2]) then N:= N.Substring(1);
  Result:= 'I' + N;
end;

function JoinClasses(const pClasses: TArray<string>): string;
begin
  Result:= '';
  for var C: string in pClasses do
    if Trim(C) <> '' then Result:= Result + (if Result = '' then '' else ',') + Trim(C);
end;

function EiPlanCmdLine(const pBase: TRefactorDialogSpec; const pClasses: TArray<string>): string;
begin
  Result:= '"' + pBase.ExePath + '" extract-interface';
  for var A: string in pBase.FixedArgs do Result:= Result + ' ' + QuoteCmdArg(A);
  Result:= Result + ' --class ' + QuoteCmdArg(JoinClasses(pClasses));
  if Length(pClasses) > 1 then Result:= Result + ' --name ' + QuoteCmdArg(DefaultInterfaceName(pClasses));
  Result:= Result + ' --plan --format json';
end;

function InvalidPlan(const pWhy: string): TEiPlan;
begin
  Result:= Default(TEiPlan);
  Result.ParseError:= pWhy;
end;

function ParseEiPlan(const pOutput: string): TEiPlan;
begin
  var First: Integer:= if pOutput.StartsWith('{') then 1 else Pos(#10'{', pOutput);
  if First = 0 then Exit(InvalidPlan('the engine printed no JSON plan: ' + Trim(pOutput)));
  if pOutput[First] = #10 then Inc(First);
  var Last: Integer:= pOutput.LastIndexOf('}') + 1;
  if Last <= First then Exit(InvalidPlan('the engine printed no JSON plan: ' + Trim(pOutput)));
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pOutput, First, Last - First + 1));
  try
    if Root is not TJSONObject then Exit(InvalidPlan('the engine output is not a JSON object'));
    var O: TJSONObject:= TJSONObject(Root);
    if O.GetValue<string>('schema', '') <> EI_SCHEMA then Exit(InvalidPlan('not an ' + EI_SCHEMA + ' document'));
    Result:= Default(TEiPlan);
    Result.Valid:= True;
    Result.InterfaceName:= O.GetValue<string>('interface', '');
    var R: TJSONValue:= O.GetValue('refusal');
    if R is TJSONObject then
    begin
      Result.Refused:= True;
      Result.RefusalKind:= TJSONObject(R).GetValue<string>('kind', '');
      Result.RefusalReason:= TJSONObject(R).GetValue<string>('reason', '');
      Exit;
    end;
    var Ms: TJSONValue:= O.GetValue('members');
    if Ms is TJSONArray then
      for var E: TJSONValue in TJSONArray(Ms) do
        if E is TJSONObject then
        begin
          var C: TEiCandidate;
          C.Name:= TJSONObject(E).GetValue<string>('name', '');
          C.Kind:= TJSONObject(E).GetValue<string>('kind', '');
          if C.Name <> '' then Result.Members:= Result.Members + [C];
        end;
  finally
    Root.Free;
  end;
end;

function ParseOutlineClasses(const pOutlineJson: string; pCaretLine: Integer): TArray<TEiClassRow>;
begin
  Result:= nil;
  { stderr notes may precede the array: it starts at the first line that begins with an open bracket }
  var First: Integer:= 1;
  if not pOutlineJson.StartsWith('[') then
  begin
    First:= Pos(#10'[', pOutlineJson);
    if First = 0 then Exit;
    Inc(First);
  end;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pOutlineJson, First, MaxInt));
  try
    if Root is not TJSONArray then Exit;
    for var E: TJSONValue in TJSONArray(Root) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('kind', '') = 'class') then
      begin
        var Row: TEiClassRow;
        Row.Name:= TJSONObject(E).GetValue<string>('name', '');
        var L: Integer:= TJSONObject(E).GetValue<Integer>('line', 0);
        var LEnd: Integer:= TJSONObject(E).GetValue<Integer>('end_line', 0);
        Row.Checked:= InRange(pCaretLine, L, LEnd);
        if Row.Name <> '' then Result:= Result + [Row];
      end;
  finally
    Root.Free;
  end;
end;
function BuildExtractInterfaceSpec(const pBase: TRefactorDialogSpec; const pClasses: TArray<string>;
  const pProject: string; const pPlan: TEiPlan): TRefactorDialogSpec;
begin
  Result:= pBase;
  Result.Verb:= 'extract-interface';
  Result.FixedArgs:= pBase.FixedArgs + ['--class', JoinClasses(pClasses)];
  if pProject <> '' then Result.FixedArgs:= Result.FixedArgs + ['--project', pProject]
  else
  begin
    { PLUGINFIX24: the engine refuses the preview too ('no-project'), so the reason comes before Preview }
    Result.PreviewBlockedReason:= EI_NO_PROJECT_REASON;
    Result.ApplyBlockedReason  := EI_NO_PROJECT_REASON;
  end;

  var Names: TArray<string>:= nil;
  for var M: TEiCandidate in pPlan.Members do Names:= Names + [M.Name];

  var NameField: TRefactorField:= TRefactorField.Edit('Interface name', '--name',
    if pPlan.InterfaceName <> '' then pPlan.InterfaceName else DefaultInterfaceName(pClasses), True);
  var Members: TRefactorField:= TRefactorField.Edit('Members', '--members', string.Join(',', Names), False);
  Members.Kind:= rfkChecklist;
  Members.Items:= Names;
  { the toggle's suggested unit name: the interface name without its leading I, + Intf }
  var Own: TRefactorField:= TRefactorField.Edit('Own unit', '--own-unit', '', False);
  Own.Kind:= rfkToggleEdit;
  var Suggest: string:= NameField.Value;
  if (Length(Suggest) > 1) and (Suggest[1] = 'I') then Suggest:= Suggest.Substring(1);
  Own.Items:= [Suggest + 'Intf'];
  { the combo's values ARE the engine flags (positional, verbatim): '=norefcount' is one argument }
  var Reparent: TRefactorField:= TRefactorField.Edit('Reparent a TObject base', '', EI_REPARENT_NONE, False);
  Reparent.Kind:= rfkCombo;
  Reparent.Items:= [EI_REPARENT_NONE, EI_REPARENT_INTERFACED, EI_REPARENT_NOREFCOUNT];
  Result.Fields:= [NameField, Members, Own, Reparent];
  if Length(pClasses) <= 1 then
    Result.Fields:= Result.Fields + [TRefactorField.Edit('Retype consumer (Routine.param)', '--retype-consumer', '', False)];
end;

end.
