unit uPair;

{ begin-end-pair-not-in-finally: Lock is a property that hands out the critical section. The begin is Enter. }

interface

uses
  System.SyncObjs;

type
  TGuardedList = class
  private
    FLock: TCriticalSection;
  public
    procedure Work;
    procedure Enter;
    procedure Leave;
    procedure Lock;
    procedure Unlock;
    property Section: TCriticalSection read FLock;
  end;

  TThreadInfos = class
  private
    FLock: TCriticalSection;
  public
    procedure Work;
    property Lock: TCriticalSection read FLock;
  end;

procedure ReadAll(AInfos: TThreadInfos);
procedure ReadOne;
procedure Forgotten(AInfos: TThreadInfos);
procedure NoFinally;
procedure Declare;

implementation

procedure TGuardedList.Work; begin end;
procedure TGuardedList.Enter; begin FLock.Enter; end;
procedure TGuardedList.Leave; begin FLock.Leave; end;
procedure TGuardedList.Lock; begin FLock.Enter; end;
procedure TGuardedList.Unlock; begin FLock.Leave; end;
procedure TThreadInfos.Work; begin end;

procedure ReadAll(AInfos: TThreadInfos);
begin
  AInfos.Lock.Enter; // OK begin-end-pair-not-in-finally
  try
    AInfos.Work;
  finally
    AInfos.Lock.Leave;
  end;
end;

procedure ReadOne;
var
  Infos: TThreadInfos;
begin
  Infos := TThreadInfos.Create;
  try
    Infos.Lock.Acquire; // OK begin-end-pair-not-in-finally
    try
      Infos.Work;
    finally
      Infos.Lock.Release; // OK begin-end-pair-not-in-finally
    end;
  finally
    Infos.Free;
  end;
end;

procedure Forgotten(AInfos: TThreadInfos);
begin
  AInfos.Lock.Enter; // HIT begin-end-pair-not-in-finally
  AInfos.Work;
  AInfos.Lock.Leave;
end;

procedure NoFinally;
var
  List: TGuardedList;
begin
  List := TGuardedList.Create;
  try
    List.Lock; // HIT begin-end-pair-not-in-finally
    List.Work;
    List.Unlock;
  finally
    List.Free;
  end;
end;

procedure RegisterMethod(AMethod: Pointer; const AName: string);
begin
  Writeln(AName, AMethod = nil);
end;

procedure Declare;
begin
  RegisterMethod(@TGuardedList.Enter, 'Enter'); // OK begin-end-pair-not-in-finally
  RegisterMethod(@TGuardedList.Work, 'Work');
end;

end.
