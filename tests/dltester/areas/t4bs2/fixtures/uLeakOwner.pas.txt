unit uLeakOwner;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Forms;

type
  TProbeForm = class(TForm)
  private
    Btm: TPanel;
  public
    procedure OwnedBySelfParentedToPanel;
    procedure OwnedBySelfParentedToSelf;
    procedure OwnedByApplication;
    procedure OwnedByAOwner(AOwner: TComponent);
    procedure ExplicitNilOwner;
    procedure OwnedByOtherVariable(Holder: TComponent);
    procedure Unowned;
  end;

implementation

procedure TProbeForm.OwnedBySelfParentedToPanel;
var
  B1: TButton;
begin
  B1 := TButton.Create(Self);
  B1.Parent := Btm;
end;

procedure TProbeForm.OwnedBySelfParentedToSelf;
var
  B2: TButton;
begin
  B2 := TButton.Create(Self);
  B2.Parent := Self;
end;

procedure TProbeForm.OwnedByApplication;
var
  T3: TTimer;
begin
  T3 := TTimer.Create(Application);
end;

procedure TProbeForm.OwnedByAOwner(AOwner: TComponent);
var
  B4: TButton;
begin
  B4 := TButton.Create(AOwner);
end;

procedure TProbeForm.ExplicitNilOwner;
var
  B5: TButton;
begin
  B5 := TButton.Create(nil);
  B5.Caption := 'x';
end;

procedure TProbeForm.OwnedByOtherVariable(Holder: TComponent);
var
  B6: TButton;
begin
  B6 := TButton.Create(Holder);
  B6.Caption := 'y';
end;

procedure TProbeForm.Unowned;
var
  L7: TStringList;
begin
  L7 := TStringList.Create;
  L7.Add('z');
end;

end.
