unit DragLint.Plugin.PrefillQName;

{ Shared by the 2.1 Refactor commands that pre-fill the dialog with the qualified name of the identifier at the caret
  (Safe Delete, Create Overload). One exact-name query, off the main thread. }

interface

uses
  System.SysUtils;

/// <summary>Runs an exact-name `query ... --json` off the main thread and hands the qualified name to pDone back on
/// the main thread.</summary>
/// <param name="pExe">Full path of drag-lint.exe.</param>
/// <param name="pDb">Project database; when it does not exist the query is skipped.</param>
/// <param name="pIdent">Identifier at the caret; empty skips the query.</param>
/// <param name="pDone">Receives the qualified name, or pIdent itself when the name is ambiguous, unknown, the
/// query failed or timed out. Always called exactly once, on the main thread.</param>
/// <remarks>From the message loop: it may open a box; dropped if the package unloads. Call from the main thread.</remarks>
procedure PrefillQNameThen(const pExe, pDb, pIdent: string; const pDone: TProc<string>);

implementation

uses
  System.Classes,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.SymbolRow,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop;

const
  { One exact-name query: longer than this is hung. }
  PREFILL_TIMEOUT_MS = 15000;

procedure PrefillQNameThen(const pExe, pDb, pIdent: string; const pDone: TProc<string>);
begin
  if (pIdent = '') or not FileExists(pDb) then
  begin
    pDone(pIdent);
    Exit;
  end;
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(Format('"%s" query --name "%s" --exact --json --db "%s"', [pExe, pIdent, pDb]), Output,
          PREFILL_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      var Q: string:= ParseUniqueQName(Output);
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(if Q <> '' then Q else pIdent);
        end);
    end).Start;
end;

end.