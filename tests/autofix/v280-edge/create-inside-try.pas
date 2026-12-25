unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Classes;

type
  TThing = class
    constructor Create(AFail: Boolean);
    destructor Destroy; override;
  end;
  THas = class
    FThing: TThing;
    procedure KeepField;
  end;

var
  GThing: TThing;

constructor TThing.Create(AFail: Boolean);
begin
  inherited Create;
  if AFail then raise Exception.Create('no thing');
end;

destructor TThing.Destroy;
begin
  Writeln('thing gone');
  inherited;
end;

{ the rule itself is silent here: the object is nil before the try }
procedure KeepNilBefore(AFail: Boolean);
var
  T: TThing;
begin
  T:= nil;
  try
    T:= TThing.Create(AFail);
    Writeln('made');
  finally
    T.Free;
  end;
end;

procedure FixLibPlainList;
var
  L: TStringList;
begin
  try
    L:= TStringList.Create;
    L.Add('x');
  finally
    L.Free;
  end;
end;

procedure KeepOldObjectIsFreed;
var
  T: TThing;
begin
  T:= TThing.Create(False);
  try
    T:= TThing.Create(True);
    Writeln('made');
  finally
    T.Free;
  end;
end;

procedure KeepGlobal;
begin
  GThing:= TThing.Create(False);
  try
    GThing:= TThing.Create(True);
    Writeln('made');
  finally
    GThing.Free;
  end;
end;

procedure THas.KeepField;
begin
  FThing:= TThing.Create(False);
  try
    FThing:= TThing.Create(True);
    Writeln('made');
  finally
    FThing.Free;
  end;
end;

procedure KeepVarParam(var T: TThing);
begin
  try
    T:= TThing.Create(True);
    Writeln('made');
  finally
    T.Free;
  end;
end;

procedure KeepNestedRoutineSetsIt;
var
  T: TThing;

  function Fails: Boolean;
  begin
    T:= TThing.Create(False);
    Result:= True;
  end;

begin
  T:= nil;
  try
    T:= TThing.Create(Fails);
    Writeln('made');
  finally
    T.Free;
  end;
end;

procedure KeepNilOnlyInOneBranch(AOther: Boolean);
var
  T: TThing;
begin
  T:= TThing.Create(False);
  if AOther then
    T:= nil;
  try
    T:= TThing.Create(True);
    Writeln('made');
  finally
    T.Free;
  end;
end;

procedure Try1(const AName: string; const AProc: TProc);
begin
  try
    AProc();
    Writeln(AName, ' ok');
  except
    on E: Exception do Writeln(AName, ' ', E.ClassName);
  end;
end;

procedure Run;
begin
  Try1('nil before', procedure begin KeepNilBefore(False); end);
  Try1('nil before, fails', procedure begin KeepNilBefore(True); end);
  Try1('list', procedure begin FixLibPlainList; end);
  Try1('old', procedure begin KeepOldObjectIsFreed; end);
  Try1('global', procedure begin KeepGlobal; end);
  Try1('field', procedure
    var
      H: THas;
    begin
      H:= THas.Create;
      try
        H.KeepField;
      finally
        H.Free;
      end;
    end);
  Try1('var', procedure
    var
      T: TThing;
    begin
      T:= TThing.Create(False);
      KeepVarParam(T);
    end);
  Try1('nested', procedure begin KeepNestedRoutineSetsIt; end);
  Try1('branch', procedure begin KeepNilOnlyInOneBranch(False); end);
end;

end.