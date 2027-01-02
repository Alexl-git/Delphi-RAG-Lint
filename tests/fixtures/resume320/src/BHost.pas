unit BHost;

{$DEFINE WITH_EXTRA}

interface

type
  TBHost = class
  private
    FItems: Integer;
  public
    {$I shared.inc}
  end;

implementation

procedure TBHost.Common;
begin
  FItems:= 1;
end;

procedure TBHost.Extra;
begin
  FItems:= 2;
end;

end.
