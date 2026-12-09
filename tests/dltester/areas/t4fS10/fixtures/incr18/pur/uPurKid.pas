unit uPurKid;

interface

uses
  uPurBase;

type
  TPurKid = class(TPurBase)
  public
    procedure Work;
  end;

procedure DriveKid(AKid: TPurKid);

implementation

var
  Extra: Integer;

procedure TPurKid.Work;
begin
  Extra := 1;
end;

procedure DriveKid(AKid: TPurKid);
begin
  AKid.Work;
end;

end.