unit uShort;

interface

uses
  System.Classes;

type
  TBase = class
  private
    FList: TStringList;
    function GetItem(pIndex: Integer): string;
  public
    property Items[pIndex: Integer]: string read GetItem; default;
  end;

  TChild = class(TBase)
  private
    FOther: TBase;
  public
    function First: string;
    function Second: string;
  end;

procedure Branches(A, B: Boolean; I: Integer; P: PBoolean);

implementation

function TBase.GetItem(pIndex: Integer): string;
begin
  Result := FList[pIndex];
end;

function TChild.First: string;
begin
  Result := inherited Items[0];
end;

function TChild.Second: string;
begin
  Result := FOther.Items[1]; // HIT explicit-default-property-reference
end;

procedure Branches(A, B: Boolean; I: Integer; P: PBoolean);
begin
  if not A = B then
    Writeln('1')
  else
    Writeln('2');
  if not I > 5 then
    Writeln('3')
  else
    Writeln('4');
  if not (A = B) then // HIT negated-condition-with-else
    Writeln('5')
  else
    Writeln('6');
  if not P^ then // HIT negated-condition-with-else
    Writeln('7')
  else
    Writeln('8');
  if not (I > 5) then // HIT negated-condition-with-else
    Writeln('9')
  else
    Writeln('10');
end;

end.