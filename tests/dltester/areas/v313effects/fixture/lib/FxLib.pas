unit FxLib;

interface

type
  TThing = class
  private
    FSize: Integer;
  public
    constructor Create;
  end;
  TReader = class
  private
    FPos: Integer;
  public
    function Pull: Integer;
    function Step: Boolean; virtual;
    function Skip: Boolean;
  end;
  TRegistry = class
    class function CountKeys: Integer;
  end;

function OpenKeys: Integer;
function Ticket: Integer;
function Fixed: Integer;
function Blank: Integer;

type
  TNumHelper = record helper for Integer
    function Shown: Integer; overload;
    function Shown(Base: Integer): Integer; overload;
    function Plain: Integer;
  end;

implementation

var
  LastTicket: Integer;

constructor TThing.Create;
begin
  FSize := 1;
end;

function TReader.Pull: Integer;
begin
  FPos := FPos + 1;
  Result := FPos;
end;

function TReader.Step: Boolean;
begin
  FPos := FPos + 1;
  Result := FPos < 9;
end;

class function TRegistry.CountKeys: Integer;
begin
  Result := 1;
end;

function OpenKeys: Integer;
begin
  Result := TRegistry.CountKeys;
end;

function Ticket: Integer;
begin
  LastTicket := LastTicket + 1;
  Result := LastTicket;
end;

function Fixed: Integer;
begin
  Result := 42;
end;

function TReader.Skip: Boolean;
begin
  Result := NotDeclaredHere(1) > 0;
end;

function Blank: Integer;
begin
  Result := NotDeclaredHere(2);
end;

function TNumHelper.Shown: Integer;
begin
  Result := NotDeclaredHere(Self);
end;

function TNumHelper.Shown(Base: Integer): Integer;
begin
  Result := NotDeclaredHere(Self + Base);
end;

function TNumHelper.Plain: Integer;
begin
  Result := NotDeclaredHere(Self);
end;

end.