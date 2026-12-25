unit Vcl.Controls;

interface

uses
  System.Classes;

type
  TControl = class(TComponent)
  private
    FParent: TControl;
    FWidth: Integer;
    FHeight: Integer;
  public
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); virtual;
    property Parent: TControl read FParent write FParent;
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
  end;

  TCustomControl = class(TControl)
  end;

implementation

procedure TControl.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  FWidth := AWidth;
  FHeight := AHeight;
end;

end.
