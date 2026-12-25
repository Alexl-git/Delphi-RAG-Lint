unit uTable;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils;

type
  THandler = procedure(AOwner: TObject; ACode: Integer);
  TKeeper = class
  private
    FCount: Integer;
    function CountStored(Index: Integer): Boolean;
  public
    property Count: Integer index 1 read FCount stored CountStored;
  end;

procedure StopAll(AOwner: TObject; ALevel: Integer);

implementation

{ silent: the table dictates the parameters }
procedure OnStart(AOwner: TObject; ACode: Integer);
begin
  if ACode > 0 then Beep;
end;

const
  HANDLERS: array[0..0] of THandler = (OnStart);

procedure StopAll(AOwner: TObject; ALevel: Integer);  // HIT
begin
  if ALevel > 0 then HANDLERS[0](nil, ALevel);
end;

{ silent: an accessor of a property with an index }
function TKeeper.CountStored(Index: Integer): Boolean;
begin
  Result := FCount > 0;
end;

end.
