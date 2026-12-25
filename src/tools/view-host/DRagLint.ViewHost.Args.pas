unit DRagLint.ViewHost.Args;

{ drag-lint 1.60 -- the drag-lint-view.exe command line (CONTRACTS v160 section 2). Pure: no window, no
  WebView2, so the rules are the same for the host and for anything that builds its command line. }

interface

type
  /// <summary>The drag-lint-view.exe command line after a successful parse.</summary>
  /// <remarks>A value type; no resources. Built only by ParseViewHostArgs.</remarks>
  TViewHostArgs = record
    /// <summary>Window the host embeds into (decimal HWND on the command line); 0 = a normal top-level
    /// window, for debugging only.</summary>
    ParentHwnd: NativeUInt;
    /// <summary>Process the host watches (the IDE); the host exits 0 when it is gone. 0 = no watch.</summary>
    ParentPid: Cardinal;
    /// <summary>Absolute path of the page to open: the .html file given, or index.html of the folder
    /// given.</summary>
    BundleFile: string;
  end;

const
  /// <summary>Exit code: closed normally, or the parent process / window is gone.</summary>
  VIEW_EXIT_OK = 0;
  /// <summary>Exit code: usage error (unknown, repeated or missing flag, bad number, bundle missing).</summary>
  VIEW_EXIT_USAGE = 2;
  /// <summary>Exit code: the WebView2 runtime or WebView2Loader.dll is missing; the host showed nothing.</summary>
  VIEW_EXIT_NO_RUNTIME = 3;
  /// <summary>Exit code: the WebView2 runtime is installed, but the WebView could not be created. The reason, with the HRESULT, went to
  /// the parent as an 'error' event before.</summary>
  VIEW_EXIT_WEBVIEW_FAILED = 4;

/// <summary>Parses the drag-lint-view.exe arguments (ParamStr(1)..ParamStr(ParamCount), quotes already
/// removed): --parent-hwnd, --parent-pid and --bundle, in any order, each at most once, each followed by
/// its value.</summary>
/// <param name="pArgs">The arguments without the program name.</param>
/// <param name="pParsed">The parsed line; only meaningful when the result is True.</param>
/// <param name="pError">Why the line was refused; '' when the result is True.</param>
/// <returns>True when the line is valid. False = the host must exit VIEW_EXIT_USAGE: an unknown argument,
/// a flag given twice, a flag with no value, a value that is not a non-negative decimal number in range,
/// no --bundle, or a bundle that is neither an existing file nor a folder holding index.html.</returns>
/// <remarks>Relative bundle paths are expanded against the current directory.</remarks>
function ParseViewHostArgs(const pArgs: TArray<string>; out pParsed: TViewHostArgs;
  out pError: string): Boolean;

/// <summary>Resolves a bundle argument to the page it opens.</summary>
/// <param name="pBundle">An .html file, or a folder that holds index.html; relative = against the current
/// directory.</param>
/// <param name="pFile">The absolute page path; '' when the result is False.</param>
/// <returns>True when the file, or the folder's index.html, exists.</returns>
function ResolveBundleFile(const pBundle: string; out pFile: string): Boolean;

/// <summary>The file: URL of an absolute local or UNC path, every byte outside the unreserved set and '/'
/// ':' percent-encoded as UTF-8, so a path with spaces, '#', '%' or non-ASCII letters opens as itself.</summary>
/// <param name="pFile">An absolute path (C:\dir\index.html or \\server\share\index.html).</param>
/// <returns>file:///C:/dir/index.html, or file://server/share/index.html for a UNC path.</returns>
function BundleFileUrl(const pFile: string): string;

/// <summary>The process arguments ParamStr(1)..ParamStr(ParamCount) as an array.</summary>
/// <returns>The arguments without the program name; empty when there are none.</returns>
function CommandLineArgs: TArray<string>;

implementation

uses
  System.SysUtils;

const
  FLAG_PARENT_HWND = '--parent-hwnd';
  FLAG_PARENT_PID = '--parent-pid';
  FLAG_BUNDLE = '--bundle';
  INDEX_PAGE = 'index.html';
  UNC_PREFIX = '\\';
  HEX_DIGITS = '0123456789ABCDEF';
  NIBBLE_BITS = 4;
  NIBBLE_MASK = $0F;

function IsDecimal(const pText: string): Boolean;
begin
  Result := pText <> '';
  for var C in pText do
    if not CharInSet(C, ['0'..'9']) then
      Exit(False);
end;

function ResolveBundleFile(const pBundle: string; out pFile: string): Boolean;
begin
  pFile := '';
  if Trim(pBundle) = '' then
    Exit(False);
  var Full := ExpandFileName(pBundle);
  if DirectoryExists(Full) then
    Full := IncludeTrailingPathDelimiter(Full) + INDEX_PAGE;
  Result := FileExists(Full);
  if Result then
    pFile := Full;
end;

function ParseViewHostArgs(const pArgs: TArray<string>; out pParsed: TViewHostArgs;
  out pError: string): Boolean;
var
  SeenHwnd, SeenPid, SeenBundle: Boolean;
  BundleArg: string;
  V64: UInt64;
begin
  pParsed := Default(TViewHostArgs);
  pError := '';
  SeenHwnd := False;
  SeenPid := False;
  SeenBundle := False;
  BundleArg := '';
  var I := 0;
  while (I < Length(pArgs)) and (pError = '') do
  begin
    var Flag := pArgs[I];
    var IsHwnd := SameText(Flag, FLAG_PARENT_HWND);
    var IsPid := SameText(Flag, FLAG_PARENT_PID);
    var IsBundle := SameText(Flag, FLAG_BUNDLE);
    var Value := if I + 1 < Length(pArgs) then pArgs[I + 1] else '';
    var Repeated := (IsHwnd and SeenHwnd) or (IsPid and SeenPid);
    Repeated := Repeated or (IsBundle and SeenBundle);
    if not (IsHwnd or IsPid or IsBundle) then
      pError := 'unknown argument: ' + Flag
    else if I + 1 >= Length(pArgs) then
      pError := Flag + ' needs a value'
    else if Repeated then
      pError := Flag + ' given twice'
    else if IsBundle then
    begin
      SeenBundle := True;
      BundleArg := Value;
    end
    else if not IsDecimal(Value) or not TryStrToUInt64(Value, V64) then
      pError := Flag + ' is not a decimal number: ' + Value
    else if IsHwnd then
    begin
      SeenHwnd := True;
      pParsed.ParentHwnd := NativeUInt(V64);
    end
    else if V64 > High(Cardinal) then
      pError := Flag + ' is out of range: ' + Value
    else
    begin
      SeenPid := True;
      pParsed.ParentPid := Cardinal(V64);
    end;
    Inc(I, 2);
  end;
  if (pError = '') and not SeenBundle then
    pError := FLAG_BUNDLE + ' is required'
  else if (pError = '') and not ResolveBundleFile(BundleArg, pParsed.BundleFile) then
    pError := 'bundle not found (an .html file, or a folder holding index.html): ' + BundleArg;
  Result := pError = '';
end;

function PercentEncodePath(const pPath: string): string;
begin
  var Sb := TStringBuilder.Create;
  try
    for var B in TEncoding.UTF8.GetBytes(pPath) do
      if CharInSet(Char(B), ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~', '/', ':']) then
        Sb.Append(Char(B))
      else
        Sb.Append('%').Append(HEX_DIGITS[(B shr NIBBLE_BITS) + 1]).Append(HEX_DIGITS[(B and NIBBLE_MASK) + 1]);
    Result := Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function BundleFileUrl(const pFile: string): string;
begin
  var P := PercentEncodePath(pFile.Replace('\', '/', [rfReplaceAll]));
  Result := if pFile.StartsWith(UNC_PREFIX) then 'file:' + P else 'file:///' + P;
end;
function CommandLineArgs: TArray<string>;
begin
  SetLength(Result, ParamCount);
  for var I := 1 to ParamCount do
    Result[I - 1] := ParamStr(I);
end;

end.
