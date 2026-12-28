unit System.Classes;

{ A small stand-in for the RTL unit: the test needs the names only. }

interface

type
  TNotifyEvent = procedure(Sender: TObject) of object;

  TPersistent = class
  public
    procedure Assign(Source: TPersistent); virtual;
  end;

  TStringList = class(TPersistent)
  end;

implementation

procedure TPersistent.Assign(Source: TPersistent);
begin
end;

end.
