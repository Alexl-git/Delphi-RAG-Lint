unit DragLint.Plugin.GraphPages;

{ drag-lint 2.2 -- the IDE-free half of drag-lint > Generate & Export > Interactive Graph... and drag-lint > Uses & Dependencies >
  Communities...: where each page stands, the engine command lines, the page for the communities text, and what to say when the
  engine cannot write. The menu handlers are DragLint.Plugin.Editor.InvokeInteractiveGraph and InvokeCommunities. No ToolsAPI
  here, so a console test can check it against the engine. }

interface

/// <summary>The interactive graph page of an index: same folder and base name, extension .graph.html.</summary>
/// <param name="pDb">The project index.</param>
/// <returns>The full path of the page.</returns>
function InteractiveGraphPagePath(const pDb: string): string;

/// <summary>The communities page of an index: same folder and base name, extension .communities.html.</summary>
/// <param name="pDb">The project index.</param>
/// <returns>The full path of the page.</returns>
function CommunitiesPagePath(const pDb: string): string;

/// <summary>The command line that writes the interactive graph page.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pOutput">The file to write.</param>
/// <returns>A quoted command line.</returns>
function InteractiveGraphCmdLine(const pExe, pDb, pOutput: string): string;

/// <summary>The command line whose text answer lists the communities of the project.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <returns>A quoted command line; its output goes to CommunitiesPageHtml.</returns>
function CommunitiesCmdLine(const pExe, pDb: string): string;

/// <summary>Wraps the text of the communities verb in one self-contained HTML page.</summary>
/// <param name="pText">The engine's text answer.</param>
/// <param name="pTitle">The project name, for the title.</param>
/// <returns>A 7-bit page: the text in a pre element, every markup character and every character above 126 written as an entity.</returns>
function CommunitiesPageHtml(const pText, pTitle: string): string;

/// <summary>Why the engine wrote no page, in words for a message box.</summary>
/// <param name="pVerb">graph, communities, font-report or font-replace.</param>
/// <param name="pExit">The exit code; not 0.</param>
/// <param name="pOutput">stdout and stderr of the run.</param>
/// <param name="pSince">The first version whose engine has the verb.</param>
/// <returns>The reason, without the usage line.</returns>
function GraphFailureMessage(const pVerb: string; pExit: Integer; const pOutput: string; const pSince: string = '2.2'): string;

implementation

uses
  System.SysUtils, System.RegularExpressions;

const
  GRAPH_EXT = '.graph.html';
  COMMUNITIES_EXT = '.communities.html';
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  ASCII_LAST = 126;

function InteractiveGraphPagePath(const pDb: string): string;
begin
  Result:= ChangeFileExt(pDb, GRAPH_EXT);
end;

function CommunitiesPagePath(const pDb: string): string;
begin
  Result:= ChangeFileExt(pDb, COMMUNITIES_EXT);
end;

function InteractiveGraphCmdLine(const pExe, pDb, pOutput: string): string;
begin
  Result:= Format('"%s" graph --db "%s" --format html --interactive --output "%s"', [pExe, pDb, pOutput]);
end;

function CommunitiesCmdLine(const pExe, pDb: string): string;
begin
  Result:= Format('"%s" communities --db "%s"', [pExe, pDb]);
end;

function EscapeHtml(const pText: string): string;
var
  B: TStringBuilder;
  C: Char;
begin
  B:= TStringBuilder.Create;
  try
    for C in pText do
      case C of
        '<': B.Append('&lt;');
        '>': B.Append('&gt;');
        '&': B.Append('&amp;');
        '"': B.Append('&quot;');
      else
        if C = #13 then Continue
        else if (Ord(C) > ASCII_LAST) and (C <> #10) and (C <> #9) then B.Append('&#').Append(Ord(C)).Append(';')
        else B.Append(C);
      end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

function CommunitiesPageHtml(const pText, pTitle: string): string;
begin
  Result:= '<!DOCTYPE html>'#13#10'<html><head><meta charset="us-ascii"><title>Communities - ' + EscapeHtml(pTitle) + '</title>'#13#10 +
    '<style>body{font:13px Consolas,monospace;margin:1.5em}</style></head><body>'#13#10 +
    '<pre>' + EscapeHtml(pText) + '</pre>'#13#10'</body></html>'#13#10;
end;

function GraphFailureMessage(const pVerb: string; pExit: Integer; const pOutput, pSince: string): string;
begin
  var Reason:= TRegEx.Match(pOutput, '(?m)^(?:ERROR: )?' + TRegEx.Escape(pVerb) + ': ([^\r\n]*)');
  if Reason.Success then
    Result:= Reason.Groups[1].Value
  else if (pExit = EXIT_USAGE) or (pExit = EXIT_UNKNOWN_FLAG) then
    Result:= 'this drag-lint.exe is too old for ' + pVerb + '. Version ' + pSince + ' or later is needed.'
  else
    Result:= Format('drag-lint ended with exit code %d.', [pExit]) + sLineBreak + pOutput.Trim;
end;

end.
