unit DLT.JobAtoms;

/// <summary>A global atom table of its own for the processes of a job.</summary>
/// <remarks>The runner uses it once per shard. Every VCL program registers three names in the global atom table of its window station (16,384 entries) and removes them when it ends by itself.
/// A killed one leaves them there until the owner signs out; a full table lets no VCL program start. The tester is a VCL program, twice per shard. With
/// the limit GLOBALATOMS Windows gives the processes of the job an empty table that goes away with the job, however they end; jobs below it share that
/// table. Windows refuses a second job with the limit below the first one (ERROR_NOT_SUPPORTED), and the program is then in no job at all: do not set
/// the limit on a job of a test.</remarks>

interface

uses
  Winapi.Windows;

type
  /// <summary>The atom limit of a job.</summary>
  TDLJobAtoms = class
  public
    /// <summary>Puts a suspended process into a job with a table of its own, or without one when this process is below such a job already.</summary>
    /// <param name="pJob">The new job, still empty. When its limit is refused it is closed and replaced by one with the same extended limits: Windows
    /// refuses a job that ever had the atom limit, also after it was taken away.</param>
    /// <param name="pProcess">The process, created suspended.</param>
    /// <returns>False when Windows refused both; GetLastError says why.</returns>
    class function Assign(var pJob: THandle; pProcess: THandle): Boolean; static;
    /// <summary>Entries in use in the table this process sees.</summary>
    /// <returns>The count; at most 16,384.</returns>
    class function Used: Integer; static;
  end;

implementation

uses
  System.SysUtils;

const
  JOB_INFO_UI_LIMITS = 4; // JobObjectBasicUIRestrictions
  JOB_INFO_EXTENDED_LIMIT = 9; // JobObjectExtendedLimitInformation
  UI_LIMIT_GLOBAL_ATOMS = $20; // JOB_OBJECT_UILIMIT_GLOBALATOMS
  FIRST_ATOM = $C000; // string atoms are $C000..$FFFF
  LAST_ATOM = $FFFF;
  NAME_CHARS = 256;

function SetInformationJobObject(pJob: THandle; pInfoClass: Integer; pInfo: Pointer; pInfoLength: DWORD): BOOL; stdcall; external kernel32;
function QueryInformationJobObject(pJob: THandle; pInfoClass: Integer; pInfo: Pointer; pInfoLength: DWORD; pReturned: PDWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(pJob, pProcess: THandle): BOOL; stdcall; external kernel32;

class function TDLJobAtoms.Assign(var pJob: THandle; pProcess: THandle): Boolean;
var
  Extended: TJobObjectExtendedLimitInformation;
begin
  var Flags: DWORD:= UI_LIMIT_GLOBAL_ATOMS;
  if SetInformationJobObject(pJob, JOB_INFO_UI_LIMITS, @Flags, SizeOf(Flags)) and AssignProcessToJobObject(pJob, pProcess) then Exit(True);
  if not QueryInformationJobObject(pJob, JOB_INFO_EXTENDED_LIMIT, @Extended, SizeOf(Extended), nil) then Exit(False);
  var Plain: THandle:= CreateJobObject(nil, nil);
  if Plain = 0 then Exit(False);
  CloseHandle(pJob);
  pJob:= Plain;
  Result:= SetInformationJobObject(pJob, JOB_INFO_EXTENDED_LIMIT, @Extended, SizeOf(Extended)) and AssignProcessToJobObject(pJob, pProcess);
end;

class function TDLJobAtoms.Used: Integer;
var
  Name: array[0..NAME_CHARS - 1] of Char;
begin
  Result:= 0;
  for var A: Integer:= FIRST_ATOM to LAST_ATOM do
    if GlobalGetAtomName(ATOM(A), Name, NAME_CHARS) > 0 then Inc(Result);
end;

end.
