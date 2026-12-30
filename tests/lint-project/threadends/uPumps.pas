unit uPumps;

{ Taken from DRagLint.LSP.Proxy (2.14), shortened: the two pumps of the proxy free themselves, and nobody waits for them. }

interface

function RunProxy(pChild, pToChild, pErrors: THandle): Cardinal;

implementation

uses
  Winapi.Windows, System.Classes, System.SysUtils;

const
  CHILD_REAP_TIMEOUT_MS = 5000;

type
  TPumpThread = class(TThread)
  private
    FSource: THandle;
    FTarget: THandle;
  protected
    procedure Execute; override;
  public
    constructor Create(pSource, pTarget: THandle);
  end;

constructor TPumpThread.Create(pSource, pTarget: THandle);
begin
  FSource:= pSource;
  FTarget:= pTarget;
  FreeOnTerminate:= True;
  inherited Create(False);
end;

procedure TPumpThread.Execute;
var
  Buffer: TBytes;
  Count: DWORD;
begin
  SetLength(Buffer, 4096);
  while ReadFile(FSource, Buffer[0], Length(Buffer), Count, nil) and (Count > 0) do FileWrite(FTarget, Buffer[0], Count);
end;

function RunProxy(pChild, pToChild, pErrors: THandle): Cardinal;
begin
  TPumpThread.Create(GetStdHandle(STD_INPUT_HANDLE), pToChild); // HIT
  TPumpThread.Create(pErrors, GetStdHandle(STD_ERROR_HANDLE)); // HIT
  WaitForSingleObject(pChild, CHILD_REAP_TIMEOUT_MS);
  Result:= 0;
  if not GetExitCodeProcess(pChild, Result) then Result:= 0;
end;

end.
