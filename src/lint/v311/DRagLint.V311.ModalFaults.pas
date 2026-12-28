unit DRagLint.V311.ModalFaults;

{ drag-lint 2.11, faults of windows that code opens: message-box-in-loop, modal-form-not-freed, modal-result-ignored.

  The first two need the units alone, the third also the forms. None asks the platform library. }

interface

uses
  System.Generics.Collections,
  TreeSitter,
  DRagLint.V151.DFMA.Support,
  DRagLint.V311.ControlUse,
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: one message per pass of a loop.</summary>
  RULE_MESSAGE_LOOP = 'message-box-in-loop';
  /// <summary>Rule id: every call of the dialog leaves a form behind.</summary>
  RULE_MODAL_KEPT = 'modal-form-not-freed';
  /// <summary>Rule id: Cancel does the same as OK.</summary>
  RULE_RESULT_IGNORED = 'modal-result-ignored';

type
  /// <summary>The checks of the calls that open a window.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TModalFaults = class
  strict private
    type
      TDialog = record
        ClassName_: string;
        { OK and Cancel, an input, and nothing in the form that tells them apart }
        AsksCaller: Boolean;
        FreesItself: Boolean;
      end;
    var
      FCode: TFormCode; { not owned }
      FReport: TFaultReport;
      FDialogs: TDictionary<string, TDialog>;
      FUnit: TPasUnit;
    procedure CheckMessage(const pCall: TTSNode);
    procedure CheckOpens(const pRoutine: TPasRoutine; const pWants: TUiWanted);
    procedure CheckKept(const pText: string; pLine: Integer);
    procedure CheckIgnored(const pText: string; pLine: Integer);
    function UnitsWith(const pNames: string): TArray<string>;
    function LeavesLoop(const pCall, pLoop: TTSNode): Boolean;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TFaultReport);
    /// <summary>Frees the notes.</summary>
    destructor Destroy; override;
    /// <summary>Notes what a form is; call it for every form before Finish.</summary>
    /// <param name="pForm">The form.</param>
    procedure NoteForm(const pForm: TVisualForm);
    /// <summary>Checks the units of the project.</summary>
    /// <param name="pWants">Which rules to run.</param>
    procedure Finish(const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V210.Ast;

const
  MESSAGE_NAMES = '''showmessage'', ''showmessagefmt'', ''messagedlg'', ''messagedlgpos'', ''messagebox''';
  SQL_UNITS = 'SELECT DISTINCT f.path FROM refs r JOIN files f ON f.id = r.file_id WHERE LOWER(r.name_text) IN (%s) AND LOWER(f.path) LIKE ''%%.pas'' ORDER BY f.path';
  LOOPS: array[0..2] of string = ('while', 'for', 'foreach');
  LEAVES = '\b(?:Exit|Break|Abort|raise|Halt|Terminate|Close|Stop\w*|Cancel\w*|Done)\b';

constructor TModalFaults.Create(const pCode: TFormCode; const pReport: TFaultReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
  FDialogs:= TDictionary<string, TDialog>.Create;
end;

destructor TModalFaults.Destroy;
begin
  FDialogs.Free;
  inherited;
end;

function TModalFaults.UnitsWith(const pNames: string): TArray<string>;
begin
  Result:= nil;
  var Query:= FCode.Index.Open(Format(SQL_UNITS, [pNames]), []);
  try
    while not Query.Eof do
    begin
      Result:= Result + [Query.Fields[0].AsString];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ ---------- messages in a loop ---------- }

{ Behind the call, inside the blocks up to the loop, the code leaves the loop. }
function TModalFaults.LeavesLoop(const pCall, pLoop: TTSNode): Boolean;
begin
  Result:= False;
  var Leaves_:= TRegEx.Create(LEAVES, [roIgnoreCase]);
  var Up:= pCall.Parent;
  while not Up.IsNull and not V210Same(Up, pLoop) do
  begin
    if MatchStr(Up.NodeType, ['block', 'caseCase', 'try', 'exceptionHandler', 'statements']) and
      Leaves_.IsMatch(FUnit.Text(Up).Substring(Integer(pCall.EndByte - Up.StartByte))) then
      Exit(True);
    Up:= Up.Parent;
  end;
end;

procedure TModalFaults.CheckMessage(const pCall: TTSNode);  // dl:ok too-many-exit-points@3943 -- REVIEWED 2026-12-27 UIRULES311C: one guard clause per reason to stay silent, each says which
begin
  var Name:= FUnit.Text(V210Leaf(pCall));
  if not MatchText(Name, ['ShowMessage', 'ShowMessageFmt', 'MessageDlg', 'MessageDlgPos', 'MessageBox']) or (pCall.Parent.NodeType <> V210_STATEMENT) then
    Exit;
  { a question belongs to the item, a message alone does not }
  if TRegEx.IsMatch(FUnit.Text(pCall), '\bmb(?:Yes|No|Cancel|Retry|Ignore|All|Abort)\w*|\bMB_(?:YESNO|OKCANCEL|RETRY|ABORT)\w*', [roIgnoreCase]) then
    Exit;
  var Below:= pCall;
  var Up:= pCall.Parent;
  while not Up.IsNull and not MatchStr(Up.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    if MatchStr(Up.NodeType, LOOPS) then
      Break;
    if Up.NodeType = 'repeat' then
      Exit;
    Below:= Up;
    Up:= Up.Parent;
  end;
  if Up.IsNull or not MatchStr(Up.NodeType, LOOPS) then
    Exit;
  var Head:= FUnit.Text(Up).Substring(0, Integer(Below.StartByte - Up.StartByte));
  if Up.NodeType = 'while' then
  begin
    { a loop over records, lines or files; `while not Done` waits for the user }
    if not TRegEx.IsMatch(Head, '\bEof\b|[<>]|\bMoveNext\b|\bFindNext\b', [roIgnoreCase]) or TRegEx.IsMatch(Head, '\bnot\s+(?!\(?\s*(?:[\w.]+\.)?Eof\b)|\bTrue\b', [roIgnoreCase]) then
      Exit;
  end
  else if TRegEx.IsMatch(Head, ':=\s*-?\d+\s*(?:down)?to\s*\d\s*do\b', [roIgnoreCase]) then
    Exit;
  { the loop asks until the answer is good: the message says what was wrong with it }
  if LeavesLoop(pCall, Up) or TRegEx.IsMatch(FUnit.Text(Up), '\b(?:InputQuery|InputBox|ShowModal)\b', [roIgnoreCase]) then
    Exit;
  FReport(RULE_MESSAGE_LOOP, FUnit.Path, NodeLine(pCall), NodeCol(FUnit.Path, pCall), Format('%s in a loop (line %d): the user has to close a box in every pass and cannot stop it. Collect the texts and show them once.',
    [Name, NodeLine(Up)]));
end;

{ ---------- forms ---------- }

procedure TModalFaults.NoteForm(const pForm: TVisualForm);
begin
  if not IsForm(pForm) then
    Exit;
  var Dialog: TDialog;
  Dialog.ClassName_:= pForm.Root.ClsName;
  Dialog.FreesItself:= False;
  var Decides: Boolean:= pForm.Root.Has('OnClose') or pForm.Root.Has('OnCloseQuery') or pForm.Root.Has('OnDestroy');
  var Frees:= TRegEx.Create('\bcaFree\b|(?<![.\w])(?:Self\s*\.\s*)?(?:Release|Free)\s*;', [roIgnoreCase]);
  var Answer:= TRegEx.Create('\bModalResult\b', [roIgnoreCase]);
  var Input:= TRegEx.Create('Edit|Memo|Combo|CheckBox|Radio|ListBox|Grid|Picker', [roIgnoreCase]);
  for var Path in FCode.UnitsOf(pForm) do
  begin
    var Text:= FCode.Index.TextOf(Path).CodeOf(1, MaxInt);
    Dialog.FreesItself:= Dialog.FreesItself or Frees.IsMatch(Text);
    Decides:= Decides or Answer.IsMatch(Text);
  end;
  var HasOk: Boolean:= False;
  var HasCancel: Boolean:= False;
  var HasInput: Boolean:= False;
  for var Obj in pForm.Objects do
  begin
    if MatchText(Obj.Text('ModalResult'), ['1', 'mrOk', '6', 'mrYes']) or MatchText(Obj.Text('Kind'), ['bkOK', 'bkYes']) then
    begin
      HasOk:= True;
      Decides:= Decides or Obj.Has('OnClick') or Obj.Has('Action');
    end;
    if MatchText(Obj.Text('ModalResult'), ['2', 'mrCancel', '7', 'mrNo']) or MatchText(Obj.Text('Kind'), ['bkCancel', 'bkNo']) then
    begin
      HasCancel:= True;
      Decides:= Decides or Obj.Has('OnClick') or Obj.Has('Action');
    end;
    HasInput:= HasInput or ((RoleOf(Obj) in [vrEdit, vrCheck]) or Input.IsMatch(Obj.ClsName)) and (Obj.Shown = vsShown);
  end;
  Dialog.AsksCaller:= HasOk and HasCancel and HasInput and not Decides and not FCode.HasHeirs(pForm);
  FDialogs.AddOrSetValue(LowerCase(pForm.Root.ClsName), Dialog);
  if pForm.Root.ObjName <> '' then
    FDialogs.AddOrSetValue(LowerCase(pForm.Root.ObjName), Dialog);
end;

function LineAt(const pText: string; pIndex: Integer): Integer;
begin
  Result:= pText.Substring(0, pIndex - 1).CountChar(#10);
end;

procedure TModalFaults.CheckKept(const pText: string; pLine: Integer);
const
  CREATES = '\b(\w+)\s*:=\s*(?:\w+\s*\.\s*)?(T\w+)\s*\.\s*Create\s*\(\s*(Application|Self|Owner)\s*\)';
  INLINE_OPEN = '\b(T\w+)\s*\.\s*Create\s*\(\s*(Application|Self|Owner)\s*\)\s*\.\s*ShowModal\b';
begin
  for var Match in TRegEx.Matches(pText, CREATES, [roIgnoreCase]) do
  begin
    var Name:= Match.Groups[1].Value;
    var Dialog: TDialog;
    if not FDialogs.TryGetValue(LowerCase(Match.Groups[2].Value), Dialog) or Dialog.FreesItself then
      Continue;
    if not TRegEx.IsMatch(pText, '\b' + Name + '\s*\.\s*ShowModal\b', [roIgnoreCase]) or
      TRegEx.IsMatch(pText, '\b' + Name + '\s*\.\s*(?:Free|Release|Destroy|DisposeOf)\b|\bFreeAndNil\s*\(\s*' + Name + '\s*\)|\bAssigned\s*\(\s*' + Name + '\s*\)|\b' + Name +
      '\s*(?:=|<>)\s*nil\b|[(,]\s*' + Name + '\s*[,)]|\bResult\s*:=\s*' + Name + '\s*;|\bwith\b[^;]*\b' + Name + '\b|\b(?:Free|Release)\s*;', [roIgnoreCase]) then
      Continue;
    FReport(RULE_MODAL_KEPT, FUnit.Path, pLine + LineAt(pText, Match.Index), 1, Format('%s := %s.Create(%s) is shown with ShowModal and never freed: every call leaves one more form in memory until %s is freed. Free it in a finally block.',
      [Name, Match.Groups[2].Value, Match.Groups[3].Value, Match.Groups[3].Value]));
  end;
  for var Match in TRegEx.Matches(pText, INLINE_OPEN, [roIgnoreCase]) do
  begin
    var Dialog: TDialog;
    if FDialogs.TryGetValue(LowerCase(Match.Groups[1].Value), Dialog) and not Dialog.FreesItself then
      FReport(RULE_MODAL_KEPT, FUnit.Path, pLine + LineAt(pText, Match.Index), 1, Format('%s.Create(%s).ShowModal: nothing can free this form, every call leaves one more in memory until %s is freed.',
        [Match.Groups[1].Value, Match.Groups[2].Value, Match.Groups[2].Value]));
  end;
end;

procedure TModalFaults.CheckIgnored(const pText: string; pLine: Integer);
const
  STATEMENT = '(?:;|\bbegin\b|\bthen\b|\belse\b|\bdo\b|\btry\b)\s*(\w+)\s*\.\s*ShowModal\s*(?:\(\s*\)\s*)?(?=;|\bend\b|\belse\b|\bfinally\b|\bexcept\b)';
begin
  if TRegEx.IsMatch(pText, '\bModalResult\b', [roIgnoreCase]) then
    Exit;
  for var Match in TRegEx.Matches(pText, STATEMENT, [roIgnoreCase]) do
  begin
    var Name:= Match.Groups[1].Value;
    var Made:= TRegEx.Match(pText, '\b' + Name + '\s*:=\s*(?:\w+\s*\.\s*)?(T\w+)\s*\.\s*Create\b', [roIgnoreCase]);
    var Dialog: TDialog;
    if not FDialogs.TryGetValue(LowerCase(if Made.Success then Made.Groups[1].Value else Name), Dialog) or not Dialog.AsksCaller then
      Continue;
    FReport(RULE_RESULT_IGNORED, FUnit.Path, pLine + LineAt(pText, Match.Groups[1].Index), 1, Format('%s.ShowModal: %s has an OK and a Cancel button, but neither this call nor the form looks which one was pressed. Cancel does the same as OK.',
      [Name, Dialog.ClassName_]));
  end;
end;

procedure TModalFaults.CheckOpens(const pRoutine: TPasRoutine; const pWants: TUiWanted);
begin
  var First:= NodeLine(pRoutine.Body);
  var Text:= FCode.Index.TextOf(FUnit.Path).CodeOf(First, First + FUnit.Text(pRoutine.Body).CountChar(#10));
  if not ContainsText(Text, 'ShowModal') then
    Exit;
  if pWants(RULE_MODAL_KEPT) then
    CheckKept(Text, First);
  if pWants(RULE_RESULT_IGNORED) then
    CheckIgnored(Text, First);
end;

procedure TModalFaults.Finish(const pWants: TUiWanted);
begin
  if pWants(RULE_MESSAGE_LOOP) then
    for var Path in UnitsWith(MESSAGE_NAMES) do
    begin
      FUnit:= LoadPas(Path);
      if not FUnit.Ok then
        Continue;
      var Calls:= TList<TTSNode>.Create;
      try
        for var Routine in FUnit.Routines do
          V210Collect(Routine.Body, V210_CALL, Calls);
        for var Call in Calls do
          CheckMessage(Call);
      finally
        Calls.Free;
      end;
    end;
  if pWants(RULE_MODAL_KEPT) or pWants(RULE_RESULT_IGNORED) then
    for var Path in UnitsWith('''showmodal''') do
    begin
      FUnit:= LoadPas(Path);
      if FUnit.Ok then
        for var Routine in FUnit.Routines do
          if not Routine.Body.IsNull then
            CheckOpens(Routine, pWants);
    end;
end;

end.