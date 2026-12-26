unit uObjFree;

interface

procedure EarlyFree;
procedure SecondFree;
procedure CreatedInside;
procedure Unprotected;
procedure OtherObject;
procedure CreatedAgain;
procedure ExceptOnly;

implementation

uses
  System.Classes, System.SysUtils;

procedure EarlyFree;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    if L.Count = 0 then
    begin
      L.Free;
      Exit;
    end;
    L.Sort;
  finally
    L.Free;
  end;
end;

procedure SecondFree;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L.Sort;
  finally
    L.Free;
  end;
  L.Free;
end;

procedure CreatedInside;
var
  L: TStringList;
begin
  L:= nil;
  try
    L:= TStringList.Create;
    L.Sort;
    L.Free;
    L:= TStringList.Create;
    L.Sort;
  finally
    FreeAndNil(L);
  end;
end;

procedure Unprotected;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  L.Sort;
  L.Free; // HIT
end;

procedure OtherObject;
var
  L, M: TStringList;
begin
  L:= TStringList.Create;
  M:= TStringList.Create;
  try
    M.Sort;
    L.Sort;
    L.Free; // HIT
  finally
    M.Free;
  end;
end;

procedure CreatedAgain;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L.Sort;
  finally
    L.Free;
  end;
  L:= TStringList.Create;
  L.Sort;
  L.Free; // HIT
end;

procedure ExceptOnly;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L.Sort;
    L.Free; // HIT
  except
    Writeln('x');
  end;
end;

end.