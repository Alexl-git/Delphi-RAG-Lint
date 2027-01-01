unit DRagLint.CLI.MemoryWatch;

/// <summary>2.16: a command that ran out of memory never ends with an exit code that means an answer.</summary>
/// <remarks>Many places catch every exception of one file, one row or one rule and go on. For a lack of memory that is wrong: the answer is
/// short, and nothing says so (`query find --decl-contains` of a 32-bit engine printed 24 of 294 KB with exit code 0). So the raise itself is
/// noted here, whoever catches it.</remarks>

interface

/// <summary>Starts to note every lack of memory: of the program, of SQLite, and a thread that Windows has no room for.</summary>
/// <remarks>Forgets what an earlier run noted. The hook stays for the life of the process, so a lack of memory behind EndMemoryWatch is noted too.</remarks>
procedure BeginMemoryWatch;

/// <summary>Notes that memory ran out in a process of this run.</summary>
procedure NoteLackOfMemory;

/// <summary>Whether memory ran out since BeginMemoryWatch, on any thread.</summary>
/// <returns>True also when the exception was caught.</returns>
function MemoryRanOut: Boolean;

/// <summary>When memory ran out: says so on stderr, and what helps, and forgets it.</summary>
/// <param name="pCode">The exit code of the command.</param>
/// <returns>pCode, or 3 when memory ran out.</returns>
/// <remarks>Can be called again. The text names the 64-bit engine when this is the 32-bit one.</remarks>
function EndMemoryWatch(pCode: Integer): Integer;

/// <summary>The memory that new work can still use.</summary>
/// <returns>Megabytes: the free memory, or what the page file still backs when that is less; 0 when Windows does not say.</returns>
/// <remarks>The environment variable DRAGLINT_TEST_AVAIL_PHYS_MB replaces the measured value, for tests.</remarks>
function FreeMemoryMB: Int64;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Math,
  FireDAC.Stan.Error;

type
  TRaiseHook = procedure(pRecord: PExceptionRecord);

const
  TEST_FREE_ENV       = 'DRAGLINT_TEST_AVAIL_PHYS_MB'; { test seam: the free memory }
  BYTES_PER_MB        = 1024 * 1024;
  EXIT_NO_MEMORY      = 3;    { as every other FATAL }
  SQLITE_NOMEM        = 7;
  SQLITE_IOERR_NOMEM  = 3082; { a read that found no memory }
  TEXT_NO_MEMORY      = 'FATAL: out of memory -- the answer of this command is not complete. ';
  {$IFDEF CPU32BITS}
  TEXT_WHAT_HELPS     = 'This is the 32-bit engine, a process of it has 4 GB of addresses at most. ' +
    'Use the 64-bit engine: drag-lint.exe of the win64 package.';
  {$ELSE}
  TEXT_WHAT_HELPS     = 'Close other programs, or use a smaller --jobs / --workers.';
  {$ENDIF}

var
  GWatching : Boolean;
  GRanOut   : Boolean;
  GPriorHook: TRaiseHook;

function IsLackOfMemory(pError: TObject): Boolean;
begin
  if pError is EOutOfMemory then Exit(True);
  if pError is EThread then Exit(EThread(pError).Message.Contains(SysErrorMessage(ERROR_NOT_ENOUGH_MEMORY)));
  if pError is EFDDBEngineException then
    for var I: Integer:= 0 to EFDDBEngineException(pError).ErrorCount - 1 do
    begin
      var Code: Integer:= EFDDBEngineException(pError)[I].ErrorCode;
      if (Code = SQLITE_NOMEM) or (Code = SQLITE_IOERR_NOMEM) then Exit(True);
    end;
  Result:= False;
end;

{ Called at every raise, before any handler. }
procedure NoteRaise(pRecord: PExceptionRecord);
begin
  if not GRanOut and IsLackOfMemory(TObject(pRecord.ExceptObject)) then GRanOut:= True;
  if Assigned(GPriorHook) then GPriorHook(pRecord);
end;

procedure BeginMemoryWatch;
begin
  GRanOut:= False;
  if GWatching then Exit;
  @GPriorHook:= RaiseExceptObjProc;
  RaiseExceptObjProc:= @NoteRaise;
  GWatching:= True;
end;

procedure NoteLackOfMemory;
begin
  GRanOut:= True;
end;

function MemoryRanOut: Boolean;
begin
  Result:= GRanOut;
end;

function EndMemoryWatch(pCode: Integer): Integer;
begin
  Result:= pCode;
  if not GRanOut then Exit;
  GRanOut:= False;
  Writeln(ErrOutput, TEXT_NO_MEMORY + TEXT_WHAT_HELPS);
  Result:= EXIT_NO_MEMORY;
end;

function FreeMemoryMB: Int64;
begin
  Result:= StrToInt64Def(System.SysUtils.GetEnvironmentVariable(TEST_FREE_ENV), -1);
  if Result >= 0 then Exit;
  var Status: TMemoryStatusEx:= Default(TMemoryStatusEx);
  Status.dwLength:= SizeOf(Status);
  if not GlobalMemoryStatusEx(Status) then Exit(0);
  Result:= Min(Int64(Status.ullAvailPhys), Int64(Status.ullAvailPageFile)) div BYTES_PER_MB;
end;

end.
