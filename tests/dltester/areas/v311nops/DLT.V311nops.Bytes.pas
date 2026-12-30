unit DLT.V311nops.Bytes;

/// <summary>The byte rule of the source files: CRLF line ends, 7-bit ASCII, no byte order mark, no stray control byte.</summary>
/// <remarks>Why a test looks at the bytes: a scripted edit that turns CRLF into LF is invisible in a diff (git normalises when it
/// commits), the compiler accepts it, and every other test stays green. The rule is the one .gitattributes declares (text eol=crlf),
/// so there is no list of exempt files beyond the fixtures whose bytes are their content.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>One answer of the guard.</summary>
  TByteCheck = record
    /// <summary>What was asked.</summary>
    Name: string;
    /// <summary>True = as it must be.</summary>
    Ok: Boolean;
    /// <summary>Count and the files that break the rule.</summary>
    Detail: string;
  end;

  /// <summary>Looks at every source file of one tree.</summary>
  /// <remarks>Reads files and asks git which of them it knows; writes nothing. A file git does not know is a warning, not a failure.</remarks>
  TByteGuard = class
  strict private
    FChecks: TList<TByteCheck>;
    FKnown: TDictionary<string, Boolean>;
    FOffenders: array[0..4] of TList<string>;
    FRoot: string;
    FScanned: Integer;
    FWarnings: TList<string>;
    procedure Attributes;
    procedure Exemptions;
    procedure Folders;
    procedure Look(const pPath: string);
    procedure ReadKnown;
    procedure Say(const pName: string; pOk: Boolean; const pDetail: string);
  public
    /// <summary>Scans the tree.</summary>
    /// <param name="pRoot">Folder of the tree, with or without a backslash at the end.</param>
    constructor Create(const pRoot: string);
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>The names of all checks, in their order.</summary>
    /// <returns>The names; the same for every tree.</returns>
    class function Names: TArray<string>; static;
    /// <summary>One answer.</summary>
    /// <param name="pName">Name of the check.</param>
    /// <returns>The answer; a name that was not asked gives a failed one.</returns>
    function Find(const pName: string): TByteCheck;
    /// <summary>The names of the checks that failed.</summary>
    /// <returns>Names joined by a bar; '' = the tree is clean.</returns>
    function Failed: string;
    /// <summary>Files git does not know that break the rule: to repair before they are added.</summary>
    /// <returns>Paths joined by commas.</returns>
    function Warnings: string;
    /// <summary>How many files were read.</summary>
    /// <returns>The count.</returns>
    property Scanned: Integer read FScanned;
  end;

const
  /// <summary>Fixtures whose bytes break the rule on purpose, each with the test that needs it.</summary>
  EXEMPT_FILES: array[0..4, 0..1] of string = (
    ('tests/preprocess/fixtures/bom_main.pas', 'DLT.Misc.Bom: the file starts with EF BB BF and the preprocessor blanks those bytes without moving an offset'),
    ('tests/fixtures/dfm-nonascii/FormAnsi.dfm', 'DLT.D2b1.DfmNonasciiIdentifier: Windows-1252 without a mark, a component name with the byte DC'),
    ('tests/fixtures/dfm-nonascii/FormAnsi.pas', 'DLT.D2b1.DfmNonasciiIdentifier: the unit that declares that component'),
    ('tests/fixtures/dfm-nonascii/FormUtf8.dfm', 'DLT.D2b1.DfmNonasciiIdentifier: UTF-8 with a mark, a German and a Cyrillic component name'),
    ('tests/fixtures/dfm-nonascii/FormUtf8.pas', 'DLT.D2b1.DfmNonasciiIdentifier: the unit that declares them'));
  /// <summary>The check that finds LF without CR.</summary>
  CHECK_LF = 'no file has a lone LF';
  /// <summary>The check that finds control bytes.</summary>
  CHECK_CONTROL = 'no stray C0 control byte (anything under 32 that is not TAB/CR/LF)';
  /// <summary>The check that finds CR without LF.</summary>
  CHECK_CR = 'no bare CR (a CR not followed by LF)';
  /// <summary>The check that finds byte order marks.</summary>
  CHECK_MARK = 'no BOM in any source file';
  /// <summary>The check that finds bytes above 127.</summary>
  CHECK_HIGH = 'no byte >127 in any source file';
  /// <summary>The check that at least one file was read.</summary>
  CHECK_SCANNED = 'files scanned';
  /// <summary>The check that every exempt fixture is there.</summary>
  CHECK_EXEMPT = 'every deliberate-violation exemption names a file that exists';
  /// <summary>The check that the rules of git are there.</summary>
  CHECK_ATTRIBUTES = '.gitattributes present';
  /// <summary>The check that git declares some extension CRLF.</summary>
  CHECK_DECLARED = 'declared eol=crlf extensions parsed from .gitattributes';
  /// <summary>The check that every such extension is scanned.</summary>
  CHECK_ACCOUNTED = 'every declared eol=crlf extension is scanned or excluded with a reason';
  /// <summary>The check that folders with source files were found.</summary>
  CHECK_FOLDERS = 'top-level directories holding scannable files enumerated';
  /// <summary>The check that every such folder is scanned.</summary>
  CHECK_COVERED = 'every directory holding scannable files is scanned or excluded with a reason';
  /// <summary>The check of one extension in .gitattributes; %s = the extension with its dot.</summary>
  CHECK_EXT = '.gitattributes still declares *%s text eol=crlf';

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Process;

type
  TOffence = (ofLineFeed, ofControl, ofReturn, ofMark, ofHigh);

const
  LINE_FEED = 10;
  CARRIAGE_RETURN = 13;
  { extension, folders }
  SCANNED_FOLDERS: array[0..8, 0..1] of string = (
    ('.ps1', 'src,tests,build,stats,tools,charts,installer,WWW,sdk'),
    ('.pas', 'src,tests,build,tools,circular-demo,sdk,demos'),
    ('.dpr', 'src,tests,build,tools,circular-demo,sdk,demos'),
    ('.dpk', 'src,tests,build,tools'),
    ('.dfm', 'src,tests,build,tools,demos'),
    ('.inc', 'src,tests,build,tools'),
    ('.bat', 'src,tests,build,tools'),
    ('.cmd', 'src,tests,build,tools'),
    ('.rules', 'convrules,src,tests,tools'));
  { folders with source files that are left out, with the reason }
  LEFT_OUT: array[0..4, 0..1] of string = (
    ('docs', 'docs\examples holds reproductions from outside; their bytes are part of the reproduction'),
    ('third_party', 'code of other projects (delphi-tree-sitter): another line end would be a difference from its source in every update'),
    ('scratchpad', 'not in git: work files'),
    ('editors', 'only node_modules has such a file; npm writes it again with every install'),
    ('', 'the root holds delivered .bat files beside work files of a developer that git ignores'));
  CHECK_OF: array[TOffence] of string = (CHECK_LF, CHECK_CONTROL, CHECK_CR, CHECK_MARK, CHECK_HIGH);
  MARK_BYTES = 3;
  LIST_LIMIT = 40;
  GIT_MS = 120_000;

function IsUtf8Mark(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) >= MARK_BYTES) and (pBytes[0] = $EF) and (pBytes[1] = $BB) and (pBytes[2] = $BF);
end;

function IsUtf16Mark(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) >= 2) and (((pBytes[0] = $FF) and (pBytes[1] = $FE)) or ((pBytes[0] = $FE) and (pBytes[1] = $FF)));
end;

{ How often each offence stands in the bytes. }
procedure CountOffences(const pBytes: TBytes; out pCounts: array of Integer);
begin
  for var I: Integer:= 0 to High(pCounts) do pCounts[I]:= 0;
  for var I: Integer:= 0 to High(pBytes) do
    case pBytes[I] of
      CARRIAGE_RETURN: if (I = High(pBytes)) or (pBytes[I + 1] <> LINE_FEED) then Inc(pCounts[Ord(ofReturn)]);
      LINE_FEED: if (I = 0) or (pBytes[I - 1] <> CARRIAGE_RETURN) then Inc(pCounts[Ord(ofLineFeed)]);
      9: ;
      0..8, 11..12, 14..31: Inc(pCounts[Ord(ofControl)]);
      128..255: Inc(pCounts[Ord(ofHigh)]);
    end;
  pCounts[Ord(ofMark)]:= Ord(IsUtf8Mark(pBytes) or IsUtf16Mark(pBytes));
  { the mark is told once, as a mark }
  if (pCounts[Ord(ofMark)] = 1) and (pCounts[Ord(ofHigh)] <= MARK_BYTES) then pCounts[Ord(ofHigh)]:= 0;
end;

class function TByteGuard.Names: TArray<string>;
begin
  Result:= [CHECK_EXEMPT, CHECK_SCANNED, CHECK_LF, CHECK_CONTROL, CHECK_CR, CHECK_MARK, CHECK_HIGH, CHECK_ATTRIBUTES];
  for var I: Integer:= 0 to High(SCANNED_FOLDERS) do Result:= Result + [Format(CHECK_EXT, [SCANNED_FOLDERS[I, 0]])];
  Result:= Result + [CHECK_DECLARED, CHECK_ACCOUNTED, CHECK_FOLDERS, CHECK_COVERED];
end;

constructor TByteGuard.Create(const pRoot: string);
begin
  inherited Create;
  FRoot:= ExcludeTrailingPathDelimiter(ExpandFileName(pRoot));
  FChecks:= TList<TByteCheck>.Create;
  FKnown:= TDictionary<string, Boolean>.Create;
  FWarnings:= TList<string>.Create;
  for var I: Integer:= 0 to High(FOffenders) do FOffenders[I]:= TList<string>.Create;
  ReadKnown;
  Exemptions;
  for var I: Integer:= 0 to High(SCANNED_FOLDERS) do
    for var Folder: string in SCANNED_FOLDERS[I, 1].Split([',']) do
      if TDirectory.Exists(TPath.Combine(FRoot, Folder)) then
        for var F: string in TDirectory.GetFiles(TPath.Combine(FRoot, Folder), '*' + SCANNED_FOLDERS[I, 0], TSearchOption.soAllDirectories) do
          if SameText(TPath.GetExtension(F), SCANNED_FOLDERS[I, 0]) then Look(F);
  Say(CHECK_SCANNED, FScanned > 0, FScanned.ToString);
  for var O: TOffence:= Low(TOffence) to High(TOffence) do
    Say(CHECK_OF[O], FOffenders[Ord(O)].Count = 0, Format('%d file(s): %s', [FOffenders[Ord(O)].Count, string.Join(', ', Copy(FOffenders[Ord(O)].ToArray, 0, LIST_LIMIT))]));
  Attributes;
  Folders;
end;

destructor TByteGuard.Destroy;
begin
  for var I: Integer:= 0 to High(FOffenders) do FOffenders[I].Free;
  FWarnings.Free;
  FKnown.Free;
  FChecks.Free;
  inherited;
end;

procedure TByteGuard.Say(const pName: string; pOk: Boolean; const pDetail: string);
begin
  var C: TByteCheck;
  C.Name:= pName;
  C.Ok:= pOk;
  C.Detail:= pDetail;
  FChecks.Add(C);
end;

procedure TByteGuard.ReadKnown;
begin
  { outside a repository every file counts }
  var Git: string:= FileSearch('git.exe', GetEnvironmentVariable('PATH'));
  if Git = '' then Exit;
  var R: TDLProcResult:= TDLProcess.Run(Git, ['-C', FRoot, '-c', 'core.quotepath=off', 'ls-files'], FRoot, GIT_MS);
  if R.ExitCode <> 0 then Exit;
  for var Line: string in R.StdOut.Split([#10]) do
    if Line.Trim <> '' then FKnown.AddOrSetValue(Line.Trim.ToLower, True);
end;

procedure TByteGuard.Exemptions;
begin
  var Missing: string:= '';
  for var I: Integer:= 0 to High(EXEMPT_FILES) do
    if not TFile.Exists(TPath.Combine(FRoot, EXEMPT_FILES[I, 0].Replace('/', '\'))) then Missing:= Missing + EXEMPT_FILES[I, 0] + ' ';
  Say(CHECK_EXEMPT, Missing = '', if Missing = '' then Format('%d exemption(s)', [Length(EXEMPT_FILES)]) else 'missing: ' + Missing);
end;

procedure TByteGuard.Look(const pPath: string);
var
  Counts: array[0..Ord(High(TOffence))] of Integer;
begin
  Inc(FScanned);
  var Rel: string:= pPath.Substring(Length(FRoot) + 1).Replace('\', '/');
  for var I: Integer:= 0 to High(EXEMPT_FILES) do
    if SameText(Rel, EXEMPT_FILES[I, 0]) then Exit;
  CountOffences(TFile.ReadAllBytes(pPath), Counts);
  var Sum: Integer:= 0;
  for var N: Integer in Counts do Inc(Sum, N);
  if Sum = 0 then Exit;
  if (FKnown.Count > 0) and not FKnown.ContainsKey(Rel.ToLower) then
  begin
    FWarnings.Add(Rel);
    Exit;
  end;
  for var I: Integer:= 0 to High(Counts) do
    if Counts[I] > 0 then FOffenders[I].Add(Format('%s (%d)', [Rel, Counts[I]]));
end;

procedure TByteGuard.Attributes;
begin
  var Path: string:= TPath.Combine(FRoot, '.gitattributes');
  Say(CHECK_ATTRIBUTES, TFile.Exists(Path), '');
  var Text: string:= if TFile.Exists(Path) then TFile.ReadAllText(Path) else '';
  var Declared: string:= '';
  var Strange: string:= '';
  for var M: TMatch in TRegEx.Matches(Text, '^\*(\.\w+)\s+text\s+eol=crlf', [roMultiLine]) do
  begin
    var Ext: string:= M.Groups[1].Value.ToLower;
    Declared:= Declared + Ext + ' ';
    var Scans: Boolean:= False;
    for var I: Integer:= 0 to High(SCANNED_FOLDERS) do Scans:= Scans or (SCANNED_FOLDERS[I, 0] = Ext);
    if not Scans then Strange:= Strange + Ext + ' ';
  end;
  for var I: Integer:= 0 to High(SCANNED_FOLDERS) do
    Say(Format(CHECK_EXT, [SCANNED_FOLDERS[I, 0]]), MatchText(SCANNED_FOLDERS[I, 0], Declared.Split([' '])), 'declared: ' + Declared);
  Say(CHECK_DECLARED, Declared <> '', Declared);
  Say(CHECK_ACCOUNTED, Strange = '', if Strange = '' then '' else 'not scanned: ' + Strange);
end;

procedure TByteGuard.Folders;

  function HasSource(const pFolder: string; pOption: TSearchOption): Boolean;
  begin
    Result:= False;
    for var F: string in TDirectory.GetFiles(pFolder, '*', pOption) do
      for var I: Integer:= 0 to High(SCANNED_FOLDERS) do
        if SameText(TPath.GetExtension(F), SCANNED_FOLDERS[I, 0]) then Exit(True);
  end;

  function Accounted(const pName: string): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to High(SCANNED_FOLDERS) do Result:= Result or MatchText(pName, SCANNED_FOLDERS[I, 1].Split([',']));
    for var I: Integer:= 0 to High(LEFT_OUT) do Result:= Result or SameText(pName, LEFT_OUT[I, 0]);
  end;

begin
  var Found: string:= '';
  var Strange: string:= '';
  if HasSource(FRoot, TSearchOption.soTopDirectoryOnly) then Found:= '(root) ';
  for var Folder: string in TDirectory.GetDirectories(FRoot) do
  begin
    var Name: string:= TPath.GetFileName(Folder);
    if Name.StartsWith('.') or not HasSource(Folder, TSearchOption.soAllDirectories) then Continue;
    Found:= Found + Name + ' ';
    if not Accounted(Name) then Strange:= Strange + Name + ' ';
  end;
  Say(CHECK_FOLDERS, Found <> '', Found);
  Say(CHECK_COVERED, Strange = '', if Strange = '' then '' else 'nobody looks at: ' + Strange);
end;

function TByteGuard.Find(const pName: string): TByteCheck;
begin
  for var C: TByteCheck in FChecks do
    if C.Name = pName then Exit(C);
  Result.Name:= pName;
  Result.Ok:= False;
  Result.Detail:= 'not asked';
end;

function TByteGuard.Failed: string;
begin
  Result:= '';
  for var C: TByteCheck in FChecks do
    if not C.Ok then Result:= Result + (if Result = '' then '' else ' | ') + C.Name;
end;

function TByteGuard.Warnings: string;
begin
  Result:= string.Join(', ', FWarnings.ToArray);
end;

end.