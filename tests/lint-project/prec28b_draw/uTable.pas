unit uTable;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Classes,
  System.SysUtils;

type
  THandler = procedure(AOwner: TObject; ACode: Integer);
  TKeeper = class
  private
    FCount: Integer;
    FList: TStringList;
    function CountStored(Index: Integer): Boolean;
  public
    constructor Create(ACount, ADepth: Integer);
    function Size(ADepth: Integer): Integer;
    property Count: Integer index 1 read FCount stored CountStored;
  end;

procedure StopAll(AOwner: TObject; ALevel: Integer);

implementation

{ silent: the table dictates the parameters }
procedure OnStart(AOwner: TObject; ACode: Integer);
begin
  if ACode > 0 then Beep;
end;

{ silent: the other build hands it on }
procedure OnOther(AOwner: TObject; ACode: Integer);
begin
  if ACode > 1 then Beep;
end;

var
  Current: THandler = nil;
{$IFDEF OTHER_BUILD}
procedure UseOther;
begin
  Current := OnOther;
end;
{$ENDIF}

const
  HANDLERS: array[0..0] of THandler = (OnStart);

{ Called from: StopAll, OnStart. A name in a comment is no use. }
procedure StopAll(AOwner: TObject; ALevel: Integer);  // HIT
begin
  if ALevel > 0 then HANDLERS[0](nil, ALevel);
end;

{ `:= TStringList.Create;` below is no use of this constructor as a value, `:= FList.Size` none of the function }
constructor TKeeper.Create(ACount, ADepth: Integer);  // HIT
begin
  inherited Create;
  FCount := ACount;
  FList := TStringList.Create;
end;

function TKeeper.Size(ADepth: Integer): Integer;  // HIT
begin
  Result := FList.Size;
end;

{ silent: an accessor of a property with an index }
function TKeeper.CountStored(Index: Integer): Boolean;
begin
  Result := FCount > 0;
end;

end.
