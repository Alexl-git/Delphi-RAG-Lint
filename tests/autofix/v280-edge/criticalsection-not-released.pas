unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.SyncObjs;

type
  TOpenLock = class(TCriticalSection)
  end;
  TNode = class
    Value: Integer;
  end;
  TShort = 0..9;
  TCounter = class
  private
    FLock : TCriticalSection;
    FOther: TCriticalSection;
    FCount: Integer;
    FReady: Boolean;
    FNode : TNode;
    FShort: TShort;
    procedure SetCount(AValue: Integer);
  public
    property Count: Integer read FCount write SetCount;
    procedure FixPlainStore(AValue: Integer);
    procedure FixConditionalStore(AValue: Integer);
    procedure KeepArithmeticMayOverflow(AValue: Integer);
    procedure KeepDivision(AValue: Integer);
    procedure KeepNilObject;
    procedure KeepSetterRaises(AValue: Integer);
    procedure KeepCall;
    procedure KeepIndex(const A: TArray<Integer>; AIndex: Integer);
    procedure KeepRangeCheck(AValue: Integer);
    procedure KeepExit(AValue: Integer);
    procedure KeepOtherLockLeftFirst(AValue: Integer);
  end;

procedure TCounter.SetCount(AValue: Integer);
begin
  if AValue < 0 then raise Exception.Create('negative');
  FCount:= AValue;
end;

procedure TCounter.FixPlainStore(AValue: Integer);
begin
  FLock.Enter;
  FCount:= AValue;
  FReady:= True;
  FLock.Leave;
end;

procedure TCounter.FixConditionalStore(AValue: Integer);
begin
  FLock.Enter;
  if AValue > 3 then
    FCount:= AValue
  else
    FReady:= AValue = 1;
  FLock.Leave;
end;

{$Q+}
procedure TCounter.KeepArithmeticMayOverflow(AValue: Integer);
begin
  FLock.Enter;
  FCount:= AValue + AValue;
  FLock.Leave;
end;
{$Q-}

procedure TCounter.KeepDivision(AValue: Integer);
begin
  FLock.Enter;
  FCount:= 10 div AValue;
  FLock.Leave;
end;

procedure TCounter.KeepNilObject;
begin
  FLock.Enter;
  FCount:= FNode.Value;
  FLock.Leave;
end;

procedure TCounter.KeepSetterRaises(AValue: Integer);
begin
  FLock.Enter;
  Count:= AValue;
  FLock.Leave;
end;

procedure TCounter.KeepCall;
begin
  FLock.Enter;
  FCount:= StrToInt('x');
  FLock.Leave;
end;

{$R+}
procedure TCounter.KeepIndex(const A: TArray<Integer>; AIndex: Integer);
begin
  FLock.Enter;
  FCount:= A[AIndex];
  FLock.Leave;
end;

procedure TCounter.KeepRangeCheck(AValue: Integer);
begin
  FLock.Enter;
  FShort:= AValue;
  FLock.Leave;
end;
{$R-}

procedure TCounter.KeepExit(AValue: Integer);
begin
  FLock.Enter;
  if AValue = 0 then Exit;
  FCount:= AValue;
  FLock.Leave;
end;

procedure TCounter.KeepOtherLockLeftFirst(AValue: Integer);
begin
  FLock.Enter;
  FReady:= False;
  FOther.Leave;
  FCount:= 10 div AValue;
  FLock.Leave;
end;

{ is the lock free again? then another thread could take it; here: how often this thread holds it }
function Held(C: TCounter): Integer;
begin
  Result:= TOpenLock(C.FLock).FSection.RecursionCount;
  while TOpenLock(C.FLock).FSection.RecursionCount > 0 do C.FLock.Leave;
end;

procedure Try1(C: TCounter; const AName: string; const AProc: TProc);
var
  Msg: string;
begin
  Msg:= 'ok';
  try
    AProc();
  except
    on E: Exception do Msg:= E.ClassName;
  end;
  Writeln(AName, ' ', Msg, ' held=', Held(C), ' count=', C.FCount, ' ready=', C.FReady);
end;

procedure Run;
var
  C: TCounter;
begin
  C:= TCounter.Create;
  C.FLock:= TCriticalSection.Create;
  C.FOther:= TCriticalSection.Create;
  try
    Try1(C, 'plain', procedure begin C.FixPlainStore(5); end);
    Try1(C, 'cond', procedure begin C.FixConditionalStore(4); C.FixConditionalStore(1); end);
    Try1(C, 'overflow', procedure begin C.KeepArithmeticMayOverflow(MaxInt); end);
    Try1(C, 'div', procedure begin C.KeepDivision(0); end);
    Try1(C, 'nil', procedure begin C.KeepNilObject; end);
    Try1(C, 'setter', procedure begin C.KeepSetterRaises(-1); end);
    Try1(C, 'call', procedure begin C.KeepCall; end);
    Try1(C, 'index', procedure begin C.KeepIndex([1], 7); end);
    Try1(C, 'range', procedure begin C.KeepRangeCheck(77); end);
    Try1(C, 'exit', procedure begin C.KeepExit(0); end);
    C.FOther.Enter;
    Try1(C, 'other', procedure begin C.KeepOtherLockLeftFirst(0); end);
  finally
    C.FOther.Free;
    C.FLock.Free;
    C.Free;
  end;
end;

end.