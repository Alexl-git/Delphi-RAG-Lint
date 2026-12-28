unit DRagLint.CLI.ClosedPipe;

/// <summary>What a run does when the reader of its stdout stops early, as in `drag-lint schema | select -First 5`: one plain sentence on stderr, exit
/// code 3.</summary>

interface

uses
  System.SysUtils;

const
  /// <summary>The exit code of a run whose answer was cut off. Owner ruling of 2026-10-30: never 0, or `lint X.pas | head` with findings would read as
  /// clean under pipefail and in CI.</summary>
  EXIT_CLOSED_PIPE = 3;

/// <summary>Whether stdout is a pipe that nobody reads any more.</summary>
/// <returns>False for a file and for a console.</returns>
/// <remarks>Flushes Output; a flush that fails is the answer.</remarks>
function StdoutReaderGone: Boolean;

/// <summary>Whether an error is the failed write to such a pipe.</summary>
/// <param name="AError">The error.</param>
/// <returns>False for every other I/O error, also while the reader is gone.</returns>
/// <remarks>A verb with a handler for every exception passes this one on.</remarks>
function IsClosedPipe(const AError: Exception): Boolean;

/// <summary>Says on stderr that the answer was cut off.</summary>
/// <returns>EXIT_CLOSED_PIPE.</returns>
function EndOnClosedPipe: Integer;

implementation

uses
  Winapi.Windows;

const
  CUT_OFF = 'drag-lint: the reader closed the output early; the rest of the answer was not written (exit code 3)';

function StdoutReaderGone: Boolean;
var
  Written: DWORD;
  Probe: Byte;
begin
  try
    Flush(Output);
  except
    on E: EInOutError do Exit((E.ErrorCode = ERROR_BROKEN_PIPE) or (E.ErrorCode = ERROR_NO_DATA));
  end;
  if GetFileType(TTextRec(Output).Handle) <> FILE_TYPE_PIPE then Exit(False);
  Probe:= 0;
  { zero bytes: an open pipe takes them, a closed one answers ERROR_NO_DATA }
  Result:= not WriteFile(TTextRec(Output).Handle, Probe, 0, Written, nil);
end;

function IsClosedPipe(const AError: Exception): Boolean;
begin
  Result:= (AError.ClassType = EInOutError) and ((EInOutError(AError).ErrorCode = ERROR_BROKEN_PIPE) or (EInOutError(AError).ErrorCode = ERROR_NO_DATA)) and
    StdoutReaderGone;
end;

function EndOnClosedPipe: Integer;
begin
  Writeln(ErrOutput, CUT_OFF);
  Result:= EXIT_CLOSED_PIPE;
end;

end.
