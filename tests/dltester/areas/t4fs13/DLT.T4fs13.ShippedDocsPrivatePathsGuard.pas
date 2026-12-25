unit DLT.T4fs13.ShippedDocsPrivatePathsGuard;

/// <summary>Twin of run_shipped_docs_private_paths_guard.ps1: no local path, database file, machine name, user profile, e-mail address or password of this machine in a file that SHIPS. The shipped file list is read from the pack itself (the literal Join-Path sources of build\pack-lint-release.ps1, the {#RepoRoot} / {#Books} sources of installer\drag-lint.iss, plus rules\, docs\wiki\*.md, the VS Code readme and WWW\help\dl\index.json when present). POSITIVE CONTROL: the same scanner reports one text per pattern; NEGATIVE CONTROL: the neutral forms stay silent.</summary>
/// <remarks>Twin of run_shipped_docs_private_paths_guard.ps1. 32 checks as the runner (1:1: 10 reported controls, 9 silent controls, 12 list-holds checks, the final scan whose label carries the file count). The last check fails on the worktree exactly as the runner does when a shipped text names C:\Projects\.drag-lint\library-*.sqlite (KNOWN-RED on runner and twin alike). Reads only repo text files. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shipped_docs_private_paths_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13ShippedDocsPrivatePathsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PrivatePathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths;

const
  PrivateNames = 'Micronite\w*|MICRONITE\w*|ORM3[\w-]*|M2022|DMTEST|DataCopy\w*|OCRPDF|Loader2025|TableTools\w*|INSPFLDR';
  KindPath = 'private project path';
  KindUser = 'user profile path';
  KindMachine = 'user / machine name';
  KindDb = 'private database file';
  KindMail = 'e-mail address';
  KindPass = 'password';
  IdScan = 'no private path / database / machine name in * shipped text files';
  { licence texts of other publishers ship word for word, with the addresses of their authors }
  PublisherTexts = 'installer\licenses\lib-';
  HitCap = 40;
  MaxText = 70;
  TextExt: array[0..7] of string = ('.md', '.html', '.rules', '.castlib', '.json', '.scm', '.txt', '.js');
  Musts: array[0..11] of string = ('README.md', 'CHANGELOG.md', 'INSTALL.md', 'docs\AI-USAGE.md', 'docs\converter\convrules-editor-manual.md',
    'docs\PARSING-LAYERS.html', 'convrules\sample.rules', 'convrules\vendor\README.md', 'docs\examples\convrules\casts.castlib', 'rules\README.md',
    'docs\wiki\Wiki-Blocks-Authoring.md', 'installer\drag-lint.starter.json');
  ExtraSources: array[0..6] of string = ('rules\*', 'docs\wiki\*.md', 'editors\vscode\drag-lint\README.md', 'editors\vscode\drag-lint\package.json',
    'editors\vscode\drag-lint\*.js', 'editors\vscode\drag-lint\lib\*.js', 'WWW\help\dl\index.json');
  IdEngine = 'the engine holds no source path and no developer path of the machine that built it';
  IdEngineControl = 'control: a source path inside a program is found';
  ProgramPath = '(?i)[A-Z]:\\(?:[\w .-]+\\)*src\\[\w\\.-]+\.(?:pas|dpr)|[A-Z]:\\Projects\\(?:Delphi-RAG-lint|\.drag-lint)';
  Patterns: array[0..5, 0..1] of string = (
    (KindPath, '(?i)\b[A-Z]:[\\/]+Projects(?>[\\/]+)(?!(MyApp|MyTool|App|Common|YADF|GraphWiz|DelphiAST|DUnitX|FastMM4)\b|tree-sitter-|\.\.\.|<|\*|["''`\s)|]|$)'),
    (KindUser, '(?i)\bUsers(?>[\\/]+)(?!<|you\b|me\b|Public\b|user\b|%|\$|\*|\.\.\.)[a-z]\w+[\\/]'),
    (KindMachine, '\balexanderl\b|\bHTRTEST\b|\bALEX9\b|\bMICDATA_D\b'),
    (KindDb, '(?i)(?<![\w-])(' + PrivateNames + ')\.(sqlite|dlrepo|fdb|gdb)\b|(?i)\bMICRONITEV6A\b'),
    (KindMail, '(?i)\b[A-Z0-9._%+-]+@(?!example\.)[A-Z0-9-]+\.(com|net|org|us|io|ru)\b'),
    (KindPass, '(?i)\b(masterkey|password=(?!\.\.\.|<|\*|hunter2\b|%|\$|["''`;\s)])\w{3,})'));  // dl:ok hardcoded-connection-string@ce06 -- REVIEWED 2026-12-09 DTEST4F: scanner control text for the private-path guard, not a connection the twin opens
  BadControls: array[0..10, 0..1] of string = (
    (KindPath, '"default": "C:\\Projects\\Delphi-RAG-lint\\third_party\\dll-win64\\drag-lint.exe"'),
    (KindPath, 'index --project C:\Projects\DB\X\CLIENT\App.dproj'),
    (KindPath, '"db": "C:\\Projects\\.drag-lint\\library-Win64.sqlite"'),
    (KindPath, 'file: C:/Projects/SomeTool/uA.pas'),
    (KindUser, 'node "C:/Users/somebody/.claude/x.js"'),
    (KindMachine, 'copy to HTRTEST'),
    (KindDb, 'wrote into Micronite2027.sqlite'),
    (KindDb, 'Verified against MICRONITEV6A.FDB'),
    (KindDb, 'ORM3-Interfaces.sqlite'),
    (KindMail, 'write to someone@company.com'),
    (KindPass, 'User=SYSDBA;Password=s3cret'));  // dl:ok hardcoded-connection-string@82f5 -- REVIEWED 2026-12-09 DTEST4F: scanner control text for the private-path guard, not a connection the twin opens
  SilentControls: array[0..8] of string = ('C:\Projects\MyApp\CLIENT\MyApp.dproj', 'C:\Projects\MyTool\_D-RAG\MyTool.sqlite',  // dl:ok hardcoded-absolute-path@ac2e -- REVIEWED 2026-12-09 DTEST4F: path text is fixture or scanner control data, never opened as a path by the twin
    'C:\drag-lint-index\library-Win32.sqlite', 'Measured on ORM3 CLIENT: 14 of 117', 'Micronite, our quality software', 'C:\Users\<you>\AppData',  // dl:ok hardcoded-absolute-path@3281 -- REVIEWED 2026-12-09 DTEST4F: path text is fixture or scanner control data, never opened as a path by the twin
    'Password=...;DriverID=FB', 'C:\Projects\YADF\YADF.dproj', 'a `.fdb` file');  // dl:ok hardcoded-absolute-path@0965 -- REVIEWED 2026-12-09 DTEST4F: path text is fixture or scanner control data, never opened as a path by the twin

type
  THit = record
    Kind: string;
    Line: Integer;
    Text: string;
  end;

function FindPrivate(const pText: string): TArray<THit>;
begin
  Result:= nil;
  for var P: Integer:= 0 to High(Patterns) do
    for var M: TMatch in TRegEx.Matches(pText, Patterns[P, 1]) do
    begin
      var H: THit;
      H.Kind:= Patterns[P, 0];
      H.Line:= Length(pText.Substring(0, M.Index).Split([#10]));
      H.Text:= pText.Substring(M.Index, Min(MaxText, Length(pText) - M.Index)).Split([#10])[0].TrimRight;
      Result:= Result + [H];
    end;
end;

function CountKind(const pHits: TArray<THit>; const pKind: string): Integer;
begin
  Result:= 0;
  for var H: THit in pHits do
    if SameText(H.Kind, pKind) then Inc(Result);
end;

procedure AddIfMissing(pList: TList<string>; const pFull: string);
begin
  for var S: string in pList do
    if SameText(S, pFull) then Exit;
  pList.Add(pFull);
end;

procedure Expand(const pRepo, pRel: string; pInto: TList<string>);
begin
  var P: string:= TPath.GetFullPath(TPath.Combine(pRepo, pRel.Replace('/', '\')));
  if (Pos('*', P) > 0) or (Pos('?', P) > 0) then  // dl:ok pos-for-contains@7193 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner's IndexOf/-like test with the same arms; kept for parity
  begin
    var Dir: string:= ExtractFileDir(P);
    if TDirectory.Exists(Dir) then
      for var F: string in TDirectory.GetFiles(Dir, ExtractFileName(P)) do
        AddIfMissing(pInto, F);
  end
  else if TDirectory.Exists(P) then
  begin
    for var F: string in TDirectory.GetFiles(P) do
      AddIfMissing(pInto, F);
  end
  else if TFile.Exists(P) then
    AddIfMissing(pInto, P);
end;

function HasTextExt(const pFile: string): Boolean;
begin
  Result:= False;
  for var E: string in TextExt do
    if SameText(ExtractFileExt(pFile), E) then Exit(True);
end;

{ Program strings are ANSI or UTF-16; dropping the zero bytes makes both readable. }
function ProgramPaths(const pBytes: TBytes): string;
begin
  var Found: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(TEncoding.ANSI.GetString(pBytes).Replace(#0, ''), ProgramPath) do
    Found:= Found + [#13#10'  ' + M.Value];
  Result:= string.Join('', Found);
end;

function ShippedFiles(const pRepo: string): TArray<string>;
begin
  var Rel: TList<string>:= TList<string>.Create;
  var All: TList<string>:= TList<string>.Create;
  try
    var Pack: string:= TFile.ReadAllText(TPath.Combine(pRepo, 'build\pack-lint-release.ps1'), TEncoding.UTF8);
    for var M: TMatch in TRegEx.Matches(Pack, 'Join-Path\s+\$repo\s+"([^"$]+)"') do
      Rel.Add(M.Groups[1].Value);
    for var M: TMatch in TRegEx.Matches(Pack, 'foreach \(\$[af] in ([^)]+)\)') do
      for var N: TMatch in TRegEx.Matches(M.Groups[1].Value, '''([^'']+\.(md|html))''') do
        Rel.Add(if TFile.Exists(TPath.Combine(pRepo, N.Groups[1].Value)) then N.Groups[1].Value else 'docs\' + N.Groups[1].Value);
    var Iss: string:= TFile.ReadAllText(TPath.Combine(pRepo, 'installer\drag-lint.iss'), TEncoding.UTF8);
    for var M: TMatch in TRegEx.Matches(Iss, '^Source: "\{#RepoRoot\}\\([^"]+)"', [roMultiLine]) do
      Rel.Add(M.Groups[1].Value);
    for var M: TMatch in TRegEx.Matches(Iss, '^Source: "\{#Books\}\\([^"]+)"', [roMultiLine]) do
      Rel.Add('convrules\' + M.Groups[1].Value);
    for var X: string in ExtraSources do
      Rel.Add(X);
    for var R: string in Rel do
      Expand(pRepo, R, All);
    var Kept: TList<string>:= TList<string>.Create;
    try
      for var F: string in All do
        if HasTextExt(F) then Kept.Add(F);
      Kept.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer
        begin
          Result:= CompareText(pA, pB);
        end));
      Result:= Kept.ToArray;
    finally
      Kept.Free;
    end;
  finally
    All.Free;
    Rel.Free;
  end;
end;

procedure TDLT4fs13ShippedDocsPrivatePathsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= ExcludeTrailingPathDelimiter(TDLPaths.RepoRoot);

  // ---- controls
  for var I: Integer:= 0 to High(BadControls) do
    FRec.Add('control: reported as ' + BadControls[I, 0] + ' -- ' + BadControls[I, 1], CountKind(FindPrivate(BadControls[I, 1]), BadControls[I, 0]) >= 1);
  for var S: string in SilentControls do
  begin
    var Hits: TArray<THit>:= FindPrivate(S);
    var Names: string:= '';
    for var H: THit in Hits do
      Names:= Names + (if Names = '' then '' else ',') + H.Kind;
    FRec.Add('control: silent -- ' + S, Length(Hits) = 0, Names);
  end;

  FRec.Add(IdEngineControl, ProgramPaths(TEncoding.Unicode.GetBytes('at D:\work\wt\src\core\Unit.One.pas')) <> '');
  var Paths: string:= ProgramPaths(TFile.ReadAllBytes(TDLPaths.EngineExe));
  FRec.Add(IdEngine, Paths = '', Paths);

  // ---- the shipped files
  var Files: TArray<string>:= ShippedFiles(Repo);
  for var Must: string in Musts do
  begin
    var Found: Boolean:= False;
    var Want: string:= TPath.Combine(Repo, Must);
    for var F: string in Files do
      if SameText(F, Want) then Found:= True;
    FRec.Add('the list holds ' + Must, Found);
  end;
  var Lines: TStringList:= TStringList.Create;
  try
    for var F: string in Files do
      for var H: THit in FindPrivate(TFile.ReadAllText(F, TEncoding.UTF8)) do
        if (H.Kind <> KindMail) or not F.Substring(Length(Repo) + 1).StartsWith(PublisherTexts, True) then
          Lines.Add(Format('%s:%d %s: %s', [F.Substring(Length(Repo) + 1), H.Line, H.Kind, H.Text]));
    var Shown: string:= '';
    for var I: Integer:= 0 to Min(Lines.Count, HitCap) - 1 do
      Shown:= Shown + #13#10 + '  ' + Lines[I];
    FRec.Add(IdScan, Lines.Count = 0, 'files=' + IntToStr(Length(Files)) + Shown);
  finally
    Lines.Free;
  end;
end;

procedure TDLT4fs13ShippedDocsPrivatePathsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13ShippedDocsPrivatePathsGuardTest.T1PrivatePathsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(BadControls) do
    Result:= Result + ['control: reported as ' + BadControls[I, 0] + ' -- ' + BadControls[I, 1]];
  for var S: string in SilentControls do
    Result:= Result + ['control: silent -- ' + S];
  for var Must: string in Musts do
    Result:= Result + ['the list holds ' + Must];
  Result:= Result + [IdEngineControl, IdEngine, IdScan];
end;

initialization
  TC4Registry.Add('T1PrivatePathsCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs13ShippedDocsPrivatePathsGuardTest);

end.
