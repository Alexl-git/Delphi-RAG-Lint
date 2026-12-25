unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TNoObject = function: TObject;
  TBox = class
  private
    function GetPart: TObject;
  public
    Item: TObject;
    property Part: TObject read GetPart;
  end;

function TBox.GetPart: TObject;
begin
  Writeln('getter');
  Result:= nil;
end;

function NoObject: TObject;
begin
  Writeln('called');
  Result:= nil;
end;

procedure One(B: TBox; F: TNoObject; P: Pointer; const A: TArray<Integer>);
begin
  if F = nil then Writeln('function gives nil');
  if B = nil then Writeln('no box') else if B.Item <> nil then Writeln('item');
  if (B <> nil) and (B.Part = nil) then Writeln('no part');
  if P = nil then Writeln('no pointer');
  if A = nil then Writeln('no array');
end;

procedure Run;
var
  B: TBox;
begin
  One(nil, NoObject, nil, nil);
  B:= TBox.Create;
  try
    One(B, NoObject, B, [1]);
    B.Item:= B;
    One(B, NoObject, B, [1]);
  finally
    B.Free;
  end;
end;

end.
