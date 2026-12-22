unit DragLint.Plugin.CmdQuote;

{ The one command-line argument quoter of the IDE plugin (QUOTEARG23): CommandLineToArgvW rules. }

interface

/// <summary>Quotes one command-line argument the way CommandLineToArgvW reads it back, always wrapped in quotes.</summary>
/// <param name="pValue">The argument; may be empty or hold spaces, quotes and backslashes.</param>
/// <returns>`"..."` with n backslashes before an embedded quote written as 2n+1 and n before the closing quote as 2n.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function QuoteCmdArgAlways(const pValue: string): string;

/// <summary>Like QuoteCmdArgAlways, but a non-empty argument without space, tab or quote is returned unchanged.</summary>
/// <param name="pArg">The argument.</param>
/// <returns>pArg unchanged when it needs no quoting; else QuoteCmdArgAlways(pArg).</returns>
function QuoteCmdArg(const pArg: string): string;

implementation

uses
  System.SysUtils;

function QuoteCmdArgAlways(const pValue: string): string;
var
  Slashes: Integer;
  SB     : TStringBuilder;
begin
  SB:= TStringBuilder.Create;
  try
    SB.Append('"');
    Slashes:= 0;
    for var C: Char in pValue do
    begin
      if C = '\' then
      begin
        Inc(Slashes);
        Continue;
      end;
      SB.Append('\', if C = '"' then Slashes * 2 + 1 else Slashes);
      SB.Append(C);
      Slashes:= 0;
    end;
    SB.Append('\', Slashes * 2);
    SB.Append('"');
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function QuoteCmdArg(const pArg: string): string;
begin
  if (pArg <> '') and (pArg.IndexOfAny([' ', #9, '"']) < 0) then Exit(pArg);
  Result:= QuoteCmdArgAlways(pArg);
end;

end.