unit uLeakOk;

interface

uses
  System.Classes, System.SysUtils;

type
  TOwnForm = class
    procedure Release;
  end;

procedure HandOver(AKind: Integer; AInto: TList);
procedure OwnedByFlag(AOwned: Boolean);
procedure ReleaseEnds;
procedure ExceptArm(AInto: TList);

implementation

procedure TOwnForm.Release;
begin
  Free;
end;

procedure HandOver(AKind: Integer; AInto: TList);
var
  L: TStringList;
begin
  L := nil;
  if AKind > 0 then
    L := TStringList.Create; // OK maybe-object-leak
  if L <> nil then
  begin
    if AKind > 5 then AInto.Add(L) else L.Free;
  end;
end;

procedure OwnedByFlag(AOwned: Boolean);
var
  L: TStringList;
begin
  L := nil;
  if AOwned then
    L := TStringList.Create; // OK maybe-object-leak
  if L <> nil then
    if AOwned then L.Free;
end;

procedure ReleaseEnds;
var
  F: TOwnForm;
begin
  F := TOwnForm.Create; // OK maybe-object-leak // OK object-leak
  F.Release;
end;

procedure ExceptArm(AInto: TList);
var
  L: TStringList;
begin
  try
    L := TStringList.Create; // OK maybe-object-leak
    try
      L.LoadFromFile('a.txt');
      AInto.Add(L);
    except
      L.Free;
      raise;
    end;
  except
    Writeln('failed');
  end;
end;

end.
