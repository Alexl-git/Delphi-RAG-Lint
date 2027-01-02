unit uTwo;

{ unused-enum-value. The property of type TState belongs to the TState of this unit, not to the one of uOne. }

interface

uses
  System.Classes;

type
  TAnchor = (anLeft, anMid, anRight);
  TState = (suNone, suOpen, suDone);
  TPin = class(TComponent)
  strict private
    FAnchor: TAnchor;
    FState: TState;
  public
    procedure Run;
  published
    property Anchor: TAnchor read FAnchor write FAnchor;
    property State: TState read FState write FState;
  end;

implementation

procedure TPin.Run;
begin
  if (FAnchor = anMid) and (FState = suOpen) then Tag:= 1;
end;

end.
