unit uLeakOwner;

{ object-leak: a routine of another unit that destroys its parameter, raise, an interface cast and an array
  constructor take the object over (PREC28-B). }

interface

uses
  System.SysUtils,
  System.Classes,
  uFreeHelp;

type
  IWorker = interface
    procedure Work;
  end;
  TWorker = class(TInterfacedObject, IWorker)
    procedure Work;
  end;
  TItem = class
    Name: string;
  end;

function FreedElsewhere: Integer;
function FreedElsewhereInHandler: Integer;
procedure Raised;
function AsInterface: IWorker;
function InArray(const AOld: TArray<TItem>): TArray<TItem>;
function OnlyTouched: Integer;
function TouchedInFinally: Integer;
function TextOnly: string;

implementation

procedure TWorker.Work;
begin
end;

function FreedElsewhere: Integer;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    Result:= L.Count;
  finally
    ReleaseObj(L);
  end;
end;

function FreedElsewhereInHandler: Integer;
var
  L: TStringList;
begin
  Result:= 0;
  try
    L:= TStringList.Create;
    try
      Result:= L.Count;
    finally
      ReleaseObj(L);
    end;
  except
    on E: EListError do Result:= -1;
  end;
end;

procedure Raised;
var
  E: EArgumentException;
begin
  E:= EArgumentException.Create('wrong');
  E.HelpContext:= 7;
  raise E;
end;

function AsInterface: IWorker;
var
  W: TWorker;
begin
  W:= TWorker.Create;
  W.Work;
  Result:= W as IWorker;
end;

function InArray(const AOld: TArray<TItem>): TArray<TItem>;
var
  Item: TItem;
begin
  Item:= TItem.Create;
  Item.Name:= 'new';
  Result:= AOld + [Item];
end;

function OnlyTouched: Integer;
var
  L: TStringList;
begin
  L:= TStringList.Create; // HIT
  TouchObj(L);
  Result:= L.Count;
end;

function TouchedInFinally: Integer;
var
  L: TStringList;
begin
  L:= TStringList.Create; // HIT
  try
    Result:= L.Count;
  finally
    TouchObj(L);
  end;
end;

function TextOnly: string;
begin
  var S:= string.Create(' ', 4);
  Result:= 'x' + S;
end;

end.