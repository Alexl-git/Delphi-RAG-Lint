unit Data.DB;

{ Stand-in for the RTL unit. }

interface

type
  TDataSet = class
  private
    FActive: Boolean;
  public
    procedure Open;
    property Active: Boolean read FActive;
    procedure Refresh;
  end;

implementation

procedure TDataSet.Open;
begin
end;

procedure TDataSet.Refresh;
begin
end;

end.
