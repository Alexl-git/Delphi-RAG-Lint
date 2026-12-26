unit uWithCast;

{ redundant-cast: inside a with the name may belong to the opened record, not to a parameter elsewhere (PREC28-B). }

interface

uses
  Winapi.Messages;

type
  TScrollKind = (skLine, skPage);
  TView = class
  private
    function Shown(ScrollCode: TScrollKind): Boolean;
  public
    function Handle(const AMessage: TWMScroll): Boolean;
    function Current(ScrollCode: TScrollKind): Boolean;
  end;

implementation

function TView.Shown(ScrollCode: TScrollKind): Boolean;
begin
  Result := ScrollCode = skPage;
end;

function TView.Handle(const AMessage: TWMScroll): Boolean;
begin
  with AMessage do
    Result := Shown(TScrollKind(ScrollCode));
end;

function TView.Current(ScrollCode: TScrollKind): Boolean;
begin
  Result := Shown(TScrollKind(ScrollCode)); // HIT
end;

end.
