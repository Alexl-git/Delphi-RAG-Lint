unit Lib.Sys.Api;

{ 1.70 INITDEPS fixture, library side: a DOTTED library unit (like System.Classes) -- a qualified name
  Lib.Sys.Api.TApi.Hello must map to the unit Lib.Sys.Api, not to Lib or Lib.Sys. }

interface

type
  TApi = class
  public
    class procedure Hello;
  end;

procedure LibInit;

implementation

class procedure TApi.Hello;
begin
end;

procedure LibInit;
begin
end;

end.