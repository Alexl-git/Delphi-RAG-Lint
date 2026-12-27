unit uLeak2;

interface

uses
  System.Classes, System.SysUtils;

type
  TWatched = class
    constructor Create;
  end;

procedure RegisterOnly;
procedure HandInTry;
procedure ArrayOfConst;
procedure AsCast;

var
  GRegistry: TStringList;

implementation

constructor TWatched.Create;
begin
  inherited Create;
  GRegistry.AddObject('seen', Self);
  GRegistry.Clear;
end;

procedure Show(const AArgs: array of const);
begin
  Writeln(Length(AArgs));
end;

procedure RegisterOnly;
var
  W: TWatched;
begin
  W := TWatched.Create;
  Writeln(W.ClassName);
end;

procedure HandInTry;
var
  L: TStringList;
begin
  try
    L := TStringList.Create; // HIT maybe-object-leak
    try
      L.LoadFromFile('a.txt');
      Writeln(Assigned(L));
    except
      L.Free;
      raise;
    end;
  except
    Writeln('failed');
  end;
end;

procedure ArrayOfConst;
var
  L: TStringList;
begin
  L := TStringList.Create;
  L.Add('x');
  Show([L]);
end;

procedure AsCast;
var
  C: TComponent;
begin
  C := TComponent.Create(nil);
  Writeln((C as IInterface) <> nil);
end;

end.
