unit LibH;
interface
uses BaseU;
type
  TLibHA = class helper for TA
    procedure Who;
  end;
  TLibHR = record helper for TR
    procedure Who;
  end;
implementation
procedure TLibHA.Who; begin Writeln('LibH.TLibHA') end;
procedure TLibHR.Who; begin Writeln('LibH.TLibHR') end;
end.
