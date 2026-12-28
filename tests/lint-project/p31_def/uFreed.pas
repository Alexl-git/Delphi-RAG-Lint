unit uFreed;

{ maybe-double-free: a method with a var or out parameter gives the variable a new object. }

interface

uses
  System.Classes;

type
  TSource = class
  public
    procedure GetPart(AIndex: Integer; out APart: TStringList);
    procedure ShowPart(AIndex: Integer; APart: TStringList);
  end;

procedure Copy(ASource: TSource);
procedure Print(ASource: TSource);

implementation

procedure TSource.GetPart(AIndex: Integer; out APart: TStringList);
begin
  APart := TStringList.Create;
  APart.Capacity := AIndex;
end;

procedure TSource.ShowPart(AIndex: Integer; APart: TStringList);
begin
  APart.Capacity := AIndex;
end;

procedure Copy(ASource: TSource);
var
  Part: TStringList;
begin
  Part := TStringList.Create;
  Part.Free;
  ASource.GetPart(1, Part);
  Part.Free; // OK double-free
end;

procedure Print(ASource: TSource);
var
  Part: TStringList;
begin
  Part := TStringList.Create;
  Part.Free;
  ASource.ShowPart(1, Part);
  Part.Free; // HIT double-free
end;

end.