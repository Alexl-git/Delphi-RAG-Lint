unit uRnaBox;

interface

type
  TRnaBox = class
  private type
    TRnaInfo = record
      Track: Integer;
    end;
  private
    FTrack: Integer;
  public
    procedure Take(const AInfo: TRnaInfo);
  end;

implementation

procedure TRnaBox.Take(const AInfo: TRnaInfo);
begin
  FTrack := AInfo.Track;
end;

end.
