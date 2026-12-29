unit BaseU;
interface
type
  TRoot = class end;
  TA = class(TRoot)
    procedure Who;
  end;
  TKid = class(TA) end;
  TR = record
    N: Integer;
    procedure Who;
  end;
implementation
procedure TA.Who; begin Writeln('BaseU.TA') end;
procedure TR.Who; begin Writeln('BaseU.TR') end;
end.
