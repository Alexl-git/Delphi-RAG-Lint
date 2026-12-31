unit uObjects;

{ Threads that are objects: of a class of this unit, of another unit, and anonymous ones. }

interface

uses
  System.Classes, System.Generics.Collections;

type
  TOwn = class(TThread)
  protected
    procedure Execute; override;
  end;

  { frees itself and counts itself out }
  TCounted = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  { gives itself to a list, which somebody else may wait for }
  TListed = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  { no thread, only called so }
  TThreadName = class
  end;

  TKeeper = class
  private
    FFreed: TOwn;
    FLeft: TOwn;
    FTimed: TOwn;
    FAsked: TOwn;
  public
    constructor Create;
    destructor Destroy; override;
  end;

procedure Loose;
procedure LooseWithin;
procedure Anonymous;
procedure AnonymousKept;
procedure AnonymousWaited;
procedure Fine;
procedure FreedWithin;
procedure WaitForTheCounted;
function Handed: TThread;

implementation

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs, uWorker;

var
  GCount: Integer;
  GList: TList<TThread>;
  GWithin: TOwn;
  GStopped: TOwn;

procedure TOwn.Execute;
begin
end;

constructor TCounted.Create;
begin
  inherited Create(False);
  FreeOnTerminate:= True;
  TInterlocked.Increment(GCount);
end;

destructor TCounted.Destroy;
begin
  inherited Destroy;
  TInterlocked.Decrement(GCount);
end;

procedure TCounted.Execute;
begin
end;

constructor TListed.Create;
begin
  inherited Create(False);
  FreeOnTerminate:= True;
  GList.Add(Self);
end;

procedure TListed.Execute;
begin
end;

procedure Loose;
var
  Thread: TOwn;
  Other: TWorker;
begin
  TOwn.Create(False); // HIT
  TWorker.Create; // HIT
  TWorkerChild.Create; // HIT
  uWorker.TPlainWorker.Create(False); // HIT
  Thread:= TOwn.Create(True); // HIT
  Thread.FreeOnTerminate:= True;
  Thread.Start;
  Other:= TWorker.Create; // HIT
  Other.Priority:= tpLower;
  TThreadName.Create;
end;

procedure LooseWithin;
begin
  with TOwn.Create(True) do // HIT
  begin
    FreeOnTerminate:= True;
    Start;
  end;
end;

procedure Anonymous;
begin
  TThread.CreateAnonymousThread( // HIT
    procedure
    begin
      Writeln('at work');
    end).Start;
end;

procedure AnonymousKept;
var
  Thread: TThread;
begin
  Thread:= TThread.CreateAnonymousThread(procedure begin Writeln('at work'); end); // HIT
  Thread.Priority:= tpLower;
  Thread.Start;
end;

procedure AnonymousWaited;
var
  Thread: TThread;
begin
  Thread:= TThread.CreateAnonymousThread(procedure begin Writeln('at work'); end);
  Thread.FreeOnTerminate:= False;
  Thread.Start;
  Thread.WaitFor;
  Thread.Free;
end;

procedure Fine;
var
  Thread: TOwn;
begin
  Thread:= TOwn.Create(False);
  try
    Writeln('at work');
  finally
    Thread.Free;
  end;
  GList.Add(TOwn.Create(False));
  TCounted.Create;
  TListed.Create;
end;

procedure FreedWithin;
begin
  GWithin:= TOwn.Create(False);
  with GWithin do
  begin
    Terminate;
    Free;
  end;
  GStopped:= TOwn.Create(False); // HIT
  with GStopped do Terminate;
end;

procedure WaitForTheCounted;
begin
  while TInterlocked.CompareExchange(GCount, 0, 0) > 0 do Sleep(1);
end;

function Handed: TThread;
begin
  Result:= TOwn.Create(True);
end;

constructor TKeeper.Create;
begin
  FFreed:= TOwn.Create(False);
  FLeft:= TOwn.Create(False); // HIT
  FTimed:= TOwn.Create(False); // HIT
  FAsked:= TOwn.Create(False);
end;

destructor TKeeper.Destroy;
begin
  FreeAndNil(FFreed);
  FLeft.Terminate;
  if WaitForSingleObject(FTimed.Handle, 1000) = WAIT_OBJECT_0 then FTimed.Free;
  if WaitForSingleObject(FAsked.Handle, 1000) = WAIT_TIMEOUT then Writeln('takes long');
  FAsked.Free;
  inherited Destroy;
end;

end.
