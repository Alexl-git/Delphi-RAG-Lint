unit Clicker;

{ EVENTFIX24 fixture: two component classes with a FORWARD declaration each, like
  Vcl.ComCtrls.TToolButton in the platform library. TFwdClicker's event slot FOnClick is
  called nowhere in this index (the library case: no call site), TFwdCaller's FOnFire is
  called by Fire (FIRECALL). }

interface

uses
  System.Classes;

type
  TFwdClicker = class;
  TFwdCaller = class;

  TClickEvent = procedure(pSender: TFwdClicker) of object;
  TFireEvent = procedure(pSender: TFwdCaller) of object;

  TFwdClicker = class(TComponent)
  private
    FOnClick: TClickEvent;
  published
    property OnClick: TClickEvent read FOnClick write FOnClick;
  end;

  TFwdCaller = class(TComponent)
  private
    FOnFire: TFireEvent;
  public
    procedure Fire;
  published
    property OnFire: TFireEvent read FOnFire write FOnFire;
  end;

implementation

procedure TFwdCaller.Fire;
begin
  if Assigned(FOnFire) then
    FOnFire(Self); { FIRECALL }
end;

end.
