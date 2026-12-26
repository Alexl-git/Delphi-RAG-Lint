unit System.Classes;

interface

type
  TNotifyEvent = procedure(Sender: TObject) of object;

  TList = class(TObject)
  public
    function Add(Item: Pointer): Integer;
  end;

  TComponent = class(TObject)
  public
    constructor Create(AOwner: TComponent); virtual;
    procedure InsertComponent(AComponent: TComponent);
  end;

  TThread = class(TObject)
  private
    FFreeOnTerminate: Boolean;
  protected
    procedure Execute; virtual; abstract;
  public
    constructor Create(ASuspended: Boolean);
    procedure Start;
    class procedure Queue(AThread: TThread; AMethod: TProc);
    property FreeOnTerminate: Boolean read FFreeOnTerminate write FFreeOnTerminate;
  end;

implementation

function TList.Add(Item: Pointer): Integer;
begin
  Result := 0;
end;

constructor TComponent.Create(AOwner: TComponent);
begin
  if AOwner <> nil then AOwner.InsertComponent(Self);
end;

procedure TComponent.InsertComponent(AComponent: TComponent);
begin
end;

constructor TThread.Create(ASuspended: Boolean);
begin
  inherited Create;
end;

procedure TThread.Start;
begin
end;

class procedure TThread.Queue(AThread: TThread; AMethod: TProc);
begin
end;

end.