unit DRagLint.CLI.DbArg;

{ 2.8 ASK28: what every verb says about a --db that is not there. It reads the command line itself, so the verbs with
  their own parser (ask, mcp-config, ...) are covered too. Each verb still refuses (or answers) as before; this only
  adds the path and the way to the right one, and stops a placeholder before anything is opened. }

interface

/// <summary>Writes one line on stderr for each --db of the command line that names no file.</summary>
/// <param name="pCommand">The verb. index, workspace, register-project and fb-snapshot make a database, so for them a
/// new path is not reported.</param>
/// <returns>True when a --db is a placeholder of a help text (it has &lt; or &gt;): the run must stop with exit 2.</returns>
/// <remarks>Call once, before the verb opens a database.</remarks>
function DbArgRefused(const pCommand: string): Boolean;

/// <summary>Whether DbArgRefused already told how to find the right database, so a verb's own refusal need not.</summary>
/// <returns>True after a line was written.</returns>
function DbHintWritten: Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils;

const
  HOW_TO_FIND = 'find the right one: drag-lint resolve-dbs --project <x.dproj>   (or --in <x.pas>)';

var
  GWritten: Boolean; // dl:ok mutable-global-variable@0000 -- one command per process, set before the verb runs

function DbHintWritten: Boolean;
begin
  Result:= GWritten;
end;

function DbArgRefused(const pCommand: string): Boolean;
begin
  Result:= False;
  var Makes: Boolean:= MatchText(pCommand, ['index', 'workspace', 'register-project', 'fb-snapshot']);
  for var I: Integer:= 1 to ParamCount - 1 do
  begin
    if not SameText(ParamStr(I), '--db') then Continue;
    var Db: string:= ParamStr(I + 1);
    if Db.IndexOfAny(['<', '>']) >= 0 then
    begin
      Writeln(ErrOutput, Format('ERROR: --db %s is a placeholder, not a path; %s. Nothing was done.', [Db, HOW_TO_FIND]));
      Result:= True;
      GWritten:= True;
    end
    else if not Makes and not TFile.Exists(Db) then
    begin
      Writeln(ErrOutput, Format('NOTE: --db does not exist: %s -- %s. No database is made for it.', [Db, HOW_TO_FIND]));
      GWritten:= True;
    end;
  end;
end;

end.
