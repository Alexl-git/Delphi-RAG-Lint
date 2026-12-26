unit uArgvQuote;

{ 2.3 TAINT23 (FPTAINTQUOTE23) fixture: an argument passed through an argv-quoting routine
  (QuoteArg: wraps in double quotes, escapes embedded quotes) into the command line of a
  CreateProcess call (no shell: only argv splitting applies) is sanitised for
  taint-command-injection (CWE-78). Lines tagged CLEAN must carry NO taint-command-injection
  finding. Lines tagged FIRES must carry exactly one at severity error: the positive controls
  (unquoted text into CreateProcess, quoted text into ShellExecute, quoted text into a
  command line that starts a shell with cmd /c or powershell). }

interface

type
  TLauncher = class
  public
    procedure QuotedNoShell(const AExe: string);
    procedure QuotedViaHelper(const AExe: string);
    procedure UnquotedNoShell(const AExe: string);
    procedure QuotedShellPrefix(const AExe: string);
    procedure QuotedCmdAtSink;
    procedure QuotedPowerShell;
    procedure QuotedShellExecute(const AExe: string);
    procedure Go;
  end;

function QuoteArg(const pArg: string): string;

implementation

function QuoteArg(const pArg: string): string;
begin
  Result := '"' + StringReplace(pArg, '"', '\"', [rfReplaceAll]) + '"';
end;

function DbArg: string;
begin
  Result := QuoteArg(ParamStr(2));
end;

procedure TLauncher.QuotedNoShell(const AExe: string);
var
  Q, CmdLine: string;
begin
  Q := QuoteArg(ParamStr(1));
  CmdLine := '"' + AExe + '" serve --db ' + Q;
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // CLEAN quoted argument, no shell
end;

procedure TLauncher.QuotedViaHelper(const AExe: string);
var
  CmdLine: string;
begin
  CmdLine := '"' + AExe + '" serve --db ' + DbArg;
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // CLEAN quoted in a helper the ShellExecute site shares
end;

procedure TLauncher.UnquotedNoShell(const AExe: string);
var
  CmdLine: string;
begin
  CmdLine := '"' + AExe + '" serve --db ' + ParamStr(1);
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // FIRES unquoted user text
end;

procedure TLauncher.QuotedShellPrefix(const AExe: string);
var
  CmdLine: string;
begin
  CmdLine := 'cmd.exe /c "' + AExe + '" ' + QuoteArg(ParamStr(1));
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // FIRES cmd /c parses the quoted text again
end;

procedure TLauncher.QuotedCmdAtSink;
var
  Q: string;
begin
  Q := QuoteArg(ParamStr(1));
  CreateProcess(nil, PChar('cmd /c tool.exe ' + Q), nil, nil, False, 0, nil, nil, SI, PI); // FIRES the sink itself starts cmd /c
end;

procedure TLauncher.QuotedPowerShell;
var
  Q: string;
begin
  Q := QuoteArg(ParamStr(1));
  CreateProcess(nil, PChar('powershell -Command ' + Q), nil, nil, False, 0, nil, nil, SI, PI); // FIRES powershell is a shell
end;

procedure TLauncher.QuotedShellExecute(const AExe: string);
begin
  ShellExecute(0, 'open', PChar(AExe), PChar(DbArg), nil, 1); // FIRES ShellExecute is no argv-only sink
end;

procedure TLauncher.Go;
begin
  QuotedNoShell('tool.exe');
  QuotedViaHelper('tool.exe');
  UnquotedNoShell('tool.exe');
  QuotedShellPrefix('tool.exe');
  QuotedCmdAtSink;
  QuotedPowerShell;
  QuotedShellExecute('tool.exe');
end;

end.
