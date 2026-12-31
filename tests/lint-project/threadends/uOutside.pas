unit uOutside;

{ A wait without a limit for a thread that itself waits without a limit for another program. TWatch is a shortened copy of the watcher of this
  engine. }

interface

uses
  System.Classes, Winapi.Windows;

type
  TWatcher = class(TThread)
  protected
    procedure Execute; override;
  end;

  TWatch = class
  private
    FWatcher: TWatcher;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  { gives the other program five seconds }
  TPatient = class(TThread)
  protected
    procedure Execute; override;
  end;

  { its owner ends the other program }
  TEnding = class(TThread)
  private
    FInfo: TProcessInformation;
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  end;

  TOwner = class
  private
    FPatient: TPatient;
    FEnding: TEnding;
  public
    constructor Create;
    destructor Destroy; override;
  end;

procedure RunBeside;

implementation

uses
  System.SysUtils;

const
  FIVE_SECONDS = 5000;

procedure TWatcher.Execute;
var
  Startup: TStartupInfo;
  Info: TProcessInformation;
begin
  Startup:= Default(TStartupInfo);
  if not CreateProcess(nil, GetCommandLine, nil, nil, False, 0, nil, nil, Startup, Info) then Exit;
  WaitForSingleObject(Info.hProcess, INFINITE);
  CloseHandle(Info.hProcess);
end;

constructor TWatch.Create;
begin
  inherited Create;
  FWatcher:= TWatcher.Create(False); // HIT
end;

destructor TWatch.Destroy;
begin
  FWatcher.Free;
  inherited Destroy;
end;

procedure TPatient.Execute;
var
  Startup: TStartupInfo;
  Patient: TProcessInformation;
begin
  Startup:= Default(TStartupInfo);
  if CreateProcess(nil, GetCommandLine, nil, nil, False, 0, nil, nil, Startup, Patient) then WaitForSingleObject(Patient.hProcess, FIVE_SECONDS);
end;

procedure TEnding.Execute;
var
  Startup: TStartupInfo;
begin
  Startup:= Default(TStartupInfo);
  if CreateProcess(nil, GetCommandLine, nil, nil, False, 0, nil, nil, Startup, FInfo) then WaitForSingleObject(FInfo.hProcess, INFINITE);
end;

procedure TEnding.TerminatedSet;
begin
  TerminateProcess(FInfo.hProcess, 1);
end;

constructor TOwner.Create;
begin
  inherited Create;
  FPatient:= TPatient.Create(False);
  FEnding:= TEnding.Create(False);
end;

destructor TOwner.Destroy;
begin
  FPatient.Free;
  FEnding.Free;
  inherited Destroy;
end;

{ the caller wants the answer: this is no end of a program }
procedure RunBeside;
var
  Thread: TWatcher;
begin
  Thread:= TWatcher.Create(False);
  Thread.WaitFor;
  Thread.Free;
end;

end.