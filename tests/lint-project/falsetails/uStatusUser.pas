unit uStatusUser;

{ 2.18, missing-const-param: the class named like an interface is in another unit; the index tells. }

interface

uses
  uStatus;

function IsOld(pStatus: IStatus): Boolean;
function IsEmpty(pReader: IReader): Boolean;

implementation

function IsOld(pStatus: IStatus): Boolean;
begin
  Result:= pStatus.Version < 2;
end;

function IsEmpty(pReader: IReader): Boolean; // HIT missing-const-param
begin
  Result:= pReader.Read = 0;
end;

end.