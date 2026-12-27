unit uLeak;

interface

uses
  System.Classes, System.SysUtils;

type
  TWatched = class
    constructor Create(ASource: TStringList);
  end;

  TKeeper = class
    constructor Create(AOwner: TList);
  end;

procedure LogInTest(AKind: Integer);
procedure MaybeFree(AKind: Integer; AFlag: Boolean);
procedure ListenerOnly(ASource: TStringList);
procedure LocalArrayStore;
procedure HandInTry;
procedure FormatArg;
procedure LockRelease;
procedure RealOwner(AOwner: TList);

implementation

type
  TResource = class
    Name: string;
    procedure Release;
  end;

procedure TResource.Release;
begin
  Name := '';
end;

constructor TWatched.Create(ASource: TStringList);
begin
  inherited Create;
  ASource.AddObject('listener', Self);
  ASource.Clear;
end;

constructor TKeeper.Create(AOwner: TList);
begin
  inherited Create;
  AOwner.Add(Self);
end;

procedure Dump(AList: TStringList);
begin
  AList.Sort;
end;

procedure LogInTest(AKind: Integer);
var
  L: TStringList;
begin
  L := nil;
  if AKind > 0 then
    L := TStringList.Create; // HIT maybe-object-leak
  if L <> nil then
    Dump(L);
end;

procedure MaybeFree(AKind: Integer; AFlag: Boolean);
var
  L: TStringList;
begin
  L := nil;
  if AKind > 0 then
    L := TStringList.Create; // HIT maybe-object-leak
  if L <> nil then
  begin
    if AFlag then L.Free;
  end;
end;

procedure ListenerOnly(ASource: TStringList);
var
  W: TWatched;
begin
  W := TWatched.Create(ASource);
  Writeln(W.ClassName);
end;

procedure LocalArrayStore;
var
  L: TStringList;
  Tmp: array[0..3] of TObject;
  I: Integer;
begin
  L := TStringList.Create;
  for I := 0 to 3 do
    Tmp[I] := L;
  Writeln(Tmp[0].ClassName);
end;

procedure HandInTry;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.LoadFromFile('a.txt');
    Dump(L);
  except
    L.Free;
    raise;
  end;
end;

procedure FormatArg;
var
  L: TStringList;
begin
  L := TStringList.Create;
  Writeln(Format('%p', [Pointer(L)]));
  Writeln(Format('%s', [L.Text]));
end;

procedure LockRelease;
var
  R: TResource;
begin
  R := TResource.Create; // HIT object-leak
  R.Name := 'x';
  R.Release;
end;

procedure RealOwner(AOwner: TList);
var
  K: TKeeper;
begin
  K := TKeeper.Create(AOwner); // OK maybe-object-leak
  Writeln(K.ClassName);
end;

end.
