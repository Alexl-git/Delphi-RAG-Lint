unit uStatus;

{ 2.18, missing-const-param: a class named like an interface has no reference count to save. }

interface

type
  IVersioned = class
  public
    Version: Integer;
  end;

  IStatus = class(IVersioned)
  end;

  IReader = interface
    ['{0C7B7B3E-52C7-4C0D-8F8B-0E9D9A1B7C11}']
    function Read: Integer;
  end;

function VersionOf(pStatus: IStatus): Integer;
function ReadOnce(pReader: IReader): Integer;

implementation

function VersionOf(pStatus: IStatus): Integer;
begin
  Result:= pStatus.Version;
end;

function ReadOnce(pReader: IReader): Integer; // HIT missing-const-param
begin
  Result:= pReader.Read;
end;

end.