unit uRnaReal;

interface

type
  TagRnaInfo = record
    Size: Integer;
    Mask: Integer;
  end;
  TRnaInfo = TagRnaInfo;

procedure Show(const AInfo: TRnaInfo);

implementation

procedure Show(const AInfo: TRnaInfo);
begin
  Writeln(AInfo.Size, AInfo.Mask);
end;

end.
