unit DLT.V280callview28.FakeEngine;

/// <summary>An engine for the callers view that answers when the test says so.</summary>

interface

uses
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  DragLint.Plugin.CallView;

type
  /// <summary>One question the view has sent.</summary>
  TFakeQuestion = record
    /// <summary>The request.</summary>
    Method: string;
    /// <summary>Its parameters as JSON text.</summary>
    Params: string;
    /// <summary>Receives the answer.</summary>
    OnAnswer: TProc<TJSONValue>;
    /// <summary>The view has dropped it.</summary>
    Cancelled: Boolean;
  end;

  /// <summary>Records the questions.</summary>
  TFakeEngine = class(TInterfacedObject, ICallViewEngine)
  public
    /// <summary>What was sent, in order.</summary>
    Sent: TList<TFakeQuestion>;  // dl:ok public-field@eb05 -- REVIEWED 2026-12-25 CALLVIEW28: a recorder for tests: the tests set and read it directly, there is no rule to keep
    /// <summary>What Ready answers.</summary>
    IsReady: Boolean;  // dl:ok public-field@7792 -- REVIEWED 2026-12-25 CALLVIEW28: a recorder for tests: the tests set and read it directly, there is no rule to keep
    /// <summary>What Serial answers.</summary>
    Starts: Integer;  // dl:ok public-field@0b7d -- REVIEWED 2026-12-25 CALLVIEW28: a recorder for tests: the tests set and read it directly, there is no rule to keep
    /// <summary>A ready engine.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>IsReady.</summary>
    function Ready: Boolean;
    /// <summary>A fixed text.</summary>
    function WhyNot: string;
    /// <summary>Starts.</summary>
    function Serial: Integer;
    /// <summary>Records the question.</summary>
    /// <param name="pMethod">The request.</param>
    /// <param name="pParams">Its parameters.</param>
    /// <param name="pOnAnswer">Kept for Answer.</param>
    function Send(const pMethod: string; pParams: TJSONObject; const pOnAnswer: TProc<TJSONValue>): Integer;
    /// <summary>Marks the question.</summary>
    /// <param name="pId">1 = the first one sent.</param>
    procedure Cancel(pId: Integer);
    /// <summary>Answers the last question with a method; a cancelled one gets nothing, as with the real engine.</summary>
    /// <param name="pMethod">The end of the method name.</param>
    /// <param name="pJson">The result; '' = the engine refused.</param>
    procedure Answer(const pMethod, pJson: string);
    /// <summary>How many questions with a method were sent.</summary>
    /// <param name="pMethod">The end of the method name.</param>
    function Count(const pMethod: string): Integer;
    /// <summary>The parameters of the last question with a method.</summary>
    /// <param name="pMethod">The end of the method name.</param>
    function LastParams(const pMethod: string): string;
  end;

const
  /// <summary>A subject with two callers and one callee.</summary>
  MIDDLE = '{"state":"found","word":"Middle","stamp":"1","fileChanged":false,"unsaved":false,'
    + '"subject":{"name":"uCore.Middle","id":7,"db":"p.sqlite","kind":"procedure","signature":"(X: Integer)","file":"C:\\w\\uCore.pas","line":30},'
    + '"callers":{"total":2,"unbound":0,"rows":['
    + '{"name":"uForm.TMain.GoClick","id":9,"db":"p.sqlite","file":"C:\\w\\uForm.pas","line":14,"how":"call","sure":true,"via":"","sites":3},'
    + '{"name":"Main.btnGo.OnClick","id":0,"db":"p.sqlite","file":"C:\\w\\uForm.dfm","line":4,"how":"event","sure":true,"via":"","sites":1}]},'
    + '"callees":{"total":3,"unbound":2,"rows":['
    + '{"name":"uCore.Low","id":8,"db":"p.sqlite","file":"C:\\w\\uCore.pas","line":20,"how":"call","sure":false,"via":"","sites":1}]}}';
  /// <summary>Uses: none.</summary>
  NO_ROWS = '{"total":0,"unbound":0,"rows":[]}';
  /// <summary>One event, no test, everything searched, nothing changed.</summary>
  REACHED = '{"events":{"total":1,"unbound":0,"rows":[{"name":"Main.btnGo.OnClick","id":0,"db":"p.sqlite","file":"C:\\w\\uForm.dfm","line":4,'
    + '"how":"event","sure":true,"via":"1","sites":1}]},"tests":{"total":0,"unbound":0,"rows":[]},"testsKnown":true,"complete":true,"filesChanged":0}';

implementation

constructor TFakeEngine.Create;
begin
  inherited Create;
  Sent:= TList<TFakeQuestion>.Create;
  IsReady:= True;
end;

destructor TFakeEngine.Destroy;
begin
  Sent.Free;
  inherited;
end;

function TFakeEngine.Ready: Boolean;
begin
  Result:= IsReady;
end;

function TFakeEngine.WhyNot: string;
begin
  Result:= 'Starting the engine ...';
end;

function TFakeEngine.Serial: Integer;
begin
  Result:= Starts;
end;

function TFakeEngine.Send(const pMethod: string; pParams: TJSONObject; const pOnAnswer: TProc<TJSONValue>): Integer;
begin
  var Question:= Default(TFakeQuestion);
  Question.Method:= pMethod;
  Question.Params:= pParams.ToJSON;
  Question.OnAnswer:= pOnAnswer;
  Sent.Add(Question);
  Result:= Sent.Count;
end;

procedure TFakeEngine.Cancel(pId: Integer);
begin
  var Question:= Sent[pId - 1];
  Question.Cancelled:= True;
  Sent[pId - 1]:= Question;
end;

procedure TFakeEngine.Answer(const pMethod, pJson: string);
begin
  for var I:= Sent.Count - 1 downto 0 do
  begin
    if Sent[I].Method.EndsWith(pMethod) then
    begin
      if Sent[I].Cancelled then
        Exit;
      var Json:= if pJson = '' then nil else TJSONObject.ParseJSONValue(pJson);
      try
        Sent[I].OnAnswer(Json);
      finally
        Json.Free;
      end;
      Exit;
    end;
  end;
  raise EInvalidOpException.Create('nobody asked ' + pMethod);
end;

function TFakeEngine.Count(const pMethod: string): Integer;
begin
  Result:= 0;
  for var Question in Sent do
  begin
    if Question.Method.EndsWith(pMethod) then
      Inc(Result);
  end;
end;

function TFakeEngine.LastParams(const pMethod: string): string;
begin
  Result:= '';
  for var Question in Sent do
  begin
    if Question.Method.EndsWith(pMethod) then
      Result:= Question.Params;
  end;
end;

end.
