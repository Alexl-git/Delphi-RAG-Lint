unit DRagLint.Console.Help;

/// <summary>Where the "?" buttons of the DL Console lead: the wiki page of a command, the website's feature list.</summary>
/// <remarks>Slice S2-C. No VCL and no Open Tools API: the address rules are plain functions, so the IDE plugin and the
/// console can share them. The site root and its feature list come from DragLint.Plugin.HelpIndex (an OTA-free unit
/// that this unit only reads; the plugin is not changed). OpenUrl is the one function that does something.</remarks>

interface

uses
  DRagLint.Console.Model;

const
  /// <summary>The project wiki on GitHub.</summary>
  WIKI_ROOT = 'https://github.com/Alexl-git/Delphi-RAG-Lint/wiki';

/// <summary>The address of a wiki page.</summary>
/// <param name="pPage">The page name as the registry writes it ('Auto-Document-Whole-Project'); '' = the wiki home.</param>
/// <returns>WIKI_ROOT/page, a character outside letters, digits, '-', '_' and '.' written as %XX.</returns>
function WikiUrl(const pPage: string): string;  // dl:ok unused-public-symbol@4421 -- REVIEWED 2026-12-18 CONSOLELINT: test-only API: the DLTester area v170console tests it; that project is not in this index

/// <summary>The address a command's "?" opens.</summary>
/// <param name="pForm">The command.</param>
/// <returns>Its wiki page when console-commands.json names one; else the website's feature list.</returns>
function CommandHelpUrl(const pForm: TDLCommandForm): string;

/// <summary>Opens an address in the user's browser.</summary>
/// <param name="pUrl">The address.</param>
/// <remarks>After SetUrlLog the address is appended to that file instead and no browser starts (the GUI tests use it).</remarks>
procedure OpenUrl(const pUrl: string);

/// <summary>Redirects OpenUrl into a file, or back to the browser.</summary>
/// <param name="pFile">The log file; '' = open the browser again.</param>
procedure SetUrlLog(const pFile: string);

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.ShellAPI,
  Winapi.Windows,
  DragLint.Plugin.HelpIndex;

var
  GUrlLog: string;

function WikiUrl(const pPage: string): string;
var
  Bytes: TBytes;
  B: Byte;
  Ch: Char;
begin
  if pPage = '' then
    Exit(WIKI_ROOT);
  Result := WIKI_ROOT + '/';
  Bytes := TEncoding.UTF8.GetBytes(pPage);
  for B in Bytes do
  begin
    Ch := Char(B);
    Result := Result + (if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']) then string(Ch) else '%' + IntToHex(B, 2));  // dl:ok concat-in-loop@0620 -- REVIEWED 2026-12-18 CONSOLELINT: one wiki page name, a handful of characters
  end;
end;

function CommandHelpUrl(const pForm: TDLCommandForm): string;
begin
  Result := if pForm.WikiPage <> '' then WikiUrl(pForm.WikiPage) else DLHelpAllUrl('');
end;

procedure SetUrlLog(const pFile: string);
begin
  GUrlLog := pFile;
end;

procedure OpenUrl(const pUrl: string);
begin
  if GUrlLog <> '' then
    TFile.AppendAllText(GUrlLog, pUrl + sLineBreak)
  else
    ShellExecute(0, 'open', PChar(pUrl), nil, nil, SW_SHOWNORMAL);
end;

end.
