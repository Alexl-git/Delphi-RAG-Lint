unit uFreeP;

interface

uses System.Classes;
type
  TWorker = class
    FOwner: TObject;
    procedure CalcFreeSpace(AStream: TStream);
    procedure Removecomments(AList: TStringList);
    procedure Run(AItem: TObject);
    procedure Stop(AItem: TObject; Down: Boolean);
  end;
implementation
procedure TWorker.CalcFreeSpace(AStream: TStream);
begin
  AStream.Free; // HIT free-of-parameter
end;
procedure TWorker.Removecomments(AList: TStringList);
begin
  AList.Free; // HIT free-of-parameter
end;
procedure TWorker.Run(AItem: TObject);
begin
  if FOwner <> nil then
    AItem.Free; // HIT free-of-parameter
end;
procedure TWorker.Stop(AItem: TObject; Down: Boolean);
begin
  if Down then
    AItem.Free; // HIT free-of-parameter
end;

end.
