unit CHost;

interface

type
  TCHost = class
  private
    FItems: Integer;
  public
    {$I shared.inc}
  end;

implementation

procedure TCHost.Common;
begin
  FItems:= 3;
end;

end.
