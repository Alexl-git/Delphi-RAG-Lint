unit uClumpMandated;

{ FP-F2 (1.67) negative fixture: a parameter list a contract fixes is not a data clump.
  * GridMouseDown / PanelMouseDown / ImageMouseDown: an event-handler signature (Sender first) that the
    event type mandates.
  * IPipeHandler.HandleOpen / HandleRead / HandleClose and TPipeHandler's implementations: the interface
    fixes the signature.
  * TShape.Paint / Draw / Fill override virtuals of a library ancestor: an override cannot change its
    parameter list. }

interface

type
  TForm1 = class
  published
    procedure GridMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
    procedure PanelMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
    procedure ImageMouseDown(Sender: TObject; pShift: Integer; pX: Integer; pY: Integer);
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

end.