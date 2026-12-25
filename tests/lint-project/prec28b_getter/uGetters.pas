unit uGetters;

{ property-getter-with-effect: the state change must be the getter's own, not one further down (PREC28-B). }

interface

type
  TDriver = class
  private
    FLast: Integer;
    FReads: Integer;
    FNext: Integer;
    procedure Check(ACode: Integer);
    function Ask(ACode: Integer): Integer;
    procedure Advance;
    function GetVersion: Integer;
    function GetReads: Integer;
    function GetNext: Integer;
    function GetDebug: Boolean;
  public
    property Version: Integer read GetVersion;
    property Reads: Integer read GetReads; // HIT
    property Next: Integer read GetNext; // HIT
    property Debug: Boolean read GetDebug;
  end;

implementation

var
  Table: array[0..1] of string;

procedure FillTable;
begin
  Table[0]:= 'True';
end;

function TextToBool(const AText: string): Boolean;
begin
  FillTable;
  Result:= AText = Table[0];
end;

procedure TDriver.Check(ACode: Integer);
begin
  FLast:= ACode;
end;

function TDriver.Ask(ACode: Integer): Integer;
begin
  Check(ACode);
  Result:= ACode;
end;

procedure TDriver.Advance;
begin
  FNext:= FNext + 1;
end;

function TDriver.GetVersion: Integer;
begin
  Result:= Ask(1);
end;

function TDriver.GetReads: Integer;
begin
  FReads:= FReads + 1;
  Result:= FReads;
end;

function TDriver.GetNext: Integer;
begin
  Advance;
  Result:= FNext;
end;

function TDriver.GetDebug: Boolean;
begin
  Result:= TextToBool('True');
end;

end.