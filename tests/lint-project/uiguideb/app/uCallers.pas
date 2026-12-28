unit uCallers;

interface

procedure OpenAll;

implementation

uses
  System.Classes, Vcl.Forms, uHitPlace, uOkOwner, uOkHeir, uOkOwnCode, uOkCaller, uOkModeless;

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

procedure OpenAll;
begin
  OkOwner.ShowModal;
  OkHeir.ShowModal;
  OkOwnCode.ShowModal;
  OkModeless.Show;
  OpenPlaced;
end;

procedure OpenFixed;
begin
  HitPlace.ShowModal;
end;

end.
