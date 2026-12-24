unit DLT.Ps2512.UriHandler;

/// <summary>Twin of run_uri_handler.ps1: drag-lint-open.exe, the GUI-subsystem draglint:// handler, refuses every hostile URI and accepts every good one with the exact IDE pipe payload (UH-* rows of tests\fixtures\T68_draglint_uri.dpr), refuses an argument-injecting registry %1 (SEC-1), caps its log lines (UH-LOGCAP), is a WINDOWS_GUI exe (UH-GUI), keeps golden parity with the retired charts\src\Open-DragLintUri.ps1 (PARITY-*) and never writes the real uri-handler.log (UH-REALLOG).</summary>
/// <remarks>Check for check with the runner: the same check names in the same order. WHAT-IF ONLY: every run has DRAGLINT_URI_TEST_WHATIF=1 and DRAGLINT_URI_TEST_LOG=&lt;scratch&gt;\uri-handler.log (set in this process, inherited by the child), so no pipe, no process and no real log is touched. The handler is started with CreateProcess and a RAW command line (each argument in double quotes, as the registry's "%1" does), not TDLProcess.QuoteArg, because SEC-1 needs the unescaped quote. Handler path: DLTESTER_URI_HANDLER_EXE, else src\tools\uri-handler\Win64\Debug\drag-lint-open.exe, else third_party\dll-win64\drag-lint-open.exe of this tree; none is a failure, never a vacuous pass.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok uses-movable-to-implementation@0925 -- REVIEWED 2026-12-23 PS25-12: FP -- the interface attributes [TestFixture] [Category] [Test] [TestCaseProvider] resolve from DUnitX.TestFramework, so it cannot move (FP-CANDIDATES.md row)
  DLT.T2c4.Common;

type
  /// <summary>run_uri_handler.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@5dc6 -- REVIEWED 2026-12-23 PS25-12: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('ps2512')]
  TDLPs2512UriHandlerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every section of the runner once and records every check.</summary>
    /// <exception cref="EFileNotFoundException">No drag-lint-open.exe found (the runner's SETUP exit 2).</exception>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2512UriHandlerCheck(const pId: string);
  end;

/// <summary>The handler exe the twin runs (see the unit remarks for the search order).</summary>
/// <returns>The full path.</returns>
/// <exception cref="EFileNotFoundException">No drag-lint-open.exe found.</exception>
function UhHandlerExe: string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process;

const
  ENV_HANDLER = 'DLTESTER_URI_HANDLER_EXE';
  ENV_WHATIF = 'DRAGLINT_URI_TEST_WHATIF';
  ENV_LOG = 'DRAGLINT_URI_TEST_LOG';
  ENV_TIMEOUT = 'DRAGLINT_URI_TEST_TIMEOUT';
  ENV_LAD = 'LOCALAPPDATA';
  NOT_LOCAL = 'not a local drive path (X:\...)';
  /// The two file names the case table uses most (hostile rows / good rows).
  HOSTILE_X = 'C:\Projects\x.pas';  // dl:ok hardcoded-absolute-path@1f17 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
  GOOD_A = 'C:\P\a.pas';  // dl:ok hardcoded-absolute-path@0b5b -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
  STAMP_RX = '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d  ';
  WHATIF_RX = STAMP_RX + 'whatif: ok=([01]) reason=(.*) payload=(.*)$';
  STAMP_LEN = 21;
  EXIT_REFUSED = 2;
  WAIT_MS = 20000;
  BIG_LEN = 30000;
  LOG_CAP = 600;
  PE_HEADER_AT = $3C;
  PE_SUBSYSTEM_AT = 24 + 68;
  SUBSYSTEM_GUI = 2;
  SUP1 = #$00B9;
  SUP2 = #$00B2;
  SUP3 = #$00B3;
  IDOT = #$0130;
  INODOT = #$0131;
  LONGS = #$017F;
  KELVIN = #$212A;
  /// Rows where the exe refuses BY DESIGN what the retired script accepted (ruling R9).
  KNOWN_STRICTER: array[0..1] of string = ('UH-KEY-KELVIN', 'UH-DEVFOLD-DIR');

type
  /// <summary>One row of the UH-* table.</summary>
  TUhRow = record
    Id: string;
    Argv: TArray<string>;
    Ok: Boolean;
    Reason: string;
    Payload: string;
  end;

  /// <summary>The parsed whatif: line of one run.</summary>
  TUhWhatIf = record
    Found: Boolean;
    Ok: Boolean;
    Reason: string;
    Payload: string;
  end;

  /// <summary>One handler run: exit code and the log lines it added.</summary>
  TUhRes = record
    ExitCode: Cardinal;
    Log: TArray<string>;
  end;

  /// <summary>One run of the runner's sections over one scratch folder.</summary>
  TUhRun = class  // dl:ok high-response@1195 -- REVIEWED 2026-12-23 PS25-12: one run class per retired runner, check for check; its sections are already split
  strict private
    FRec: TC4Rec;
    FWork: string;
    FExe: string;
    FLog: string;
    FEvilDir: string;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
    function Invoke(const pRaw, pLogFile: string): TUhRes;
    procedure SecTable(const pTable: TArray<TUhRow>; pVerdicts: TDictionary<string, TUhWhatIf>);
    function SecInjection(const pKeepLad: string): Cardinal;
    procedure SecLogCap;
    procedure SecGui;
    procedure SecParity(const pTable: TArray<TUhRow>; pVerdicts: TDictionary<string, TUhWhatIf>; pSecExit: Cardinal);
  public
    /// <summary>Makes the scratch folder and finds the handler.</summary>
    /// <param name="pRec">The recorder every check goes to.</param>
    /// <exception cref="EFileNotFoundException">No drag-lint-open.exe found.</exception>
    constructor Create(pRec: TC4Rec);
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs every section in the runner's order.</summary>
    procedure Run;
  end;

/// <summary>Percent-encodes pText the way [uri]::EscapeDataString does: UTF-8 bytes, every byte outside A-Z a-z 0-9 - . _ ~ as %XX (upper-case hex).</summary>
/// <param name="pText">The raw text.</param>
/// <returns>The encoded text.</returns>
function UhEscapeData(const pText: string): string;
const
  UNRESERVED = ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~'];
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var B: Byte in TEncoding.UTF8.GetBytes(pText) do
    begin
      if AnsiChar(B) in UNRESERVED then
      begin
        SB.Append(Char(B))
      end
      else
      begin
        SB.Append('%').Append(IntToHex(B, 2));
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function UhHandlerExe: string;
begin
  Result:= GetEnvironmentVariable(ENV_HANDLER);
  if (Result <> '') and TFile.Exists(Result) then
  begin
    Exit(TPath.GetFullPath(Result));
  end;
  for var Rel: string in ['src\tools\uri-handler\Win64\Debug\drag-lint-open.exe', 'third_party\dll-win64\drag-lint-open.exe'] do
  begin
    Result:= TDLPaths.Repo(Rel);
    if TFile.Exists(Result) then
    begin
      Exit;
    end;
  end;
  raise EFileNotFoundException.Create('drag-lint-open.exe not found: build it (Win64 Debug) or set ' + ENV_HANDLER);
end;

/// <summary>Ordinal, case-sensitive equality (the runner's -ceq).</summary>
function Same(const pA, pB: string): Boolean;
begin
  Result:= string.CompareOrdinal(pA, pB) = 0;
end;

function U(const pFile: string; const pLine: string = '1'; const pExtra: string = ''): string;
begin
  Result:= 'draglint://open?file=' + UhEscapeData(pFile) + '&line=' + pLine + pExtra;
end;

function Rows: TArray<TUhRow>;
var
  L: TList<TUhRow>;

  procedure Add(const pId: string; const pArgv: array of string; pOk: Boolean; const pReason, pPayload: string);
  begin
    var R: TUhRow;
    R.Id:= pId;
    SetLength(R.Argv, Length(pArgv));
    for var I: Integer:= 0 to High(pArgv) do
    begin
      R.Argv[I]:= pArgv[I];
    end;
    R.Ok:= pOk;
    R.Reason:= pReason;
    R.Payload:= pPayload;
    L.Add(R);
  end;

  procedure Refused(const pId, pUri, pWhy: string);
  begin
    Add(pId, [pUri], False, pWhy, '');
  end;

  procedure Accepted(const pId, pUri, pPayload: string);
  begin
    Add(pId, [pUri], True, '', pPayload);
  end;

begin
  L:= TList<TUhRow>.Create;
  try
    Refused('UH-UNC', U('\\host\share\x.pas'), NOT_LOCAL);  // dl:ok hardcoded-absolute-path@1081 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-WEBDAV', U('\\host@SSL\DavWWWRoot\x.hta'), NOT_LOCAL);  // dl:ok hardcoded-absolute-path@0091 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LONG', U('\\?\C:\Projects\x.pas'), NOT_LOCAL);  // dl:ok hardcoded-absolute-path@fbc3 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVICE', U('\\.\pipe\x.pas'), NOT_LOCAL);
    Refused('UH-SLASH', U('//host/share/x.pas'), NOT_LOCAL);  // dl:ok hardcoded-absolute-path@76aa -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-REL', U('Blueprint4.pas'), NOT_LOCAL);
    Refused('UH-ROOTED', U('\Projects\x.pas'), NOT_LOCAL);
    Refused('UH-FWD', U('C:/Projects/x.pas'), NOT_LOCAL);  // dl:ok hardcoded-absolute-path@8491 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-PY', U('C:\Users\x\Downloads\x.py'), 'extension ".py" is not a source file');  // dl:ok hardcoded-absolute-path@d703 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-HTA', U('C:\Users\x\Downloads\x.hta'), 'extension ".hta" is not a source file');  // dl:ok hardcoded-absolute-path@2589 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-EXE', U('C:\Windows\System32\calc.exe'), 'extension ".exe" is not a source file');  // dl:ok hardcoded-absolute-path@7074 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DPROJ', U('C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj'), 'extension ".dproj" is not a source file');  // dl:ok hardcoded-absolute-path@1555 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-NOEXT', U('C:\Projects\x'), 'extension "" is not a source file');  // dl:ok hardcoded-absolute-path@eb2e -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-ADS', U('C:\Projects\a.exe:b.pas'), 'character ":" not allowed after the drive');  // dl:ok hardcoded-absolute-path@afc5 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVNAME', U('C:\Projects\CON.pas'), 'reserved device name "CON"');  // dl:ok hardcoded-absolute-path@dce8 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LF', 'draglint://open?file=C%3A%5Cx.pas%0AC%3A%5Cevil.pas%091&line=1', 'control character in file');
    Refused('UH-TAB', 'draglint://open?file=C%3A%5Cx.pas%095&line=1', 'control character in file');
    Refused('UH-LINELF', 'draglint://open?file=C%3A%5Cx.pas&line=1%0AC%3A%5Cevil.pas', 'control character in line');
    Refused('UH-COLTAB', U(HOSTILE_X, '1', '&col=%09'), 'control character in col');
    Refused('UH-LINEABC', U(HOSTILE_X, 'abc'), 'line is not a number');
    Refused('UH-LINENEG', U(HOSTILE_X, '-3'), 'line is not a number');
    Refused('UH-LINE10', U(HOSTILE_X, '1234567890'), 'line is not a number');
    Refused('UH-COL', U(HOSTILE_X, '1', '&col=x'), 'col is not a number');
    Refused('UH-NOFILE', 'draglint://open?line=1', 'no file= in uri');
    Refused('UH-NOQUERY', 'draglint://open', 'no file= in uri');
    Refused('UH-SCHEME', 'file:///C:/x.pas', 'not a draglint uri');
    Refused('UH-BLANK', '   ', 'no uri given');
    Refused('UH-DPK', U('C:\Projects\x.dpk'), 'extension ".dpk" is not a source file');  // dl:ok hardcoded-absolute-path@8bf3 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-TRAILDOT', U('C:\Projects\x.hta.'), 'extension "." is not a source file');  // dl:ok hardcoded-absolute-path@48ea -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-TRAILSP', U('C:\Projects\x.hta '), 'extension ".hta " is not a source file');  // dl:ok hardcoded-absolute-path@53e2 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-SEGDOT', U('C:\Projects\dir.\x.pas'), 'a path segment ends in a dot or a space');  // dl:ok hardcoded-absolute-path@fa37 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-SEGSP', U('C:\Projects\dir \x.pas'), 'a path segment ends in a dot or a space');  // dl:ok hardcoded-absolute-path@1fd1 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-STREAM', U('C:\Projects\x.pas::$DATA'), 'character ":" not allowed after the drive');  // dl:ok hardcoded-absolute-path@4433 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-UDIGLINE', U(HOSTILE_X, '%D9%A1%D9%A2'), 'line is not a number');
    Refused('UH-UDIGCOL', U(HOSTILE_X, '1', '&col=%D9%A1'), 'col is not a number');
    Refused('UH-DUPFILE', 'draglint://open?file=C%3A%5CP%5Ca.pas&line=1&file=%5C%5Chost%5Cx.pas', 'duplicate file= in uri');
    Refused('UH-DUPFILE2', 'draglint://open?file=%5C%5Chost%5Cx.pas&line=1&file=C%3A%5CP%5Ca.pas', 'duplicate file= in uri');
    Refused('UH-DUPLINE', 'draglint://open?file=C%3A%5CP%5Ca.pas&line=1&line=2', 'duplicate line= in uri');
    Refused('UH-DUPCASE', 'draglint://open?file=C%3A%5CP%5Ca.pas&line=1&LINE=2', 'duplicate line= in uri');
    Refused('UH-KELVIN', 'draglint://open?file=%E2%84%AA%3A%5CP%5Cx.pas&line=1', NOT_LOCAL);
    Refused('UH-KELVIN-CODE', U(KELVIN + ':\x.pas'), NOT_LOCAL);
    Refused('UH-DOTTEDI', 'draglint://open?file=%C4%B0%3A%5CP%5Cx.pas&line=1', NOT_LOCAL);
    Refused('UH-COMSUP1', U('C:\P\COM' + SUP1 + '.pas'), 'reserved device name "COM' + SUP1 + '"');  // dl:ok hardcoded-absolute-path@454e -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-COMSUP2', U('C:\P\COM' + SUP2 + '.pas'), 'reserved device name "COM' + SUP2 + '"');  // dl:ok hardcoded-absolute-path@7f03 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LPTSUP3', U('C:\P\lpt' + SUP3 + '.pas'), 'reserved device name "lpt' + SUP3 + '"');  // dl:ok hardcoded-absolute-path@4b93 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LPTSUP1', U('C:\P\LPT' + SUP1 + '\x.pas'), 'reserved device name "LPT' + SUP1 + '"');  // dl:ok hardcoded-absolute-path@06c1 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-COM1', U('C:\P\COM1.pas'), 'reserved device name "COM1"');  // dl:ok hardcoded-absolute-path@472a -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LONGS', U('C:\P\x.pa' + LONGS), 'extension ".pa' + LONGS + '" is not a source file');  // dl:ok hardcoded-absolute-path@1c49 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVMULTIDOT', U('C:\P\CON.x.pas'), 'reserved device name "CON"');  // dl:ok hardcoded-absolute-path@fb3c -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVSPACE', U('C:\P\NUL .pas'), 'reserved device name "NUL"');  // dl:ok hardcoded-absolute-path@7ac9 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-COM0', U('C:\P\COM0.pas'), 'reserved device name "COM0"');  // dl:ok hardcoded-absolute-path@22a0 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LPT0', U('C:\P\lpt0.pas'), 'reserved device name "lpt0"');  // dl:ok hardcoded-absolute-path@a333 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-LPT0-DIR', U('C:\P\LPT0\x.pas'), 'reserved device name "LPT0"');  // dl:ok hardcoded-absolute-path@92ed -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVFOLD', U('C:\P\CON' + IDOT + 'N$.pas'), 'reserved device name "CON' + IDOT + 'N$"');  // dl:ok hardcoded-absolute-path@d08c -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-DEVFOLD-DIR', U('C:\P\con' + INODOT + 'n$\x.pas'), 'reserved device name "con' + INODOT + 'n$"');  // dl:ok hardcoded-absolute-path@6eeb -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Refused('UH-KEY-NONASCII', 'draglint://open?file=C%3A%5CP%5Ca.pas&line=1&F' + IDOT + 'LE=%5C%5Chost%5Cx.pas', 'non-ascii key in uri');
    Refused('UH-KEY-KELVIN', 'draglint://open?' + KELVIN + '=1&file=C%3A%5CP%5Ca.pas', 'non-ascii key in uri');

    Accepted('UH-GOOD', U('C:\Projects\DB\ORM3\CLIENT\Blueprint4.pas', '681'), 'C:\Projects\DB\ORM3\CLIENT\Blueprint4.pas<TAB>681<LF>');  // dl:ok hardcoded-absolute-path@d660 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-COL', U(GOOD_A, '12', '&col=5'), 'C:\P\a.pas<TAB>12<TAB>5<LF>');  // dl:ok hardcoded-absolute-path@253c -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-LINE0', U(GOOD_A, '0'), 'C:\P\a.pas<TAB>1<LF>');  // dl:ok hardcoded-absolute-path@b2db -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-NOLINE', 'draglint://open?file=C%3A%5CP%5Ca.pas', 'C:\P\a.pas<TAB>1<LF>');  // dl:ok hardcoded-absolute-path@0d41 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-EMPTYLINE', U(GOOD_A, ''), 'C:\P\a.pas<TAB>1<LF>');  // dl:ok hardcoded-absolute-path@f990 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-SLASHEND', U(GOOD_A, '3') + '/', 'C:\P\a.pas<TAB>3<LF>');  // dl:ok hardcoded-absolute-path@050d -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-TRIM', ' ' + U(GOOD_A, '3') + '//  ', 'C:\P\a.pas<TAB>3<LF>');  // dl:ok hardcoded-absolute-path@f473 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-CASE', 'DragLint://OPEN?FILE=C%3A%5CP%5Ca.pas&Line=4', 'C:\P\a.pas<TAB>4<LF>');  // dl:ok hardcoded-absolute-path@9e6a -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-HOSTJUNK', 'draglint://whatever?file=C%3A%5CP%5Ca.pas&line=2&junk&=x&z=', 'C:\P\a.pas<TAB>2<LF>');  // dl:ok hardcoded-absolute-path@c0dc -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-PLUS', 'draglint://open?file=C%3A%5CP%5Ca+b.pas&line=2', 'C:\P\a+b.pas<TAB>2<LF>');  // dl:ok hardcoded-absolute-path@f482 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-DECODE-ONCE', 'draglint://open?file=C%3A%5CP%5C%2541.pas&line=2', 'C:\P\%41.pas<TAB>2<LF>');  // dl:ok hardcoded-absolute-path@3a22 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-BADUTF8', 'draglint://open?file=C%3A%5CP%5Cx%FF.pas&line=2', 'C:\P\x%FF.pas<TAB>2<LF>');  // dl:ok hardcoded-absolute-path@f227 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-EMPTYCOL', U(GOOD_A, '7', '&col='), 'C:\P\a.pas<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@5146 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-dfm', U('C:\P\a.dfm', '7'), 'C:\P\a.dfm<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@5f09 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-dpr', U('C:\P\a.dpr', '7'), 'C:\P\a.dpr<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@067c -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-inc', U('C:\P\a.inc', '7'), 'C:\P\a.inc<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@0c79 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-SQL', U('C:\DB\SQL\MS1.SQL', '7'), 'C:\DB\SQL\MS1.SQL<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@166b -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-fmx', U('C:\P\a.fmx', '7'), 'C:\P\a.fmx<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@2520 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-GOOD-EXT-PAS', U('C:\P\A.PAS', '7'), 'C:\P\A.PAS<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@7e73 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-KEY-PCT', 'draglint://open?file=C%3A%5CP%5Ca.pas&line=1&F%C4%B0LE=%5C%5Chost%5Cx.pas', 'C:\P\a.pas<TAB>1<LF>');  // dl:ok hardcoded-absolute-path@3986 -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened
    Accepted('UH-NOTCON', U('C:\P\Console.pas', '7'), 'C:\P\Console.pas<TAB>7<LF>');  // dl:ok hardcoded-absolute-path@9bec -- REVIEWED 2026-12-23 PS25-12: hostile / good draglint:// case data copied from the runner UH-* table; validated by the handler in what-if mode, never opened

    Add('UH-NOARG', [], False, 'expected exactly one argument, the draglint:// uri (got 0)', '');
    Add('UH-TWOARGS', [U(GOOD_A), 'second'], False, 'expected exactly one argument, the draglint:// uri (got 2)', '');
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function IsKnownStricter(const pId: string): Boolean;
begin
  Result:= False;
  for var S: string in KNOWN_STRICTER do
  begin
    if Same(S, pId) then
    begin
      Exit(True);
    end;
  end;
end;

function Ids: TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var All: TArray<TUhRow>:= Rows;
    for var R: TUhRow in All do
    begin
      L.Add(R.Id);
    end;
    L.AddRange(['SEC-1', 'SEC-1-LOG', 'UH-LOGCAP', 'UH-GUI']);
    for var R: TUhRow in All do
    begin
      L.Add('PARITY-' + R.Id);
    end;
    L.AddRange(['PARITY-SEC-1', 'PARITY-SEC-1-NOFILE', 'UH-REALLOG']);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>Each argument in double quotes, joined by blanks (the runner's Format-RawArgs).</summary>
function RawArgs(const pArgv: TArray<string>): string;
begin
  var Quoted: TArray<string>:= nil;
  for var A: string in pArgv do
  begin
    if A.Contains('"') then
    begin
      raise EArgumentException.Create('row argument holds a double quote: ' + A);
    end;
    Quoted:= Quoted + ['"' + A + '"'];
  end;
  Result:= string.Join(' ', Quoted);
end;

function LogLines(const pPath: string): TArray<string>;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllLines(pPath, TEncoding.UTF8) else nil;
end;

function WhatIf(const pLines: TArray<string>): TUhWhatIf;
begin
  Result:= Default(TUhWhatIf);
  var Hits: Integer:= 0;
  var Hit: TMatch;
  var Re: TRegEx:= TRegEx.Create(WHATIF_RX, [roIgnoreCase]);
  for var S: string in pLines do
  begin
    var M: TMatch:= Re.Match(S);
    if M.Success then
    begin
      Inc(Hits);
      Hit:= M;
    end;
  end;
  if Hits <> 1 then
  begin
    Exit;
  end;
  Result.Found:= True;
  Result.Ok:= Same(Hit.Groups[1].Value, '1');
  Result.Reason:= Hit.Groups[2].Value;
  Result.Payload:= Hit.Groups[3].Value;
end;

/// <summary>Sets (pValue non-empty) or removes (pValue empty) one variable of this process's environment; children inherit it.</summary>
procedure SetEnv(const pName, pValue: string);
begin
  var Ok: Boolean:= if pValue = '' then SetEnvironmentVariable(PChar(pName), nil) else SetEnvironmentVariable(PChar(pName), PChar(pValue));
  if (not Ok) and (GetLastError <> ERROR_ENVVAR_NOT_FOUND) then
  begin
    RaiseLastOSError;
  end;
end;

function RealLogSize(const pPath: string): Int64;
begin
  Result:= if (pPath <> '') and TFile.Exists(pPath) then TFile.GetSize(pPath) else -1;
end;

constructor TUhRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FExe:= UhHandlerExe;
  FWork:= TDLWorkDir.New('ps2512uri');
  FLog:= TPath.Combine(FWork, 'uri-handler.log');
  FEvilDir:= TPath.Combine(FWork, 'sandbox-SEC-1\Startup');
end;

destructor TUhRun.Destroy;
begin
  TDLWorkDir.Drop(FWork);
  inherited Destroy;
end;

procedure TUhRun.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TUhRun.Invoke(const pRaw, pLogFile: string): TUhRes;
begin
  var Before: Integer:= Length(LogLines(pLogFile));
  var Cmd: string:= if pRaw = '' then '"' + FExe + '"' else '"' + FExe + '" ' + pRaw;
  UniqueString(Cmd);
  var SI: TStartupInfo:= Default(TStartupInfo);
  SI.cb:= SizeOf(SI);
  var Proc: TProcessInformation:= Default(TProcessInformation);
  { the RAW command line is the point (SEC-1); the program itself is the resolved handler path in lpApplicationName }
  if not CreateProcess(PChar(FExe), PChar(Cmd), nil, nil, False, 0, nil, nil, SI, Proc) then  // dl:ok taint-command-injection@432b -- REVIEWED 2026-12-23 PS25-12: test harness; lpApplicationName is the tester own handler build, the raw argument text is the case table (SEC-1 needs it unescaped)
  begin
    RaiseLastOSError;
  end;
  TDLProcess.NoteSpawn;
  try
    if WaitForSingleObject(Proc.hProcess, WAIT_MS) <> WAIT_OBJECT_0 then
    begin
      TerminateProcess(Proc.hProcess, 1);
      raise EOSError.Create('drag-lint-open.exe did not exit in 20 s: ' + pRaw);
    end;
    Result.ExitCode:= 0;
    Win32Check(GetExitCodeProcess(Proc.hProcess, Result.ExitCode));
  finally
    CloseHandle(Proc.hThread);
    CloseHandle(Proc.hProcess);
  end;
  var All: TArray<string>:= LogLines(pLogFile);
  Result.Log:= Copy(All, Before, Length(All) - Before);
end;

procedure TUhRun.SecTable(const pTable: TArray<TUhRow>; pVerdicts: TDictionary<string, TUhWhatIf>);
begin
  var StampRe: TRegEx:= TRegEx.Create(STAMP_RX, [roIgnoreCase]);
  var ResolvedRe: TRegEx:= TRegEx.Create(STAMP_RX + 'resolved: file=', [roIgnoreCase]);
  for var Row: TUhRow in pTable do
  begin
    var R: TUhRes:= Invoke(RawArgs(Row.Argv), FLog);
    var W: TUhWhatIf:= WhatIf(R.Log);
    pVerdicts.AddOrSetValue(Row.Id, W);
    var WantExit: Integer:= if Row.Ok then 0 else EXIT_REFUSED;
    var AllStamped: Boolean:= True;
    var Verdict: Integer:= 0;
    for var S: string in R.Log do
    begin
      var IsStamped: Boolean:= StampRe.IsMatch(S);
      AllStamped:= AllStamped and IsStamped;
      var Hit: Boolean:= if Row.Ok then ResolvedRe.IsMatch(S) else Same(Copy(S, STAMP_LEN + 1, MaxInt), 'rejected: ' + Row.Reason);
      if IsStamped and Hit then
      begin
        Inc(Verdict);
      end;
    end;
    var Got: string:= if W.Found then
      Format('exit=%d ok=%d reason=[%s] payload=[%s]', [R.ExitCode, Ord(W.Ok), W.Reason, W.Payload])
    else
      Format('exit=%d (no single whatif line; log: %s)', [R.ExitCode, string.Join(' | ', R.Log)]);
    var Want: string:= Format('exit=%d ok=%d reason=[%s] payload=[%s]', [WantExit, Ord(Row.Ok), Row.Reason, Row.Payload]);
    var Ok: Boolean:= Same(Got, Want) and (Verdict = 1) and AllStamped;
    Chk(Row.Id, Ok, if Ok then '' else Format('want %s; got %s; verdict-line=%s stamped=%s', [Want, Got, BoolToStr(Verdict = 1, True), BoolToStr(AllStamped, True)]));
  end;
end;

function TUhRun.SecInjection(const pKeepLad: string): Cardinal;
begin
  { The registry runs "<exe>" "%1" with %1 substituted RAW; the child sees a sandboxed LOCALAPPDATA and no
    DRAGLINT_URI_TEST_LOG, so its FIXED log path lands in the sandbox -- the only file it may write. }
  var Sb: string:= TPath.Combine(FWork, 'sandbox-SEC-1');
  var Lad: string:= TPath.Combine(Sb, 'lad');
  TDirectory.CreateDirectory(Lad);
  var Inj: string:= 'draglint://open?file=C%3A%5Cx.pas" -LogPath "' + TPath.Combine(FEvilDir, 'a.cmd');
  var SbLog: string:= TPath.Combine(Lad, 'drag-lint\logs\uri-handler.log');
  var Sec: TUhRes;
  SetEnv(ENV_LAD, Lad);
  SetEnv(ENV_LOG, '');
  try
    Sec:= Invoke('"' + Inj + '"', SbLog);
  finally
    SetEnv(ENV_LAD, pKeepLad);
    SetEnv(ENV_LOG, FLog);
  end;
  var Extra: TArray<string>:= nil;
  for var F: string in TDirectory.GetFiles(Sb, '*', TSearchOption.soAllDirectories) do
  begin
    if not SameText(F, SbLog) then
    begin
      Extra:= Extra + [F];
    end;
  end;
  var Sec1: string:= Format('exit=%d extra-files=%s startup-dir=%s', [Sec.ExitCode, string.Join(',', Extra), BoolToStr(TDirectory.Exists(FEvilDir), True)]);
  Chk('SEC-1', Same(Sec1, 'exit=2 extra-files= startup-dir=False'), Sec1);
  var Named: Integer:= 0;
  for var S: string in Sec.Log do
  begin
    if S.EndsWith('rejected: expected exactly one argument, the draglint:// uri (got 3)', True) then
    begin
      Inc(Named);
    end;
  end;
  Chk('SEC-1-LOG', Named = 1, 'the sandbox log names the reason (got 3)');
  Result:= Sec.ExitCode;
end;

procedure TUhRun.SecLogCap;
begin
  var Big: string:= 'draglint://open?file=' + StringOfChar('a', BIG_LEN);
  var R1: TUhRes:= Invoke('"' + Big + '"', FLog);
  var R2: TUhRes:= Invoke('"' + Big + '" "second"', FLog);
  var Added: TArray<string>:= R1.Log + R2.Log;
  var Longest: Integer:= 0;
  var Marked: Integer:= 0;
  var MarkRe: TRegEx:= TRegEx.Create('\.\.\.\(\+\d+ chars\)', [roIgnoreCase]);
  for var S: string in Added do
  begin
    Longest:= Max(Longest, S.Length);
    if MarkRe.IsMatch(S) then
    begin
      Inc(Marked);
    end;
  end;
  var Cap: string:= Format('lines=%d longest<=600=%s marked=%d exits=%d,%d', [Length(Added), BoolToStr(Longest <= LOG_CAP, True), Marked, R1.ExitCode, R2.ExitCode]);
  Chk('UH-LOGCAP', Same(Cap, 'lines=6 longest<=600=True marked=2 exits=2,2'), Cap);
end;

procedure TUhRun.SecGui;
begin
  var B: TBytes:= TFile.ReadAllBytes(FExe);  // dl:ok taint-path-traversal@55ee -- REVIEWED 2026-12-23 PS25-12: test harness; the path is the tester own handler build (DLTESTER_URI_HANDLER_EXE or this tree), no untrusted input
  var Pe: Integer:= PInteger(@B[PE_HEADER_AT])^;
  var Subsystem: Word:= PWord(@B[Pe + PE_SUBSYSTEM_AT])^;
  Chk('UH-GUI', Subsystem = SUBSYSTEM_GUI, Format('PE optional-header Subsystem=%d (2 = WINDOWS_GUI, 3 = console)', [Subsystem]));
end;

procedure TUhRun.SecParity(const pTable: TArray<TUhRow>; pVerdicts: TDictionary<string, TUhWhatIf>; pSecExit: Cardinal);
begin
  { the script's verdict, frozen from its last green parity run (2026-10-14): the row's own Ok and Payload,
    except the KNOWN_STRICTER rows, which the script accepted }
  for var Row: TUhRow in pTable do
  begin
    var Stricter: Boolean:= IsKnownStricter(Row.Id);
    var SOk: Boolean:= Row.Ok or Stricter;
    var SPay: string:= if Row.Ok then Row.Payload else '';
    var E: TUhWhatIf;
    if not pVerdicts.TryGetValue(Row.Id, E) then
    begin
      E:= Default(TUhWhatIf);
    end;
    var EOk: Boolean:= E.Found and E.Ok;
    var EPay: string:= if E.Found then E.Payload else '';
    if Stricter then
    begin
      Chk('PARITY-' + Row.Id, (not EOk) and SOk, Format('known-stricter: exe ok=%s, script ok=%s (want exe refuses, script accepted)', [BoolToStr(EOk, True), BoolToStr(SOk, True)]));
    end
    else
    begin
      { the runner's PARITY-NEVER-LOOSER (exe accepts, script refused) can only fire when this check fails }
      var Agree: Boolean:= (EOk = SOk) and Same(EPay, SPay);
      Chk('PARITY-' + Row.Id, Agree, if Agree then '' else Format('exe ok=%s payload=[%s]; script(golden) ok=%s payload=[%s]', [BoolToStr(EOk, True), EPay, BoolToStr(SOk, True), SPay]));
    end;
  end;
  { SEC-1: the script, run as its registration ran it, refused the injected %1 with exit 2 (frozen) }
  Chk('PARITY-SEC-1', pSecExit <> 0, Format('script(golden) exit=2, exe exit=%d (both refuse)', [pSecExit]));
  Chk('PARITY-SEC-1-NOFILE', not TDirectory.Exists(FEvilDir), 'nothing at the injected path');
end;

procedure TUhRun.Run;
begin
  var KeepLad: string:= GetEnvironmentVariable(ENV_LAD);
  var RealLog: string:= if KeepLad = '' then '' else TPath.Combine(KeepLad, 'drag-lint\logs\uri-handler.log');
  var RealBefore: Int64:= RealLogSize(RealLog);
  var KeepWhatIf: string:= GetEnvironmentVariable(ENV_WHATIF);
  var KeepLog: string:= GetEnvironmentVariable(ENV_LOG);
  var KeepTimeout: string:= GetEnvironmentVariable(ENV_TIMEOUT);
  SetEnv(ENV_WHATIF, '1');
  SetEnv(ENV_LOG, FLog);
  SetEnv(ENV_TIMEOUT, '');
  try
    var Table: TArray<TUhRow>:= Rows;
    var Verdicts: TDictionary<string, TUhWhatIf>:= TDictionary<string, TUhWhatIf>.Create;
    try
      SecTable(Table, Verdicts);
      var SecExit: Cardinal:= SecInjection(KeepLad);
      SecLogCap;
      SecGui;
      SecParity(Table, Verdicts, SecExit);
      var RealAfter: Int64:= RealLogSize(RealLog);
      Chk('UH-REALLOG', RealAfter = RealBefore, Format('real uri-handler.log bytes before=%d after=%d (-1 = absent)', [RealBefore, RealAfter]));
    finally
      Verdicts.Free;
    end;
  finally
    SetEnv(ENV_LAD, KeepLad);
    SetEnv(ENV_WHATIF, KeepWhatIf);
    SetEnv(ENV_LOG, KeepLog);
    SetEnv(ENV_TIMEOUT, KeepTimeout);
  end;
end;

procedure TDLPs2512UriHandlerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Run: TUhRun:= TUhRun.Create(FRec);
  try
    Run.Run;
  finally
    Run.Free;
  end;
end;

procedure TDLPs2512UriHandlerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2512UriHandlerTest.TPs2512UriHandlerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2512UriHandlerCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2512UriHandlerTest);

end.
