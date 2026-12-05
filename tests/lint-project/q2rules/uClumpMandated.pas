unit uClumpMandated;

{ FP-F2 (1.67) negative fixture: a parameter list a contract fixes is not a data clump.
  * GridMouseDown / PanelMouseDown / ImageMouseDown: an event-handler signature (Sender first) that the
    event type mandates.
  * IPipeHandler.HandleOpen / HandleRead / HandleClose and TPipeHandler's implementations: the interface
    fixes the signature.
  * TShape.Paint / Draw / Fill override virtuals of a library ancestor: an override cannot change its
    parameter list.
  * LoadFile -> LoadFileEx -> LoadFileCore: two thin wrappers forwarding the same parameters to the routine that
    does the work -- one routine's signature, layered, not a clump travelling through three routines. }

interface

type
  TForm1 = class
  published
    procedure GridMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
    procedure PanelMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
    procedure ImageMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
  end;

  { the Sender TYPES differ, so the shared group (pShift, pX, pY) does not carry Sender: each routine is still a handler }
  TForm2 = class
  published
    procedure ImageMouseUp(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
    procedure GridMouseMove(Sender: TControl; pShift: Integer; pX: Integer; pY: Integer);
    procedure ChartMouseUp(Sender: TComponent; pShift: Integer; pX: Integer; pY: Integer);
  end;

  IPipeHandler = interface
    function HandleOpen(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
    function HandleRead(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
    function HandleClose(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
  end;

  TPipeHandler = class(TInterfacedObject, IPipeHandler)
  public
    function HandleOpen(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
    function HandleRead(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
    function HandleClose(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
  end;

  TShape = class(TLibShape)
  public
    procedure Paint(pLeft: Double; pTop: Double; pScale: Double); override;
    procedure Draw(pLeft: Double; pTop: Double; pScale: Double); override;
    procedure Fill(pLeft: Double; pTop: Double; pScale: Double); override;
  end;

function LoadFile(const pPath: string; pMode: Integer; pRetries: Integer): Integer;
function LoadFileEx(const pPath: string; pMode: Integer; pRetries: Integer; pStrict: Boolean): Integer;
function LoadFileCore(const pPath: string; pMode: Integer; pRetries: Integer; pStrict: Boolean): Integer;

implementation

var
  GSink: Integer;

procedure TForm1.GridMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift + pX + pY;
end;

procedure TForm1.PanelMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift - pX - pY;
end;

procedure TForm1.ImageMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift * pX * pY;
end;

procedure TForm2.ImageMouseUp(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift + pX - pY;
end;

procedure TForm2.GridMouseMove(Sender: TControl; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift - pX + pY;
end;

procedure TForm2.ChartMouseUp(Sender: TComponent; pShift: Integer; pX: Integer; pY: Integer);
begin
  GSink:= pShift * pX + pY;
end;

function TPipeHandler.HandleOpen(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
begin
  pReply:= pPayload;
  Result:= pSession > 0;
end;

function TPipeHandler.HandleRead(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
begin
  pReply:= pPayload + pPayload;
  Result:= pSession > 1;
end;

function TPipeHandler.HandleClose(const pPayload: string; pSession: Integer; out pReply: string): Boolean;
begin
  pReply:= '';
  Result:= (pSession > 2) and (pPayload <> '');
end;

procedure TShape.Paint(pLeft: Double; pTop: Double; pScale: Double);
begin
  GSink:= Round(pLeft + pTop + pScale);
end;

procedure TShape.Draw(pLeft: Double; pTop: Double; pScale: Double);
begin
  GSink:= Round(pLeft - pTop - pScale);
end;

procedure TShape.Fill(pLeft: Double; pTop: Double; pScale: Double);
begin
  GSink:= Round(pLeft * pTop * pScale);
end;

function LoadFile(const pPath: string; pMode: Integer; pRetries: Integer): Integer;
begin
  Result:= LoadFileEx(pPath, pMode, pRetries, False);
end;

function LoadFileEx(const pPath: string; pMode: Integer; pRetries: Integer; pStrict: Boolean): Integer;
begin
  Result:= LoadFileCore(pPath, pMode, pRetries, pStrict);
end;

function LoadFileCore(const pPath: string; pMode: Integer; pRetries: Integer; pStrict: Boolean): Integer;
var
  I: Integer;
begin
  Result:= 0;
  for I:= 1 to pRetries do
  begin
    if pStrict and (pPath = '') then Exit(-1);
    Result:= Result + pMode;
    if Result > 100 then Break;
  end;
  GSink:= Result;
end;

end.