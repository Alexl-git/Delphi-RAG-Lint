unit uHk.Editors;

interface

implementation

uses
  uHk.Plan, uHk.Ed, uHk.Vw;

function ShowHkEditor(APlan: TObject): Boolean;
var
  F: TfrmHkEd;
begin
  F:= TfrmHkEd.Create(nil);
  try
    Result:= F.ShowModal = 1;
  finally
    F.Free;
  end;
end;

function ShowHkViewer(APlan: TObject): Boolean;
var
  F: TfrmHkVw;
begin
  F:= TfrmHkVw.Create(nil);
  try
    Result:= F.ShowModal = 1;
  finally
    F.Free;
  end;
end;

initialization
  uHk.Plan.HkEditHook:= ShowHkEditor;
  uHk.Plan.HkViewHook:= ShowHkViewer;

finalization
  uHk.Plan.HkEditHook:= nil;

end.