unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
  private
    FValue: Integer;
    FNext : TBox;
    function Own: Integer;
    function Behind: Integer;
  public
    function Value: Integer;
    procedure KeepSelfMayBeNil;
    procedure KeepNilBehind;
  end;

function TBox.Own: Integer;
begin
  Result:= FValue;
end;

function TBox.Behind: Integer;
begin
  Result:= FNext.FValue;
end;

function TBox.Value: Integer;
begin
  Result:= FValue;
end;

function IsBig(AValue: Integer): Boolean;
begin
  Result:= AValue > 100;
end;

function Half(AValue: Integer): Integer;
begin
  Result:= 100 div AValue;
end;

function Item(const A: TArray<Integer>; AIndex: Integer): Integer;
begin
  Result:= A[AIndex];
end;

function Same(AValue: Integer): Integer;
begin
  Result:= AValue;
end;

{ the other build does something here }
function Loaded: Boolean;
begin
  {$IFDEF OTHERBUILD}
  Writeln('loading');
  {$ENDIF}
  Result:= True;
end;

{$IFDEF OTHERBUILD}
function Ready: Boolean;
begin
  Writeln('getting ready');
  Result:= True;
end;
{$ELSE}
function Ready: Boolean;
begin
  Result:= True;
end;
{$ENDIF}

procedure KeepBodyWithACondition;
begin
  Loaded;
  Writeln('loaded');
end;

procedure KeepSecondBodyInAnotherBuild;
begin
  Ready;
  Writeln('ready');
end;

procedure TBox.KeepSelfMayBeNil;
begin
  Own;
  Writeln('own');
end;

procedure TBox.KeepNilBehind;
begin
  Behind;
  Writeln('behind');
end;

procedure FixPlainFunction(AValue: Integer);
begin
  IsBig(AValue);
  Writeln('plain');
end;

procedure KeepDivision(AValue: Integer);
begin
  Half(AValue);
  Writeln('division');
end;

{$R+}
procedure KeepIndex(AIndex: Integer);
begin
  Item([1, 2], AIndex);
  Writeln('index');
end;
{$R-}

procedure KeepNilObject(B: TBox);
begin
  B.Value;
  Writeln('nil');
end;

procedure KeepArgumentRaises(AValue: Integer);
begin
  Same(5 div AValue);
  Writeln('argument');
end;

procedure KeepArgumentNilField(B: TBox);
begin
  Same(B.FValue);
  Writeln('field argument');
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
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    Try1('own', procedure begin B.KeepSelfMayBeNil; end);
    Try1('own of nil', procedure begin TBox(nil).KeepSelfMayBeNil; end);
    Try1('behind', procedure begin B.KeepNilBehind; end);
    KeepBodyWithACondition;
    KeepSecondBodyInAnotherBuild;
    Try1('plain', procedure begin FixPlainFunction(4); end);
    Try1('div', procedure begin KeepDivision(0); end);
    Try1('index', procedure begin KeepIndex(9); end);
    Try1('nil', procedure begin KeepNilObject(nil); end);
    Try1('arg', procedure begin KeepArgumentRaises(0); end);
    Try1('arg field', procedure begin KeepArgumentNilField(nil); end);
  finally
    B.Free;
  end;
end;

end.