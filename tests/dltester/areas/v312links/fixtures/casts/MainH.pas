unit MainH;
interface
uses BaseU;
type
  TMainHA = class helper for TA
    procedure Who;
  end;
  TMainHR = record helper for TR
    procedure Who;
  end;
implementation
procedure TMainHA.Who; begin Writeln('MainH.TMainHA') end;
procedure TMainHR.Who; begin Writeln('MainH.TMainHR') end;
end.
