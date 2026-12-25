unit DRagLint.CLI.VerbHint;

{ 2.7 HINTS27: "did you mean" for a word typed one level too high or too low. The verb table is the
  generated registry help (DRagLint.CLI.HelpText), so no verb list is kept here. }

interface

/// <summary>The hint for an unknown `query` subcommand that is a top-level verb.</summary>
/// <param name="AWord">The subcommand as typed.</param>
/// <returns>'did you mean: drag-lint AWord ...', or '' when AWord is no verb.</returns>
function TopVerbHint(const AWord: string): string;

/// <summary>The hint for an unknown command that is a `query` subcommand.</summary>
/// <param name="AWord">The command as typed.</param>
/// <returns>'did you mean: drag-lint query AWord ...', or ''.</returns>
function QuerySubHint(const AWord: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.CLI.HelpText;

{ WriteVerbHelp prints; this runs it with standard output turned into a file and answers the text. }
function VerbHelpText(const AVerb: string; out AIsVerb: Boolean): string;
var
  Saved: TTextRec;
begin
  var Temp: string:= TPath.GetTempFileName;
  Flush(Output);
  Saved:= TTextRec(Output);
  try
    AssignFile(Output, Temp);
    Rewrite(Output);
    try
      AIsVerb:= WriteVerbHelp(AVerb);
    finally
      CloseFile(Output);
    end;
  finally
    TTextRec(Output):= Saved;
  end;
  Result:= TFile.ReadAllText(Temp);
  TFile.Delete(Temp);
end;

function TopVerbHint(const AWord: string): string;
begin
  var IsVerb: Boolean;
  VerbHelpText(LowerCase(AWord), IsVerb);
  Result:= if IsVerb then 'did you mean: drag-lint ' + LowerCase(AWord) + ' ...' else '';
end;

function QuerySubHint(const AWord: string): string;
begin
  var IsVerb: Boolean;
  var Help: string:= VerbHelpText('query', IsVerb);
  Result:= if (AWord <> '') and Help.Contains('drag-lint query ' + LowerCase(AWord) + ' ') then 'did you mean: drag-lint query ' + LowerCase(AWord) + ' ...' else '';
end;

end.
