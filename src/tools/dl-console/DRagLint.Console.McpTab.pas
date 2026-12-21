unit DRagLint.Console.McpTab;

/// <summary>The "MCP tools" tab of the DL Console: starts the engine's MCP server, lists its tools, draws the form of the
/// chosen tool and shows the answer of a call.</summary>
/// <remarks>The wiring of DRagLint.Console.Rpc (the JSON-RPC client) and DRagLint.Console.McpForms (schema to form) to the
/// window. The server calls block, so they run on a worker thread of their own, one at a time; the buttons are off
/// while one runs. Main thread only for everything public. Every child has a component name, so the GUI tests find
/// them (--test-names).</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DRagLint.Console.Model,
  DRagLint.Console.ParamForm,
  DRagLint.Console.Rpc;

type
  /// <summary>The panel that fills the MCP tools tab sheet.</summary>
  /// <remarks>Owns the client; freeing the tab stops the server and waits for a call in flight.</remarks>
  TDLMcpTab = class(TPanel)
  strict private
    FEngine: string;
    FDb: string;
    FClient: TDLRpcClient;
    FWorker: TThread;
    FForms: TArray<TDLCommandForm>;
    FTools: TListBox;
    FStart: TButton;
    FCall: TButton;
    FStop: TButton;
    FState: TStaticText;
    FParams: TDLParamForm;
    FResult: TMemo;
    procedure StartClick(pSender: TObject);
    procedure CallClick(pSender: TObject);
    procedure StopClick(pSender: TObject);
    procedure ToolPicked(pSender: TObject);
    procedure RunWorker(const pBusyText: string; const pWork: TProc);
    procedure SetButtons(pBusy: Boolean);
    procedure SetState(const pText: string);
    procedure ShowTools(const pTools: TArray<TDLCommandForm>);
    procedure ShowAnswer(const pText: string);
    procedure ShowFailure(const pText: string);
  public
    /// <summary>Builds the tab.</summary>
    /// <param name="pParent">Where the tab sits (it also owns the tab); it must be in a window.</param>
    constructor CreateIn(pParent: TWinControl);
    /// <summary>Ends the server and a call in flight.</summary>
    destructor Destroy; override;
    /// <summary>Tells the tab which engine to spawn and which database it serves.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none found (Start stays off).</param>
    /// <param name="pDb">The project bar's database; '' = serve without --db.</param>
    /// <remarks>Takes effect at the next Start; a running server keeps its database.</remarks>
    procedure Configure(const pEngine, pDb: string);  // dl:ok grouped-declaration@5c6e -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
    /// <summary>Marks the controls the tab did not create itself (the parameter form) for the GUI tests.</summary>
    procedure MarkForTests;
  end;

implementation

uses
  System.JSON,
  Winapi.Windows,
  Vcl.Forms,
  DRagLint.Console.McpForms,
  DRagLint.Console.Ui;

const
  GAP = 8;
  BAR_H = 40;
  BTN_W = 120;
  BTN_H = 26;
  LIST_W = 260;
  PARAM_H = 240;
  STATE_W = 420;
  BTN2_X = GAP + BTN_W + GAP;
  BTN3_X = BTN2_X + BTN_W + GAP;
  STATE_X = BTN3_X + BTN_W + GAP;
  SERVE_VERB = 'serve';
  SERVE_DB_FLAG = ' --db ';
  KEY_CONTENT = 'content';
  KEY_TEXT = 'text';
  KEY_IS_ERROR = 'isError';
  PROP_PREFIX = 'dl:';

constructor TDLMcpTab.CreateIn(pParent: TWinControl);
var
  Bar: TPanel;
  Right: TPanel;
  Split: TSplitter;
begin
  inherited Create(pParent);
  Parent := pParent;
  Name := 'pnlMcp';
  BevelOuter := bvNone;
  Caption := '';
  Bar := TPanel.Create(Self);
  Bar.Name := 'pnlMcpBar';
  Bar.Parent := Self;
  Bar.Align := alTop;
  Bar.Height := ScaleValue(BAR_H);
  Bar.BevelOuter := bvNone;
  Bar.Caption := '';
  FStart := TButton.Create(Self);
  FStart.Name := 'btnMcpStart';
  FStart.Caption := 'Start server';  // dl:ok hardcoded-string@b914 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  FStart.Parent := Bar;
  FStart.SetBounds(ScaleValue(GAP), ScaleValue(GAP), ScaleValue(BTN_W), ScaleValue(BTN_H));
  FStart.OnClick := StartClick;
  FCall := TButton.Create(Self);
  FCall.Name := 'btnMcpCall';
  FCall.Caption := 'Call tool';  // dl:ok hardcoded-string@e8c8 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  FCall.Parent := Bar;
  FCall.SetBounds(ScaleValue(BTN2_X), ScaleValue(GAP), ScaleValue(BTN_W), ScaleValue(BTN_H));
  FCall.OnClick := CallClick;
  FStop := TButton.Create(Self);
  FStop.Name := 'btnMcpStop';
  FStop.Caption := 'Stop server';  // dl:ok hardcoded-string@615a -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  FStop.Parent := Bar;
  FStop.SetBounds(ScaleValue(BTN3_X), ScaleValue(GAP), ScaleValue(BTN_W), ScaleValue(BTN_H));
  FStop.OnClick := StopClick;
  FState := TStaticText.Create(Self);
  FState.Name := 'lblMcpState';
  FState.AutoSize := False;
  FState.Parent := Bar;
  FState.SetBounds(ScaleValue(STATE_X), ScaleValue(GAP), ScaleValue(STATE_W), ScaleValue(BTN_H));
  FTools := TListBox.Create(Self);
  FTools.Name := 'lstMcpTools';
  FTools.Parent := Self;
  FTools.Align := alLeft;
  FTools.Width := ScaleValue(LIST_W);
  FTools.OnClick := ToolPicked;
  Split := TSplitter.Create(Self);
  Split.Name := 'splMcp';
  Split.Parent := Self;
  Split.Align := alLeft;
  Split.Left := FTools.Width;
  Right := TPanel.Create(Self);
  Right.Name := 'pnlMcpRight';
  Right.Parent := Self;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  Right.Caption := '';
  FParams := TDLParamForm.Create(Self);
  FParams.Name := 'McpParams';
  FParams.Parent := Right;
  FParams.Align := alTop;
  FParams.Height := ScaleValue(PARAM_H);
  FResult := TMemo.Create(Self);
  FResult.Name := 'memMcpResult';
  FResult.Parent := Right;
  FResult.Align := alClient;
  FResult.ReadOnly := True;
  FResult.ScrollBars := ssBoth;
  SetButtons(False);
  SetState('server not started');  // dl:ok hardcoded-string@ab8d -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
end;

destructor TDLMcpTab.Destroy;
begin
  { stopping the server first ends a read the worker waits in }
  if Assigned(FClient) then
    FClient.Stop;  // dl:ok missing-begin-end@6ba5 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  if Assigned(FWorker) then
  begin
    FWorker.WaitFor;
    TThread.RemoveQueuedEvents(FWorker);
    FreeAndNil(FWorker);
  end;
  FreeAndNil(FClient);
  inherited;
end;

procedure TDLMcpTab.Configure(const pEngine, pDb: string);  // dl:ok grouped-declaration@952a -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
begin
  FEngine := pEngine;
  FDb := pDb;
  SetButtons(False);
end;

procedure TDLMcpTab.MarkForTests;
  procedure Unmark(pControl: TWinControl);
  begin
    RemoveProp(pControl.Handle, PChar(PROP_PREFIX + pControl.Name));
  end;
begin
  MarkTree(Self);
  { the Commands tab's parameter form has children of the same names; a driver finds a control by name, so ours go unmarked }
  Unmark(FParams.memHelp);
  Unmark(FParams.sbxParams);
  Unmark(FParams.btnHelp);
end;

procedure TDLMcpTab.SetState(const pText: string);  // dl:ok method-order@292a -- REVIEWED 2026-12-21: SetState sits next to its caller helpers; reordering a large body risks the merge with sibling lanes
begin
  FState.Caption := pText;
end;

procedure TDLMcpTab.SetButtons(pBusy: Boolean);
var
  Running: Boolean;
begin
  Running := Assigned(FClient) and FClient.Running;
  FStart.Enabled := (not pBusy) and (not Running) and (FEngine <> '');
  FStop.Enabled := (not pBusy) and Running;
  FCall.Enabled := (not pBusy) and Running and FParams.Active;
end;

{ One worker at a time; its answer comes back through Queue, never from the worker thread itself. }
procedure TDLMcpTab.RunWorker(const pBusyText: string; const pWork: TProc);
begin
  if Assigned(FWorker) then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  SetButtons(True);
  SetState(pBusyText);
  FWorker := TThread.CreateAnonymousThread(pWork);
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

procedure TDLMcpTab.ShowTools(const pTools: TArray<TDLCommandForm>);
var
  Form: TDLCommandForm;
begin
  FForms := pTools;
  FTools.Items.BeginUpdate;
  try
    FTools.Items.Clear;
    for Form in FForms do
      FTools.Items.Add(Form.Words);  // dl:ok missing-begin-end@c23c -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  finally
    FTools.Items.EndUpdate;
  end;
  SetState(Length(FForms).ToString + ' tools');
  SetButtons(False);
end;

procedure TDLMcpTab.ShowAnswer(const pText: string);
begin
  FResult.Text := pText;
  SetState('call done');  // dl:ok hardcoded-string@f4bb -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  SetButtons(False);
end;

procedure TDLMcpTab.ShowFailure(const pText: string);
begin
  FResult.Text := pText;
  SetState('failed: ' + pText);
  SetButtons(False);
end;

procedure TDLMcpTab.StartClick(pSender: TObject);
var
  Client: TDLRpcClient;
  Args: string;
begin
  FreeAndNil(FClient);
  Client := TDLRpcClient.Create;
  FClient := Client;
  Args := SERVE_VERB;
  if FDb <> '' then
    Args := Args + SERVE_DB_FLAG + QuoteArg(FDb);  // dl:ok missing-begin-end@df9b -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  RunWorker('starting the server',  // dl:ok hardcoded-string@0a04 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
    procedure
    var
      Tools: TJSONArray;
      Forms: TArray<TDLCommandForm>;
      Fail: string;
    begin
      try
        Client.Start(FEngine, Args);
        Tools := Client.ListTools;
        try
          Forms := McpToolsToForms(Tools);
        finally
          Tools.Free;
        end;
        TThread.Queue(nil, procedure begin ShowTools(Forms); end);
      except  // dl:ok try-except-swallowed@7513 -- REVIEWED 2026-12-21: not swallowed: the message goes to the window through Queue (ShowFailure)
        on E: Exception do
        begin
          Fail := E.Message;
          Client.Stop;
          TThread.Queue(nil, procedure begin ShowFailure(Fail); end);
        end;
      end;
    end);
end;

procedure TDLMcpTab.ToolPicked(pSender: TObject);
begin
  if FTools.ItemIndex < 0 then
    Exit;  // dl:ok missing-begin-end@95da -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  FParams.ShowForm(FForms[FTools.ItemIndex], '', FDb);
  SetButtons(False);
end;

procedure TDLMcpTab.CallClick(pSender: TObject);
var
  Form: TDLCommandForm;
  Args: TJSONObject;
  Client: TDLRpcClient;
begin
  if (FTools.ItemIndex < 0) or not FParams.Active then
    Exit;  // dl:ok missing-begin-end@95da -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Form := FForms[FTools.ItemIndex];
  Args := McpArgsFromValues(Form, FParams.Values);
  Client := FClient;
  RunWorker('calling ' + Form.Words,
    procedure
    var
      Res: TJSONObject;
      Content: TJSONValue;
      Part: TJSONValue;
      Text: string;
      Fail: string;
    begin
      try
        Res := Client.CallTool(Form.Words, Args);
        try
          Text := '';
          Content := Res.GetValue(KEY_CONTENT);
          if Content is TJSONArray then
            for Part in TJSONArray(Content) do  // dl:ok missing-begin-end@0479 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
              Text := Text + Part.GetValue<string>(KEY_TEXT, '') + sLineBreak;  // dl:ok concat-in-loop@a51f, missing-begin-end@a51f -- REVIEWED 2026-12-21: a handful of text parts of one tool result; O(n^2) is irrelevant
          if Text = '' then
            Text := Res.ToJSON;  // dl:ok missing-begin-end@30d0 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
          if Res.GetValue<Boolean>(KEY_IS_ERROR, False) then
            Text := 'tool error: ' + Text;  // dl:ok hardcoded-string@df53, missing-begin-end@df53 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
        finally
          Res.Free;
        end;
        TThread.Queue(nil, procedure begin ShowAnswer(Text); end);
      except  // dl:ok try-except-swallowed@e5cc -- REVIEWED 2026-12-21: not swallowed: the message goes to the window through Queue (ShowFailure)
        on E: Exception do
        begin
          Fail := E.Message;
          TThread.Queue(nil, procedure begin ShowFailure(Fail); end);
        end;
      end;
    end);
end;

procedure TDLMcpTab.StopClick(pSender: TObject);
begin
  if Assigned(FWorker) then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  if Assigned(FClient) then
    FClient.Stop;  // dl:ok missing-begin-end@6ba5 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  FTools.Items.Clear;
  FForms := nil;
  SetState('server stopped');  // dl:ok hardcoded-string@0ccf -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  SetButtons(False);
end;

end.
