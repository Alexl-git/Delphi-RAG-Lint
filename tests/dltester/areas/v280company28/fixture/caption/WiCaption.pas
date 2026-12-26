unit WiCaption;

{ a component has a Name but no Handle }

interface

uses
  System.Classes;

type
  TWiCaption = class(TComponent)
  private
    FFont: TFont;
  public
    procedure SetDefault;
  end;

implementation

procedure TWiCaption.SetDefault;
begin
  with FFont do
  begin
    Handle:= 1;
    Name:= 'Tahoma';
  end;
end;

end.
