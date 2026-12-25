unit uBareFree;

{ bare-free-in-finally: a HIT line frees Self while the local object of the method is left. }

interface

type
  TItem = class
    procedure Run;
  end;

  TWork = class
  private
    FItem: TItem;
  public
    procedure Wrong;
    procedure WrongSelf;
    procedure WrongInline;
    procedure Right;
    procedure InWith;
    procedure FreedLater;
    procedure NoLocal;
    procedure HandedOver;
    procedure CreatedInside;
  end;

procedure Plain;

implementation

procedure TItem.Run;
begin
end;

procedure TWork.Wrong;
var
  L: TItem;
begin
  L:= TItem.Create;
  try
    L.Run;
  finally
    Free; // HIT
  end;
end;

procedure TWork.WrongSelf;
var
  L: TItem;
begin
  L:= TItem.Create();
  try
    L.Run;
  finally
    Self.Free; // HIT
  end;
end;

procedure TWork.WrongInline;
begin
  var L: TItem:= TItem.Create;
  try
    L.Run;
  finally
    Destroy; // HIT
  end;
end;

procedure TWork.Right;
var
  L: TItem;
begin
  L:= TItem.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
end;

procedure TWork.InWith;
var
  L: TItem;
begin
  L:= TItem.Create;
  with L do
  try
    Run;
  finally
    Free;
  end;
end;

procedure TWork.FreedLater;
var
  L: TItem;
begin
  L:= TItem.Create;
  try
    L.Run;
  finally
    Free;
    L.Free;
  end;
end;

procedure TWork.NoLocal;
begin
  try
    FItem.Run;
  finally
    Free;
  end;
end;

procedure TWork.HandedOver;
var
  L: TItem;
begin
  L:= TItem.Create;
  FItem:= L;
  try
    L.Run;
  finally
    Free;
  end;
end;

procedure TWork.CreatedInside;
var
  L: TItem;
begin
  try
    L:= TItem.Create;
    L.Run;
  finally
    Free;
  end;
end;

procedure Free;
begin
end;

procedure Plain;
var
  L: TItem;
begin
  L:= TItem.Create;
  try
    L.Run;
  finally
    Free;
  end;
end;

end.
