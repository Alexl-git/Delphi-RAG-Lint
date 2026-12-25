unit uFreeTwice;

interface

uses
  System.Classes;

type
  TMemory = class
  public
    procedure Free(pBlock: Pointer);
  end;

procedure LastInTry;
procedure FirstInTry;
procedure FreesBlocks(pMemory: TMemory; pOne, pTwo: Pointer);

implementation

procedure TMemory.Free(pBlock: Pointer);
begin
  FreeMem(pBlock);
end;

procedure LastInTry;
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    List.Add('x');
    List.Free;
  except
    List.Free;
    raise;
  end;
end;

procedure FirstInTry;
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    List.Free;
    Writeln('x');
  except
    List.Free; // HIT
    raise;
  end;
end;

procedure FreesBlocks(pMemory: TMemory; pOne, pTwo: Pointer);
var
  Memory: TMemory;
begin
  Memory := pMemory;
  Memory.Free(pOne);
  Memory.Free(pTwo);
end;

end.
