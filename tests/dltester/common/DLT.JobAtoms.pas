unit DLT.JobAtoms;

/// <summary>A global atom table of its own for a process that may be killed.</summary>
/// <remarks>Every VCL program registers three names in the global atom table of its window station (16,384 entries) and removes them when it ends by itself.
/// A killed one leaves them there until the owner signs out; a full table lets no VCL program start. A job with the limit GLOBALATOMS gives a process an
/// empty table that goes away with it, however it ends. The driver uses it for a tester with --own-station: that process only starts the tester that
/// works, and waits, on the desktop of the owner. The working tester must not have one: the GUI driver finds forms by named window properties, and
/// Windows looks such a name up in the table of the process that asks. What the process starts leaves the job (SILENT_BREAKAWAY_OK), because the sandbox
/// of Chromium (Edge, WebView2) needs jobs with limits of its own; Windows refuses them below this one, and the browser then never ends.</remarks>

interface

uses
  Winapi.Windows;

type
  /// <summary>The job that gives a process its own table.</summary>
  TDLJobAtoms = class
  public
    /// <summary>Gives a process its own table. To be called while it is suspended and after it was put into the job that ends it.</summary>
    /// <param name="pProcess">The process.</param>
    /// <returns>False when Windows refused, as below another job with such a limit; the process is as it was.</returns>
    class function OwnTable(pProcess: THandle): Boolean; static;
    /// <summary>Entries in use in the table this process sees.</summary>
    /// <returns>The count; at most 16,384.</returns>
    class function Used: Integer; static;
  end;

implementation

const
  JOB_INFO_UI_LIMITS = 4; // JobObjectBasicUIRestrictions
  JOB_INFO_EXTENDED_LIMIT = 9; // JobObjectExtendedLimitInformation
  LIMIT_SILENT_BREAKAWAY_OK = $1000; // JOB_OBJECT_LIMIT_SILENT_BREAKAWAY_OK
  UI_LIMIT_GLOBAL_ATOMS = $20; // JOB_OBJECT_UILIMIT_GLOBALATOMS
  FIRST_ATOM = $C000; // string atoms are $C000..$FFFF
  LAST_ATOM = $FFFF;
  NAME_CHARS = 256;

function SetInformationJobObject(pJob: THandle; pInfoClass: Integer; pInfo: Pointer; pInfoLength: DWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(pJob, pProcess: THandle): BOOL; stdcall; external kernel32;

class function TDLJobAtoms.OwnTable(pProcess: THandle): Boolean;
begin
  var Job: THandle:= CreateJobObject(nil, nil);
  if Job = 0 then Exit(False);
  try
    var Limit: TJobObjectExtendedLimitInformation:= Default(TJobObjectExtendedLimitInformation);
    Limit.BasicLimitInformation.LimitFlags:= LIMIT_SILENT_BREAKAWAY_OK;
    var Flags: DWORD:= UI_LIMIT_GLOBAL_ATOMS;
    Result:= SetInformationJobObject(Job, JOB_INFO_EXTENDED_LIMIT, @Limit, SizeOf(Limit)) and SetInformationJobObject(Job, JOB_INFO_UI_LIMITS, @Flags, SizeOf(Flags))
      and AssignProcessToJobObject(Job, pProcess);
  finally
    CloseHandle(Job); // the job lives as long as the process in it
  end;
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
