unit uPrivMember;

{ unused-private-member: a call with written type arguments is a use, a method resolution clause is no member
  (PREC28-B). }

interface

type
  INamed = interface
    ['{5B0C6C62-6E5D-4C5C-9A68-9A3C35B7B7A1}']
    function GetId: Integer;
  end;
  THolder = class(TInterfacedObject, INamed)
  private
    function GetHolderId: Integer;
    function INamed.GetId = GetHolderId;
    function Checked<T: class>(AObj: TObject): T;
    function NeverChecked<T: class>(AObj: TObject): T; // HIT
    procedure NeverCalled; // HIT
  public
    function FirstChar(AObj: TObject): Integer;
  end;

implementation

function THolder.GetHolderId: Integer;
begin
  Result:= 1;
end;

function THolder.Checked<T>(AObj: TObject): T;
begin
  Result:= AObj as T;
end;

function THolder.NeverChecked<T>(AObj: TObject): T;
begin
  Result:= AObj as T;
end;

procedure THolder.NeverCalled;
begin
end;

function THolder.FirstChar(AObj: TObject): Integer;
begin
  Result:= Checked<THolder>(AObj).GetHashCode;
end;

end.