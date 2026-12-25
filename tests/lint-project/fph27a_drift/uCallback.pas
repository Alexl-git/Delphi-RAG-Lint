unit uCallback;

interface

uses
  System.SysUtils;

type
  ESetup = class(Exception);
  TScript = procedure(ANumber: Integer);

  TJob = class
  private
    FOnRun: TScript;
  public
    /// <summary>Runs the script.</summary>
    /// <exception cref="ESetup">The script could not start.</exception>
    procedure Passed;
    /// <summary>Keeps the script for later.</summary> // HIT
    /// <exception cref="ESetup">Never here: the script is only stored.</exception>
    procedure Stored;
    /// <summary>Hands the script to a routine that does not run it.</summary> // HIT
    /// <exception cref="ESetup">Never here either.</exception>
    procedure Kept;
    /// <summary>Runs another script.</summary> // HIT
    /// <exception cref="ESetup">The other script raises nothing.</exception>
    procedure Harmless;
    property OnRun: TScript read FOnRun write FOnRun;
  end;

implementation

procedure RunScript(ACount: Integer; const AScript: TScript);
begin
  AScript(ACount);
end;

procedure KeepScript(ACount: Integer; const AScript: TScript);
begin
  if Assigned(AScript) and (ACount > 0) then
    Writeln(ACount);
end;

procedure Start(ANumber: Integer);
begin
  if ANumber < 0 then
    raise ESetup.Create('no start');
end;

procedure Script(ANumber: Integer);
begin
  Start(ANumber);
end;

procedure Quiet(ANumber: Integer);
begin
  Writeln(ANumber);
end;

procedure TJob.Passed;
begin
  RunScript(1,
    Script);
end;

procedure TJob.Stored;
begin
  RunScript(1, Quiet);
  FOnRun:= Script;
end;

procedure TJob.Kept;
begin
  KeepScript(1, Script);
end;

procedure TJob.Harmless;
begin
  RunScript(1, Quiet);
end;

end.
