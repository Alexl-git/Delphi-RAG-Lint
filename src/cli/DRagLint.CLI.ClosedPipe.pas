unit DRagLint.CLI.ClosedPipe;

/// <summary>What a run does when the reader of its stdout stops early, as in `drag-lint schema | select -First 5`: one plain sentence on stderr, exit
/// code 3.</summary>
/// <remarks>The write that fails raises TClosedPipe (DRagLint.Core.OutputEncoding), which no verb catches.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>The exit code of a run whose answer was cut off. Owner ruling of 2026-10-30: never 0, or `lint X.pas | head` with findings would read as
  /// clean under pipefail and in CI.</summary>
  EXIT_CLOSED_PIPE = 3;

/// <summary>Whether stdout is a pipe that nobody reads any more, although no write failed.</summary>
/// <returns>False for a file and for a console.</returns>
/// <remarks>Windows can report a pending write as done although the reader closed the pipe meanwhile.</remarks>
function StdoutReaderGone: Boolean;

/// <summary>Whether an error is a write of another thread to such a pipe.</summary>
/// <param name="AError">The error.</param>
/// <returns>False for every other I/O error.</returns>
function IsClosedPipe(const AError: Exception): Boolean;

/// <summary>Says on stderr that the answer was cut off; what is still written to stdout is dropped.</summary>
/// <returns>EXIT_CLOSED_PIPE.</returns>
function EndOnClosedPipe: Integer;

implementation

uses
  Winapi.Windows,
  DRagLint.Core.OutputEncoding;

const
  CUT_OFF = 'drag-lint: the reader closed the output early; the rest of the answer was not written (exit code 3)';

function StdoutReaderGone: Boolean;
var
  Written: DWORD;
  Probe: Byte;
begin
  if GetFileType(TTextRec(Output).Handle) <> FILE_TYPE_PIPE then Exit(False);
  Probe:= 0;
  { zero bytes: an open pipe takes them, a closed one answers ERROR_NO_DATA }
  Result:= not WriteFile(TTextRec(Output).Handle, Probe, 0, Written, nil);
end;

function IsClosedPipe(const AError: Exception): Boolean;
begin
  Result:= (AError.ClassType = EInOutError) and IsClosedPipeError(EInOutError(AError).ErrorCode) and StdoutReaderGone;
end;

function EndOnClosedPipe: Integer;
begin
  SetClosedPipeAction(cpaDrop);
  Writeln(ErrOutput, CUT_OFF);
  Result:= EXIT_CLOSED_PIPE;
end;

end.
