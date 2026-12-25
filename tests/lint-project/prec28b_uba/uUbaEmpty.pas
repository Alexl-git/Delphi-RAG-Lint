unit uUbaEmpty;

{ used-before-assignment: a record of arrays starts empty, and Number.TryParse reads no number (PREC28-B). }

interface

uses
  uLibRec;

type
  TNames = record
    Items: TArray<string>;
    Title: string;
    procedure Clear;
  end;
  TCounted = record
    Items: TArray<string>;
    Count: Integer;
  end;

function Collect(ACount: Integer): Integer;
function CollectOwn(ACount: Integer): Integer;
function CollectCounted(ACount: Integer): Integer;
function Parsed(const AText: string): Extended;
function Compared(const AText: string): Boolean;

implementation

procedure TNames.Clear;
begin
  Items:= nil;
end;

function Collect(ACount: Integer): Integer;
var
  List, Other: Vector<string>;
begin
  if ACount > 1 then List:= Other;
  Result:= List.Count;
end;

function CollectOwn(ACount: Integer): Integer;
var
  Names, Other: TNames;
begin
  if ACount > 1 then Names:= Other;
  Result:= Length(Names.Items);
end;

function CollectCounted(ACount: Integer): Integer;
var
  Names, Other: TCounted;
begin
  Other.Count:= 1;
  if ACount > 1 then Names:= Other;
  Result:= Names.Count; // HIT
end;

function Parsed(const AText: string): Extended;
var
  Number: Extended;
begin
  if not Number.TryParse(AText, Number) then Number:= 0;
  Result:= Number;
end;

function Compared(const AText: string): Boolean;
var
  Number: Extended;
begin
  Result:= Number > 0; // HIT
end;

end.
