unit uCallers;

interface

procedure OpenAll;

implementation

uses
  System.Classes, Vcl.Controls, Vcl.Forms, uHitPlace, uOkOwner, uOkHeir, uOkOwnCode, uOkCaller, uOkModeless, uOkHandedOn, uOkPopup, uHitAsked, uSecond;

procedure OpenPlaced;
var
  Dialog: TOkCaller;
begin
  Dialog:= TOkCaller.Create(nil);
  try
    Dialog.Position:= poScreenCenter;
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

procedure OpenHandedOn;
begin
  PlaceBeside(OkHandedOn);
  OkHandedOn.ShowModal;
end;

procedure OpenAll;
begin
  OkOwner.ShowModal;
  OkHeir.ShowModal;
  OkSame.ShowModal;
  OkOwnCode.ShowModal;
  OkModeless.Show;
  OkPopup.Show;
  OpenPlaced;
end;

function AskFixed(const pButton: TControl): Boolean;
var
  Dialog: THitAsked;
begin
  Dialog:= THitAsked.Create(nil);
  try
    pButton.Left:= 8;
    Result:= Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

procedure OpenFixed;
begin
  HitPlace.ShowModal;
end;

end.
