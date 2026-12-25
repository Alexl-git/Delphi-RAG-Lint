unit uBounds;

interface

uses
  System.Classes, Vcl.Controls;

type
  TPanelBox = class(TCustomControl)
  private
    FChild: TControl;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Rebuild;
    procedure AddChild;
  end;

implementation

constructor TPanelBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Width := 185;
  Height := 41;
end;

procedure TPanelBox.Rebuild;
begin
  Width := 300; // HIT
  FChild.SetBounds(8, 8, 75, 25); // HIT
end;

procedure TPanelBox.AddChild;
begin
  FChild := TControl.Create(Self);
  FChild.SetBounds(8, 8, 75, 25);
  FChild.Parent := Self;
end;

end.
