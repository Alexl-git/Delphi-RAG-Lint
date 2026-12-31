unit uFlags;

{ 2.16: a thread that says by a Boolean that it is done, and somebody who waits for that Boolean. }

interface

uses
  System.Classes;

type
  TCopier = class(TThread)
  strict private
    FDone: Boolean;
    FHasBegun: Boolean;
  protected
    procedure Execute; override;
  public
    property Done: Boolean read FDone;
    property HasBegun: Boolean read FHasBegun;
  end;

  TOther = class(TThread)
  strict private
    FHasBegun: Boolean;
  protected
    procedure Execute; override;
  public
    property HasBegun: Boolean read FHasBegun;
  end;
procedure FlagOfARoutine;
procedure FlagWithATimeLimit;
procedure FlagAtTheBegin;
procedure FlagWithTheWrongValue;
procedure FlagOfAnObject;
procedure BeginOfAnObject;
procedure FinishedOfAnObject;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  Busy, InTime, Begun, Wrong: Boolean;

procedure Work;
begin
  Sleep(10);
end;

procedure TCopier.Execute;
begin
  FHasBegun := True;
  Work;
  FDone := True;
end;

procedure TOther.Execute;
begin
  FHasBegun := True;
  Work;
end;

function PumpBusy(pData: Pointer): Integer;
begin
  Result := 0;
  try
    Work;
  finally
    Busy := False;
  end;
end;

function PumpInTime(pData: Pointer): Integer;
begin
  Work;
  InTime := False;
  Result := 0;
end;

function PumpBegun(pData: Pointer): Integer;
begin
  Begun := True;
  Work;
  Result := 0;
end;

function PumpWrong(pData: Pointer): Integer;
begin
  Wrong := True;
  while Wrong do Work;
  Wrong := False;
  Result := 0;
end;

procedure FlagOfARoutine;
var
  Id: TThreadID;
begin
  Busy := True;
  CloseHandle(BeginThread(nil, 0, PumpBusy, nil, 0, Id));
  while Busy do Sleep(1);
end;

procedure FlagWithATimeLimit;
var
  Id: TThreadID;
begin
  InTime := True;
  CloseHandle(BeginThread(nil, 0, PumpInTime, nil, 0, Id)); // HIT
  var Rounds: Integer := 0;
  while InTime and (Rounds < 100) do
  begin
    Sleep(1);
    Inc(Rounds);
  end;
end;

procedure FlagAtTheBegin;
var
  Id: TThreadID;
begin
  CloseHandle(BeginThread(nil, 0, PumpBegun, nil, 0, Id)); // HIT
  while not Begun do Sleep(1);
end;

procedure FlagWithTheWrongValue;
var
  Id: TThreadID;
begin
  CloseHandle(BeginThread(nil, 0, PumpWrong, nil, 0, Id)); // HIT
  while not Wrong do Sleep(1);
end;

procedure FlagOfAnObject;
begin
  var Copier: TCopier := TCopier.Create(False);
  repeat
    Sleep(1);
  until Copier.Done;
end;

procedure BeginOfAnObject;
begin
  var Starter: TOther := TOther.Create(False); // HIT
  while not Starter.HasBegun do Sleep(1);
end;

procedure FinishedOfAnObject;
begin
  var Last: TOther := TOther.Create(False);
  while not Last.Finished do Sleep(1);
end;

type
  { a form that stays open while its thread runs }
  TKeeper = class
  private
    FRuns: Boolean;
    FEnded: Boolean;
    FAsked: Boolean;
    FReset: Boolean;
    FLoaded: Boolean;
  public
    procedure Harvest;
    procedure HarvestToo;
    procedure Ask;
    procedure ResetTooEarly;
    procedure Load;
    procedure Download;
    procedure CloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure CloseQueryToo(Sender: TObject; var CanClose: Boolean);
  end;

procedure TKeeper.CloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FRuns;
  if FAsked then Writeln('still running');
end;

procedure TKeeper.CloseQueryToo(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FEnded;
  if FReset then CanClose := False;
end;

procedure TKeeper.Harvest;
begin
  FRuns := True;
  TThread.CreateAnonymousThread(procedure
    begin
      Work;
      TThread.Queue(nil, procedure begin FRuns := False; end);
    end).Start;
end;

procedure TKeeper.HarvestToo;
begin
  FEnded := False;
  TThread.CreateAnonymousThread(procedure
    begin
      Work;
      TThread.Queue(nil, procedure begin FEnded := True; end);
    end).Start;
end;

procedure TKeeper.Ask;
begin
  FAsked := True;
  TThread.CreateAnonymousThread(procedure // HIT
    begin
      Work;
      TThread.Queue(nil, procedure begin FAsked := False; end);
    end).Start;
end;

procedure TKeeper.ResetTooEarly;
begin
  FReset := True;
  TThread.CreateAnonymousThread(procedure // HIT
    begin
      Work;
    end).Start;
  FReset := False;
end;

var
  Loaded: Boolean;

procedure LoadAll;
begin
  Work;
  Loaded := True;
end;

procedure TKeeper.Load;
begin
  Work;
  FLoaded := True;
end;

procedure TKeeper.Download;
begin
  TThread.CreateAnonymousThread(procedure begin Load; end).Start;
  while not FLoaded do Sleep(1);
end;

procedure FlagOfACalledRoutine;
begin
  Loaded := False;
  TThread.CreateAnonymousThread(procedure begin LoadAll; end).Start;
  while not Loaded do Sleep(1);
end;

procedure FlagOfACallAmongOthers;
begin
  TThread.CreateAnonymousThread(procedure begin LoadAll; Work; end).Start; // HIT
  while not Loaded do Sleep(1);
end;

end.