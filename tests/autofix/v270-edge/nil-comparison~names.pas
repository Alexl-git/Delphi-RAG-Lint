unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TMaker = function: TObject;
  TMethodMaker = function: TObject of object;
  TNotify = procedure of object;

  TBase = class
  protected
    FHeld: TObject;
  public
    function Inherited1: TObject;
  end;

  TWalk = class(TBase)
  private
    class var FShared: TObject;
  private
    FItem: TObject;
    FItems: array[0..1] of TObject;
    FMaker: TMaker;
    FMethod: TMethodMaker;
    FNotify: TNotify;
    function GetPart: TObject;
    function GetAt(I: Integer): TObject;
  public
    function Current: TObject;
    class function Common: TObject;
    procedure Ring;
    procedure Show(AMaker: TMaker; AItem: TObject);
    property Part: TObject read GetPart;
    property Plain: TObject read FItem;
    property At[I: Integer]: TObject read GetAt; default;
  end;

var
  GShared: TObject;
  Calls: Integer;

function Global: TObject;
begin
  Inc(Calls);
  Result:= GShared;
end;

function TBase.Inherited1: TObject;
begin
  Inc(Calls);
  Result:= FHeld;
end;

function TWalk.GetPart: TObject;
begin
  Inc(Calls);
  Result:= FItem;
end;

function TWalk.GetAt(I: Integer): TObject;
begin
  Inc(Calls);
  Result:= FItems[I];
end;

function TWalk.Current: TObject;
begin
  Inc(Calls);
  Result:= FItem;
end;

class function TWalk.Common: TObject;
begin
  Inc(Calls);
  Result:= FShared;
end;

procedure TWalk.Ring;
begin
end;

procedure TWalk.Show(AMaker: TMaker; AItem: TObject);

  procedure Say(const AText: string);
  begin
    Write(AText, Calls, ' ');
  end;

  function Inner: TObject;
  begin
    Inc(Calls);
    Result:= AItem;
  end;

var
  LItem: TObject;
begin
  LItem:= AItem;
  if Current = nil then Say('a');
  if Current() = nil then Say('b');
  if Self.Current <> nil then Say('c');
  if Global = nil then Say('d');
  if Global() <> nil then Say('e');
  if Inherited1 = nil then Say('f');
  if Common = nil then Say('g');
  if TWalk.Common <> nil then Say('h');
  if Inner = nil then Say('i');
  if Part = nil then Say('j');
  if Self.Part <> nil then Say('k');
  if Plain = nil then Say('l');
  if At[0] = nil then Say('m');
  if Self[1] <> nil then Say('n');
  if FItem = nil then Say('o');
  if Self.FItem <> nil then Say('p');
  if FItems[0] = nil then Say('q');
  if FItems[1] <> nil then Say('r');
  if FShared = nil then Say('s');
  if FHeld = nil then Say('t');
  if GShared <> nil then Say('u');
  if LItem = nil then Say('v');
  if AItem <> nil then Say('w');
  if @AMaker = nil then Say('x');
  if AMaker = nil then Say('y');
  if @FMaker <> nil then Say('z');
  if FMaker = nil then Say('A');
  if FMethod = nil then Say('B');
  if @FNotify = nil then Say('C');
  Writeln;
end;

procedure Run;
var
  W: TWalk;
begin
  W:= TWalk.Create;
  try
    W.FMaker:= Global;
    W.FMethod:= W.Current;
    W.Show(Global, nil);
    GShared:= W;
    W.FItem:= W;
    W.FHeld:= W;
    W.FItems[1]:= W;
    TWalk.FShared:= W;
    W.FNotify:= W.Ring;
    W.Show(Global, W);
  finally
    W.Free;
  end;
end;

end.