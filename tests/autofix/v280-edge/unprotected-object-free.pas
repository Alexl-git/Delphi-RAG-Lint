unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TThing = class
    Value: Integer;
    destructor Destroy; override;
  end;

var
  GFlag : Boolean;
  GCount: Integer;
  GOther: TThing;

destructor TThing.Destroy;
begin
  Writeln('thing gone');
  inherited;
end;

function Boom: Integer;
begin
  raise Exception.Create('boom');
end;

procedure FixPlainStores(AValue: Integer);
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  GCount:= AValue;
  GFlag:= AValue > 2;
  Thing.Free;
end;

procedure KeepCall;
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  GCount:= Boom;
  Thing.Free;
end;

procedure KeepDivision(AValue: Integer);
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  GCount:= 6 div AValue;
  Thing.Free;
end;

procedure KeepNilObject;
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  GCount:= GOther.Value;
  Thing.Free;
end;

procedure KeepExit(AStop: Boolean);
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  if AStop then Exit;
  GCount:= 1;
  Thing.Free;
end;

{ neither the creation nor the release has the usual form }
procedure KeepMadeElsewhere;
var
  Thing: TThing;
  Other: TObject;
begin
  Thing:= TThing.Create;
  Other:= Thing;
  GCount:= 1;
  (Other as TThing).Free;
end;

function Made: TThing;
begin
  Result:= TThing.Create;
end;

procedure KeepMadeByAFunction;
var
  Thing: TThing;
begin
  Thing:= Made;
  GCount:= 1;
  Thing.Free;
end;

procedure KeepRaise(AStop: Boolean);
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  if AStop then raise Exception.Create('stop');
  GCount:= 1;
  Thing.Free;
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
  Try1('plain', procedure begin FixPlainStores(3); end);
  Try1('call', procedure begin KeepCall; end);
  Try1('div', procedure begin KeepDivision(0); end);
  Try1('nil', procedure begin KeepNilObject; end);
  Try1('exit', procedure begin KeepExit(True); end);
  Try1('elsewhere', procedure begin KeepMadeElsewhere; end);
  Try1('function', procedure begin KeepMadeByAFunction; end);
  Try1('raise', procedure begin KeepRaise(True); end);
  Writeln(GCount, GFlag);
end;

end.