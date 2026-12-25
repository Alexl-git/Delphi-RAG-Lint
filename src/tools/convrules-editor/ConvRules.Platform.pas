unit ConvRules.Platform;

{ Pure platform model for the conversion editor: which library index each side
  (FROM / TO) draws its component types from. Headless + unit-tested; no UI, no
  file I/O. The editor and its .dpr both consume this so platform reasoning lives
  in exactly one place. }

interface

uses
  System.SysUtils
  ;

type
  /// <summary>Which platform library a picker side resolves component types
  /// against. cpBoth lists both libraries, Win32 first (see LibDbsFor).</summary>
  /// <remarks>
  /// cpBoth is offered but is NOT the default for either side. It was
  /// intended as a FROM safety net for components indexed under only one
  /// platform; measured 2026-07-29 against the libraries on disk that net was
  /// empty (Win64 alone gave the same 6180 TComponent descendants as the union,
  /// Orpheus TOvcTable included), while library-Win32.sqlite was a 9.5 MB
  /// fragment of the ~1.9 GB corpus. Because a consumer such as `proptree`
  /// resolves a qname from the FIRST --db that answers, listing a fragment ahead
  /// of a healthy index can shadow it. Use cpBoth deliberately, not by
  /// default.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: ConvRules.MainForm.TConvRulesForm.EnsurePickLists (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.EnsureResolver (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PlatformChanged (ConvRules.MainForm.pas), declaration (ConvRules.MainForm.pas), declaration (ConvRules.Platform.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConvPlatform = (cpWin32, cpWin64, cpBoth);

const
  /// <summary>The platform each picker side uses when the user passes no
  /// --from-platform / --to-platform. Single-sourced here because the editor's
  /// .dpr and the form's globals must not be able to disagree.</summary>
  /// <remarks>FROM was cpBoth until 2026-07-29. It is cpWin64 because the union
  /// added nothing measurable (same 6180 TComponent descendants either way) while
  /// listing a 9.5 MB fragment of the corpus ahead of the healthy index, which a
  /// first-DB-wins consumer such as `proptree` could resolve from. Ord() of these
  /// is also the platform combo boxes' initial ItemIndex, so any value here must
  /// stay inside TConvPlatform's ordinal range.</remarks>
  DEFAULT_FROM_PLATFORM = cpWin64;
  DEFAULT_TO_PLATFORM   = cpWin64;

  /// <summary>Parse a platform token (case-insensitive: 'win32' | 'win64' |
  /// 'both'). Returns ADefault for '' or any unrecognized token.</summary>
  /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
  /// <param name="ADefault"><!-- drag-lint:auto type -->TConvPlatform</param>
  /// <returns><!-- drag-lint:auto -->TConvPlatform -- Observed: cpWin32; cpWin64; cpBoth;
  /// ADefault.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: ArgPlatform (ConvRulesEditor.dpr)</para>
  /// <para>Calls: LowerCase, Trim</para>
  /// <para>Pure</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
function ParsePlatform(const AText: string; ADefault: TConvPlatform): TConvPlatform;

/// <summary>The canonical lowercase token for a platform
/// ('win32' | 'win64' | 'both').</summary>
/// <param name="APlatform"><!-- drag-lint:auto type -->TConvPlatform</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'win32'; 'win64'; 'both'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: ConvRules.MainForm.TConvRulesForm.DestChanged (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PlatformChanged (ConvRules.MainForm.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlatformToStr(APlatform: TConvPlatform): string;

/// <summary>The library-index DB paths a platform selects, each under ALibDir.
/// cpWin32 -> [ALibDir\library-Win32-D13.sqlite]; cpWin64 -> [...library-Win64-D13...];
/// cpBoth -> [Win32, Win64] in that order. Each entry is the -D13 name when that file
/// exists, else the legacy library-<P>.sqlite (COND-LIBVER); only existence of the
/// -D13 file is probed, the returned path itself may be absent.</summary>
/// <param name="APlatform"><!-- drag-lint:auto type -->TConvPlatform</param>
/// <param name="ALibDir"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
/// [TPath.Combine(ALibDir, 'library-Win32.sqlite')]; [TPath.Combine(ALibDir,
/// 'library-Win64.sqlite')]; [TPath.Combine(ALibDir, 'library-Win32.sqlite'),
/// TPath.Combine(ALibDir, 'library-Win64.sqlite')].</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: ConvRules.MainForm.TConvRulesForm.EnsurePickLists (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FromDbSet (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ToDbSet (ConvRules.MainForm.pas)</para>
/// <para>Touches: file system</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibDbsFor(APlatform: TConvPlatform; const ALibDir: string): TArray<string>;

/// <summary>The folder of the platform libraries, read from what the engine's <c>resolve-dbs</c> prints: one database path per line.</summary>
/// <param name="AOutput">The engine's output.</param>
/// <returns>The folder of the first <c>library-*.sqlite</c>; '' when no line names one.</returns>
function LibDirFromEngine(const AOutput: string): string;

implementation

uses
  System.IOUtils
  , System.StrUtils
  ;

function ParsePlatform(const AText: string; ADefault: TConvPlatform): TConvPlatform;
var
  T: string;
begin
  T:= LowerCase(Trim(AText));
  if T = 'win32' then
    Result:= cpWin32
  else if T = 'win64' then
    Result:= cpWin64
  else if T = 'both' then
    Result:= cpBoth
  else
    Result:= ADefault;
end; // function

function PlatformToStr(APlatform: TConvPlatform): string;
begin
  case APlatform of
    cpWin32: Result:= 'win32';
    cpWin64: Result:= 'win64';
    else
      Result:= 'both';
  end;
end;

{ COND-LIBVER: library-<P>-D13.sqlite when it exists, else the legacy library-<P>.sqlite. }
function LibDbFor(const ALibDir, APlat: string): string;
begin
  Result:= TPath.Combine(ALibDir, 'library-' + APlat + '-D13.sqlite');
  if not TFile.Exists(Result) then Result:= TPath.Combine(ALibDir, 'library-' + APlat + '.sqlite');
end;

function LibDbsFor(APlatform: TConvPlatform; const ALibDir: string): TArray<string>;
begin
  case APlatform of
    cpWin32: Result:= [LibDbFor(ALibDir, 'Win32')];
    cpWin64: Result:= [LibDbFor(ALibDir, 'Win64')];
    else
      Result:= [LibDbFor(ALibDir, 'Win32'), LibDbFor(ALibDir, 'Win64')];
  end;
end;

function LibDirFromEngine(const AOutput: string): string;
begin
  for var Line in AOutput.Split([#10]) do
  begin
    var Db:= Line.Trim;
    if StartsText('library-', ExtractFileName(Db)) and SameText(ExtractFileExt(Db), '.sqlite') then
      Exit(ExtractFileDir(Db));
  end;
  Result:= '';
end;

end.
