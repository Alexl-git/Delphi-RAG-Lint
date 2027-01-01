unit uReader;

{ 2.18, thread-not-waited-for: the thread runs a method of another object, which sets a flag at its end, and a loop waits for it. }

interface

uses
  System.Classes,
  System.SyncObjs;

type
  TConverter = class
  private
    FDone : Boolean;
    FBegun: Boolean;
    FCount: Integer;
    FReady: TEvent;
  public
    procedure Convert;
    procedure Begin_;
    procedure Open;
    procedure OpenBegun;
    procedure Close;
    procedure CloseBegun;
  end;

  TConvertThread = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  TBeginThread = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

implementation

uses
  System.SysUtils;

var
  GConverter: TConverter;

procedure TConverter.Convert;
begin
  if FCount < 0 then
  begin
    FDone:= True;
    Exit;
  end;
  Inc(FCount);
  Sleep(FCount);
  FDone:= True;
  FReady.SetEvent;
end;

{ the flag says only that the work has begun }
procedure TConverter.Begin_;
begin
  FBegun:= True;
  Sleep(FCount);
end;

procedure TConverter.Open;
begin
  FDone:= False;
  GConverter:= Self;
  TConvertThread.Create;
end;

procedure TConverter.OpenBegun;
begin
  FBegun:= False;
  GConverter:= Self;
  TBeginThread.Create; // HIT thread-not-waited-for
end;

procedure TConverter.Close;
begin
  while not FDone do Sleep(1);
end;

procedure TConverter.CloseBegun;
begin
  while not FBegun do Sleep(1);
end;

constructor TConvertThread.Create;
begin
  FreeOnTerminate:= True;
  inherited Create(False);
end;

procedure TConvertThread.Execute;
begin
  NameThreadForDebugging('convert');
  if GConverter <> nil then
    GConverter.Convert;
end;

constructor TBeginThread.Create;
begin
  FreeOnTerminate:= True;
  inherited Create(False);
end;

procedure TBeginThread.Execute;
begin
  NameThreadForDebugging('begin');
  if GConverter <> nil then
    GConverter.Begin_;
end;

end.