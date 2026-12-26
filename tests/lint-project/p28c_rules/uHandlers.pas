unit uHandlers;

interface

uses
  System.Classes;

type
  TGridView = class
  private
    FOnDrawCell: TNotifyEvent;
    FOnScroll: TNotifyEvent;
    function HasDrawCellHandler: Boolean;
  public
    procedure DrawCell;
    procedure Scroll;
  end;

implementation

function TGridView.HasDrawCellHandler: Boolean;
begin
  Result := Assigned(FOnDrawCell);
end;

procedure TGridView.DrawCell;
begin
  if HasDrawCellHandler then
    FOnDrawCell(Self);
end;

procedure TGridView.Scroll;
begin
  FOnScroll(Self); // HIT
end;

end.
