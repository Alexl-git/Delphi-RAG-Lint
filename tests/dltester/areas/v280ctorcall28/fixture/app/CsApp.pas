unit CsApp;

interface

uses
  CsLib;

type
  TMaker = class
  private
    FCount: Integer;
    function GetCount: Integer;
  public
    constructor Create;
    class function Build: TMaker;
    function Leaf: Integer;
    property Count: Integer read GetCount;
  end;

  TFn = function: Integer;

var
  Setting: Integer;

function Plain: Integer;
function Load: Boolean;
function Use: Integer;
procedure ProjectWriter;
procedure ProjectCtor;
procedure ProjectClassFunction;
procedure ProjectPlain;
procedure ProjectMember(AMaker: TMaker);
procedure ProjectGetter(AMaker: TMaker);
procedure ProjectValue;
procedure LibraryCtor;
procedure LibraryCtorParens;
procedure LibraryFunction(ADialog: TLibDialog);
procedure LibraryStatement(ADialog: TLibDialog);
procedure LibraryProperty(ADialog: TLibDialog);
procedure LibraryAddress(ADialog: TLibDialog);
procedure LibraryEvent(ADialog, AOther: TLibDialog);
procedure LibraryAssigned(ADialog: TLibDialog);
procedure LibraryUnitName;
procedure LibraryArguments(ADialog: TLibDialog);
procedure LibraryGeneric;

implementation

constructor TMaker.Create;
begin
  FCount:= Plain();
end;

class function TMaker.Build: TMaker;
begin
  Result:= TMaker.Create;
end;

function TMaker.GetCount: Integer;
begin
  Result:= FCount;
end;

function TMaker.Leaf: Integer;
begin
  Result:= FCount;
end;

function Plain: Integer;
begin
  Result:= 1;
end;

function Load: Boolean;
begin
  Setting:= 5;
  Result:= True;
end;

function Use: Integer;
begin
  Result:= Setting;
end;

procedure ProjectWriter;
var
  Ok: Boolean;
begin
  Ok:= Load;
  Writeln(Ok, Use);
end;

procedure ProjectCtor;
var
  M: TMaker;
begin
  M:= TMaker.Create;
  M.Free;
end;

procedure ProjectClassFunction;
var
  M: TMaker;
begin
  M:= TMaker.Build;
  M.Free;
end;

procedure ProjectPlain;
var
  N: Integer;
begin
  N:= Plain;
  Writeln(N);
end;

procedure ProjectMember(AMaker: TMaker);
var
  N: Integer;
begin
  N:= AMaker.Leaf;
  Writeln(N);
end;

procedure ProjectGetter(AMaker: TMaker);
var
  N: Integer;
begin
  N:= AMaker.Count;
  Writeln(N);
end;

procedure ProjectValue;
var
  F: TFn;
begin
  F:= Plain;
  Writeln(Assigned(F));
end;

procedure LibraryCtor;
var
  D: TLibDialog;
begin
  D:= TLibDialog.Create;
  D.Free;
end;

procedure LibraryCtorParens;
var
  D: TLibDialog;
begin
  D:= TLibDialog.Create();
  D.Free;
end;

procedure LibraryFunction(ADialog: TLibDialog);
begin
  if ADialog.Execute then
    Writeln('yes');
end;

procedure LibraryStatement(ADialog: TLibDialog);
begin
  ADialog.Clear;
end;

procedure LibraryProperty(ADialog: TLibDialog);
begin
  Writeln(ADialog.Name);
end;

procedure LibraryAddress(ADialog: TLibDialog);
var
  P: Pointer;
begin
  P:= @TLibDialog.Execute;
  Writeln(P <> nil);
end;

procedure LibraryEvent(ADialog, AOther: TLibDialog);
begin
  ADialog.OnAsk:= AOther.Execute;
end;

procedure LibraryAssigned(ADialog: TLibDialog);
var
  Yes: Boolean;
begin
  Yes:= ADialog.Execute;
  Writeln(Yes);
end;

procedure LibraryUnitName;
var
  N: Integer;
begin
  N:= CsLib.LibTicks;
  Writeln(N);
end;

procedure LibraryGeneric;
begin
  TLibDialog.Keep<Integer>(3);
end;

procedure LibraryArguments(ADialog: TLibDialog);
begin
  if ADialog.Find(2) then
    Writeln('yes');
end;

end.
