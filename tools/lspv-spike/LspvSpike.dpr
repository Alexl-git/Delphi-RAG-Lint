program LspvSpike;

{ 1.69 LSPV-SPIKE (INBOX-delphilsp-verification-and-refactoring ideas 4 and 2) -- NOT SHIPPED.

  Asks DelphiLSP for the compiler diagnostics of one unit, then of an edited version of it (an AI edit, or the
  output of one drag-lint fixer), and prints the errors the edit introduced. One DelphiLSP session per run.

    LspvSpike.exe --config <x.delphilsp.json> --file <unit.pas> [--after <edited.pas>]
                  [--also <dependant.pas;...>] [--exe <DelphiLSP.exe>] [--timeout <ms>] [--quiet-ms <ms>] [--trace <file>]

  Output: one `diag<TAB>before|after<TAB>line<TAB>col<TAB>severity<TAB>code<TAB>message` line per diagnostic, then
    lspv: file=<f> published_before=<0|1> before_errors=<n> t_open_ms=<ms> published_after=<0|1>
          after_errors=<n> new_errors=<n> t_change_ms=<ms> verdict=<no-answer|clean|breaks>
  Exit: 0 = ran (whatever the verdict), 2 = usage, 3 = DelphiLSP could not be started / initialized.

  The edited text goes to DelphiLSP as a full-text textDocument/didChange of the SAME document (version 2): the file
  on disk is never written. Built by build-lspv-spike.bat; measured by run-lspv-spike.ps1. }

{$APPTYPE CONSOLE}

uses
  DRagLint.LSP.VerifyClient in '..\..\src\lsp\DRagLint.LSP.VerifyClient.pas',
  DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas',
  LspvSpike.Diag in 'LspvSpike.Diag.pas',
  LspvSpike.Run in 'LspvSpike.Run.pas';

begin
  ExitCode:= RunMain;
end.
