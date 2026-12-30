program QuoteArg23Tests;
{ QUOTEARG23: every plugin command-line builder must survive an argument holding a double quote.
  Each line is parsed back with CommandLineToArgvW (what the engine's CRT does) and compared to the intended argv. }
{$APPTYPE CONSOLE}
uses
  System.SysUtils,
  Winapi.Windows,
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Charts.DocInsight in '..\..\src\charts\DRagLint.Charts.DocInsight.pas',
  DragLint.Plugin.CmdQuote in '..\..\src\delphi-plugin\DragLint.Plugin.CmdQuote.pas',
  DragLint.Plugin.RefactorDialogModel in '..\..\src\delphi-plugin\DragLint.Plugin.RefactorDialogModel.pas',
  DragLint.Plugin.ReportText in '..\..\src\delphi-plugin\DragLint.Plugin.ReportText.pas',
  DragLint.Plugin.AiDescribeModel in '..\..\src\delphi-plugin\DragLint.Plugin.AiDescribeModel.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas';

function CommandLineToArgvW(lpCmdLine: PWideChar; var pNumArgs: Integer): PPWideChar; stdcall;
  external 'shell32.dll' name 'CommandLineToArgvW';

var
  GFail: Integer = 0;

procedure Check(const AName: string; ACond: Boolean);
begin
  if ACond then Writeln('PASS ', AName)
  else begin Writeln('FAIL ', AName); Inc(GFail); end;
end;

function Argv(const pLine: string): TArray<string>;
var
  N: Integer;
  P: PPWideChar;
begin
  P:= CommandLineToArgvW(PWideChar(pLine), N);
  SetLength(Result, N);
  for var I: Integer:= 0 to N - 1 do
  begin
    Result[I]:= P^;
    Inc(P);
  end;
end;

function Joined(const pArgs: TArray<string>): string;
begin
  Result:= string.Join('|', pArgs);
end;

const
  NASTY = 'say "hi" \"x\" end\';
begin
  Check('ai-credential: embedded quote round-trips',
    Joined(Argv(BuildCredentialCmdLine('C:\a b\dl.exe', 'set', 'http://h/"v1"')))
      = 'C:\a b\dl.exe|ai-credential|set|--integration|describe|--endpoint|http://h/"v1"');
  Check('describe: embedded quote in bundle dir round-trips',
    Joined(Argv(BuildDescribeCmdLine('dl.exe', 'C:\b"x\y\', False))) = 'dl.exe|describe|--bundle|C:\b"x\y');
  Check('ask: nasty target round-trips',
    Joined(Argv(BuildAskCmdLine('dl.exe', 'q1', NASTY, 'in.json', '', True))).Contains(NASTY));
  Check('QuoteCmdArg: nasty round-trips', Joined(Argv('x ' + QuoteCmdArg(NASTY))) = 'x|' + NASTY);
  { controls: plain arguments stay byte-identical }
  Check('control ai-credential plain',
    BuildCredentialCmdLine('dl.exe', 'set', 'http://h/v1')
      = '"dl.exe" ai-credential set --integration describe --endpoint "http://h/v1"');
  Check('control describe plain', BuildDescribeCmdLine('dl.exe', 'C:\b\y\', True) = '"dl.exe" describe --bundle "C:\b\y" --dry-run');
  Check('control QuoteCmdArg plain unquoted', QuoteCmdArg('abc') = 'abc');
  Check('control ask plain',
    BuildAskCmdLine('dl.exe', 'q1', 'T', 'in.json', 'X', True)
      = '"dl.exe" ask q1 --target "T" --to "X" --in "in.json" --plain --open');
  if GFail > 0 then Halt(1);
end.