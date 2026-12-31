unit uORDERS;

interface

uses
  iORDERS;

type
  TmcORDERS = class(TInterfacedObject, ImcORDERS)
  private
    FTITLE: string;
    function getTITLE: string;
    procedure setTITLE(const Value: string);
  public
    property TITLE: string read getTITLE write setTITLE;
  end;

implementation

function TmcORDERS.getTITLE: string;
begin
  Result := FTITLE;
end;

procedure TmcORDERS.setTITLE(const Value: string);
begin
  FTITLE := Value;
end;

end.
