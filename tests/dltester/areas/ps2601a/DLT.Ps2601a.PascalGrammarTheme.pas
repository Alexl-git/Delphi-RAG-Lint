unit DLT.Ps2601a.PascalGrammarTheme;

/// <summary>Twin of run_pascal_grammar_and_theme.ps1: the Pascal TextMate grammar, the generated RAD Studio theme and lib\radcolors.js, the colour converter that produces it. 1 a Delphi TColor is BGR ($00FFAA7F is #7FAAFF) and the registry traps are honoured, 2 every scope ends in .pascal (editor.tokenColorCustomizations is global), 3 the theme colours only scopes the grammar emits, 4 a compiler directive beats the brace-comment rule, 5 the manifest wires both files up, 6 the four files are CRLF and 7-bit ASCII.</summary>
/// <remarks>All 36 checks of the runner, one test case each. Static checks plus direct calls into lib\radcolors.js under node; VS Code is not started and nothing is tokenized (tests\vscode\tokenize_grammar.js does that by hand). As in the runner, a missing grammar, theme, converter or package.json, or a node probe that fails (node absent included), is fatal: every check is red, never a skip. The runner's -Dir is DLTESTER_VSCODE_GRAMMAR_DIR: a mutated copy of the extension folder. The runner printed "exists: gen-theme.js" only when that file was missing; here its two byte checks are red instead. Category ps2601a.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_pascal_grammar_and_theme.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2601a')]
  TDLPs2601aPascalGrammarThemeTest = class
  strict private
    FRec: TS8Rec;
    FFatal: string;
    FDir: string;
    procedure CheckConverter(pProbe: TJSONValue);
    procedure CheckScopes(pProbe, pTheme: TJSONValue; const pGrammarRaw: string);
    procedure CheckDirectives(pGrammar: TJSONValue);
    procedure CheckManifest(pPackage, pGrammar: TJSONValue);
    procedure CheckBytes(const pRelative: string);
  public
    /// <summary>Reads the extension folder and runs every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PascalGrammarThemeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  METHOD_NAME = 'T1PascalGrammarThemeCheck';
  ENV_DIR = 'DLTESTER_VSCODE_GRAMMAR_DIR';
  GRAMMAR_FILE = 'syntaxes\pascal.tmLanguage.json';
  THEME_FILE = 'themes\delphi-ide.color-theme.json';
  LIB_FILE = 'lib\radcolors.js';
  PACKAGE_FILE = 'package.json';
  GENERATOR_FILE = 'scripts\gen-theme.js';
  SCOPE_SUFFIX = '.pascal';
  DIRECTIVE_SCOPE = 'keyword.control.directive.pascal';
  MIN_SCOPES = 10;
  LAST_ASCII = 127;
  ID_BGR = 'BGR: $00FFAA7F -> #7FAAFF (NOT #FFAA7F)';
  ID_RED = 'named TColor: clRed -> #FF0000';
  ID_LIME = 'named TColor: clLime -> #00FF00';
  ID_SYSTEM = 'system colour $FF000005 has no RGB';
  ID_EMPTY = 'empty value has no RGB';
  ID_DEF_FG = 'Default Foreground=True overrides the stored colour';
  ID_DEF_BG = 'Default Background=False keeps the stored colour';
  ID_ITALIC = 'Italic=True survives as a fontStyle';
  ID_LEGACY = 'the LEGACY "Foreground Color" name is not read';
  ID_SCOPE_COUNT = 'grammar declares scope-shaped names';
  ID_SCOPE_SUFFIX = 'every grammar scope ends in .pascal';
  ID_MAP_SUFFIX = 'every SCOPE_MAP scope ends in .pascal';
  ID_THEME_COUNT = 'theme carries tokenColors';
  ID_THEME_DEAD = 'no theme scope is unreachable from the grammar';
  ID_MAP_DEAD = 'no SCOPE_MAP scope is unreachable from the grammar';
  ID_THEME_BACK = 'theme sets an editor background (the point of the theme path)';
  ID_INCLUDES = 'grammar includes #directives and #comments';
  ID_ORDER = '#directives is tried BEFORE #comments';
  ID_DIR_SCOPE = 'directives use a directive scope, not a comment scope';
  ID_BRACE = 'the brace-comment rule exists';
  ID_LOOKAHEAD = 'brace comment will not start at "{$" (negative lookahead)';
  ID_HAS_GRAMMAR = 'package.json contributes a grammar';
  ID_LANGUAGE = 'grammar is bound to language "pascal"';
  ID_SCOPE_NAME = 'grammar scopeName matches the grammar file';
  ID_GRAMMAR_PATH = 'grammar path exists';
  ID_HAS_THEME = 'package.json contributes a theme';
  ID_THEME_PATH = 'theme path exists';
  ID_IGNORE = 'lib/ is not excluded from the .vsix';
  CRLF_SUFFIX = ' is CRLF (no lone LF)';
  ASCII_SUFFIX = ' is 7-bit ASCII';
  // The runner's node probe. "defaults": the Default flag wins over a stored colour; "legacyName": the old value name must not be read.
  PROBE_SOURCE =
    'const c = require(process.argv[2]);'#10 +
    'const out = {'#10 +
    '  bgr: c.delphiColorToHex("$00FFAA7F"), named: c.delphiColorToHex("clRed"), namedLim: c.delphiColorToHex("clLime"),'#10 +
    '  system: c.delphiColorToHex("$FF000005"), empty: c.delphiColorToHex(""),'#10 +
    '  defaults: c.elementFromValues({ "Foreground Color New": "$00FFAA7F", "Default Foreground": "True",'#10 +
    '    "Background Color New": "$00322F2D", "Default Background": "False", "Italic": "True" }),'#10 +
    '  legacyName: c.elementFromValues({ "Foreground Color": "$00FFAA7F" }),'#10 +
    '  scopes: c.SCOPE_MAP.map(e => e[1]).reduce((a, b) => a.concat(b), [])'#10 +
    '};'#10 +
    'process.stdout.write(JSON.stringify(out));'#10;

/// <summary>A new sorted, duplicate-free, case-insensitive list (Sort-Object -Unique); the caller frees it.</summary>
function NewSet: TStringList;
begin
  Result:= TStringList.Create(TDuplicates.dupIgnore, True, False);
end;

/// <summary>Whether the value at a JSON path is absent or null (PowerShell $null).</summary>
/// <param name="pValue">The root value.</param>
/// <param name="pPath">The path.</param>
/// <returns>True when there is nothing there.</returns>
function IsNullAt(pValue: TJSONValue; const pPath: string): Boolean;
begin
  var Found: TJSONValue:= pValue.FindValue(pPath);
  Result:= not Assigned(Found) or (Found is TJSONNull);
end;

/// <summary>The text at a JSON path.</summary>
/// <param name="pValue">The root value.</param>
/// <param name="pPath">The path.</param>
/// <returns>The text; empty when the value is absent or null.</returns>
function TextAt(pValue: TJSONValue; const pPath: string): string;
begin
  Result:= if IsNullAt(pValue, pPath) then '' else pValue.FindValue(pPath).Value;
end;

/// <summary>Adds the text of a string value, or of every element of an array value, to a list.</summary>
/// <param name="pValue">The value; nil adds nothing.</param>
/// <param name="pList">The list.</param>
procedure AddTexts(pValue: TJSONValue; pList: TStrings);
begin
  if pValue is TJSONArray then
  begin
    for var Item: TJSONValue in TJSONArray(pValue) do
      pList.Add(Item.Value);
  end
  else if Assigned(pValue) then
    pList.Add(pValue.Value);
end;

/// <summary>The elements of the array at a JSON path.</summary>
/// <param name="pValue">The root value.</param>
/// <param name="pPath">The path.</param>
/// <returns>The elements (owned by the root value); empty when there is no array.</returns>
function ItemsAt(pValue: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= [];
  var Found: TJSONValue:= pValue.FindValue(pPath);
  if Found is TJSONArray then
    for var Item: TJSONValue in TJSONArray(Found) do
      Result:= Result + [Item];
end;

/// <summary>The scopes that do not end in .pascal, comma-joined.</summary>
/// <param name="pScopes">The scopes.</param>
/// <returns>The offenders; empty when there is none.</returns>
function WithoutSuffix(pScopes: TStrings): string;
begin
  var Offenders: TArray<string>:= [];
  for var Scope: string in pScopes do
    if not Scope.EndsWith(SCOPE_SUFFIX) then
      Offenders:= Offenders + [Scope];
  Result:= string.Join(',', Offenders);
end;

/// <summary>The scopes the grammar never emits, comma-joined.</summary>
/// <param name="pScopes">The scopes to look for.</param>
/// <param name="pGrammarScopes">The scopes the grammar declares.</param>
/// <returns>The dead scopes; empty when there is none.</returns>
function Unreachable(pScopes, pGrammarScopes: TStrings): string;
begin
  var Dead: TArray<string>:= [];
  for var Scope: string in pScopes do
    if pGrammarScopes.IndexOf(Scope) < 0 then
      Dead:= Dead + [Scope];
  Result:= string.Join(',', Dead);
end;

/// <summary>Parses a JSON file.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The root value; the caller frees it.</returns>
/// <exception cref="EJSONParseException">The file is not valid JSON.</exception>
function ParseFile(const pPath: string): TJSONValue;
begin
  Result:= TJSONValue.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8), False, True);
end;

/// <summary>Runs the node probe over the extension's lib\radcolors.js.</summary>
/// <param name="pDir">The extension folder.</param>
/// <param name="pError">Receives why the probe failed; empty on success.</param>
/// <returns>The parsed answer (the caller frees it), or nil on failure.</returns>
function ProbeConverter(const pDir: string; out pError: string): TJSONValue;
begin
  Result:= nil;
  pError:= '';
  var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
  if Node = '' then
  begin
    pError:= 'node probe failed: node is not on PATH';
    Exit;
  end;
  var Work: string:= TDLWorkDir.New('ps2601a-grammar');
  try
    var Probe: string:= TPath.Combine(Work, 'probe.js');
    TDLWorkDir.WriteAsciiCrlf(Probe, PROBE_SOURCE);
    var Run: TDLProcResult:= TDLProcess.Run(Node, [Probe, TPath.Combine(pDir, LIB_FILE)], Work);
    if Run.ExitCode = 0 then
      Result:= TJSONValue.ParseJSONValue(Run.StdOut);
    if not Assigned(Result) then
      pError:= 'node probe failed: ' + Run.Both;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2601aPascalGrammarThemeTest.CheckConverter(pProbe: TJSONValue);
begin
  FRec.Add(ID_BGR, SameText(TextAt(pProbe, 'bgr'), '#7FAAFF'), 'got ' + TextAt(pProbe, 'bgr'));
  FRec.Add(ID_RED, SameText(TextAt(pProbe, 'named'), '#FF0000'), 'got ' + TextAt(pProbe, 'named'));
  FRec.Add(ID_LIME, SameText(TextAt(pProbe, 'namedLim'), '#00FF00'), 'got ' + TextAt(pProbe, 'namedLim'));
  FRec.Add(ID_SYSTEM, IsNullAt(pProbe, 'system'), 'got ' + TextAt(pProbe, 'system'));
  FRec.Add(ID_EMPTY, IsNullAt(pProbe, 'empty'), 'got ' + TextAt(pProbe, 'empty'));
  FRec.Add(ID_DEF_FG, IsNullAt(pProbe, 'defaults.fg'), 'got ' + TextAt(pProbe, 'defaults.fg'));
  FRec.Add(ID_DEF_BG, SameText(TextAt(pProbe, 'defaults.bg'), '#2D2F32'), 'got ' + TextAt(pProbe, 'defaults.bg'));
  FRec.Add(ID_ITALIC, SameText(TextAt(pProbe, 'defaults.fontStyle'), 'italic'), 'got ' + TextAt(pProbe, 'defaults.fontStyle'));
  FRec.Add(ID_LEGACY, IsNullAt(pProbe, 'legacyName.fg'), 'got ' + TextAt(pProbe, 'legacyName.fg'));
end;

procedure TDLPs2601aPascalGrammarThemeTest.CheckScopes(pProbe, pTheme: TJSONValue; const pGrammarRaw: string);
begin
  var GrammarScopes: TStringList:= NewSet;
  var MapScopes: TStringList:= NewSet;
  var ThemeScopes: TStringList:= NewSet;
  try
    // scope-shaped values only: lowercase dotted names, which leaves out the display name "Object Pascal"
    for var Found: TMatch in TRegEx.Matches(pGrammarRaw, '"name"\s*:\s*"([a-z][a-z0-9._-]*)"') do
      GrammarScopes.Add(Found.Groups[1].Value);
    AddTexts(pProbe.FindValue('scopes'), MapScopes);
    for var Rule: TJSONValue in ItemsAt(pTheme, 'tokenColors') do
      AddTexts(Rule.FindValue('scope'), ThemeScopes);

    FRec.Add(ID_SCOPE_COUNT, GrammarScopes.Count >= MIN_SCOPES, 'found ' + GrammarScopes.Count.ToString);
    FRec.Add(ID_SCOPE_SUFFIX, WithoutSuffix(GrammarScopes) = '', 'offenders=' + WithoutSuffix(GrammarScopes));
    FRec.Add(ID_MAP_SUFFIX, WithoutSuffix(MapScopes) = '', 'offenders=' + WithoutSuffix(MapScopes));
    FRec.Add(ID_THEME_COUNT, ThemeScopes.Count >= MIN_SCOPES, 'found ' + ThemeScopes.Count.ToString);
    // a theme rule for a scope no grammar produces reads as configured and colours nothing
    FRec.Add(ID_THEME_DEAD, Unreachable(ThemeScopes, GrammarScopes) = '', 'dead=' + Unreachable(ThemeScopes, GrammarScopes));
    FRec.Add(ID_MAP_DEAD, Unreachable(MapScopes, GrammarScopes) = '', 'dead=' + Unreachable(MapScopes, GrammarScopes));
    // the key itself holds a dot, so it is looked up as a name and not as a path
    var Colors: TJSONValue:= pTheme.FindValue('colors');
    var Background: TJSONValue:= if Colors is TJSONObject then TJSONObject(Colors).Values['editor.background'] else nil;
    FRec.Add(ID_THEME_BACK, Assigned(Background) and (Background.Value <> ''), 'no editor.background');
  finally
    ThemeScopes.Free;
    MapScopes.Free;
    GrammarScopes.Free;
  end;
end;

procedure TDLPs2601aPascalGrammarThemeTest.CheckDirectives(pGrammar: TJSONValue);
begin
  var Top: TStringList:= TStringList.Create;
  var Scopes: TStringList:= NewSet;
  try
    for var Rule: TJSONValue in ItemsAt(pGrammar, 'patterns') do
      Top.Add(TextAt(Rule, 'include'));
    var DirectiveAt: Integer:= Top.IndexOf('#directives');
    var CommentAt: Integer:= Top.IndexOf('#comments');
    var Where: string:= Format('directives=%d comments=%d', [DirectiveAt, CommentAt]);
    FRec.Add(ID_INCLUDES, (DirectiveAt >= 0) and (CommentAt >= 0), Where);
    FRec.Add(ID_ORDER, (DirectiveAt >= 0) and (DirectiveAt < CommentAt), Where);

    for var Rule: TJSONValue in ItemsAt(pGrammar, 'repository.directives.patterns') do
      Scopes.Add(TextAt(Rule, 'name'));
    FRec.Add(ID_DIR_SCOPE, (Scopes.IndexOf(DIRECTIVE_SCOPE) >= 0) and not ContainsStr(Scopes.CommaText, 'comment.'), 'scopes=' + Scopes.CommaText);

    // order alone is one line away from being wrong: the comment rule itself must refuse to start at a directive
    var BraceRules: Integer:= 0;
    var BraceBegin: string:= '';
    for var Rule: TJSONValue in ItemsAt(pGrammar, 'repository.comments.patterns') do
      if SameText(TextAt(Rule, 'name'), 'comment.block.pascal') then
      begin
        Inc(BraceRules);
        BraceBegin:= TextAt(Rule, 'begin');
      end;
    FRec.Add(ID_BRACE, BraceRules = 1, 'rules=' + BraceRules.ToString);
    if BraceRules = 1 then
      FRec.Add(ID_LOOKAHEAD, BraceBegin = '\{(?!\$)', 'begin=' + BraceBegin);
  finally
    Scopes.Free;
    Top.Free;
  end;
end;

procedure TDLPs2601aPascalGrammarThemeTest.CheckManifest(pPackage, pGrammar: TJSONValue);

  function PathExists(const pJsonPath: string): Boolean;
  begin
    var Full: string:= TPath.Combine(FDir, TRegEx.Replace(TextAt(pPackage, pJsonPath), '^\./', '').Replace('/', '\'));
    Result:= FileExists(Full) or DirectoryExists(Full);
  end;

begin
  var HasGrammar: Boolean:= not IsNullAt(pPackage, 'contributes.grammars[0]');
  FRec.Add(ID_HAS_GRAMMAR, HasGrammar);
  if HasGrammar then
  begin
    var Language: string:= TextAt(pPackage, 'contributes.grammars[0].language');
    var ScopeName: string:= TextAt(pPackage, 'contributes.grammars[0].scopeName');
    var FileScope: string:= TextAt(pGrammar, 'scopeName');
    FRec.Add(ID_LANGUAGE, SameText(Language, 'pascal'), 'got ' + Language);
    FRec.Add(ID_SCOPE_NAME, SameText(ScopeName, 'source.pascal') and SameText(FileScope, 'source.pascal'), Format('manifest=%s file=%s', [ScopeName, FileScope]));
    FRec.Add(ID_GRAMMAR_PATH, PathExists('contributes.grammars[0].path'), TextAt(pPackage, 'contributes.grammars[0].path'));
  end;
  var HasTheme: Boolean:= not IsNullAt(pPackage, 'contributes.themes[0]');
  FRec.Add(ID_HAS_THEME, HasTheme);
  if HasTheme then
    FRec.Add(ID_THEME_PATH, PathExists('contributes.themes[0].path'), TextAt(pPackage, 'contributes.themes[0].path'));

  // extension.js requires lib\ at run time: excluded from the .vsix, both colour commands die with "cannot find module"
  var IgnoreFile: string:= TPath.Combine(FDir, '.vscodeignore');
  var Ignore: string:= if FileExists(IgnoreFile) then TFile.ReadAllText(IgnoreFile) else '';
  FRec.Add(ID_IGNORE, not S8MatchMulti(Ignore, '^\s*lib/'), 'lib/ must ship');
end;

procedure TDLPs2601aPascalGrammarThemeTest.CheckBytes(const pRelative: string);
begin
  var Path: string:= TPath.Combine(FDir, pRelative);
  var Name: string:= TPath.GetFileName(Path);
  if not FileExists(Path) then
  begin
    FRec.Add(Name + CRLF_SUFFIX, False, 'the file is missing');
    FRec.Add(Name + ASCII_SUFFIX, False, 'the file is missing');
    Exit;
  end;
  var LoneLf: Integer:= 0;
  var HighBytes: Integer:= 0;
  var Previous: Byte:= 0;
  for var Value: Byte in TFile.ReadAllBytes(Path) do
  begin
    if (Value = Ord(#10)) and (Previous <> Ord(#13)) then
      Inc(LoneLf);
    if Value > LAST_ASCII then
      Inc(HighBytes);
    Previous:= Value;
  end;
  FRec.Add(Name + CRLF_SUFFIX, LoneLf = 0, 'lone LF=' + LoneLf.ToString);
  FRec.Add(Name + ASCII_SUFFIX, HighBytes = 0, 'high bytes=' + HighBytes.ToString);
end;

procedure TDLPs2601aPascalGrammarThemeTest.SetupFixture;
begin
  FRec:= TS8Rec.Create(METHOD_NAME);
  FDir:= GetEnvironmentVariable(ENV_DIR);
  if FDir = '' then
    FDir:= TDLPaths.Repo('editors\vscode\drag-lint');
  for var Relative: string in [GRAMMAR_FILE, THEME_FILE, LIB_FILE, PACKAGE_FILE] do
    if not FileExists(TPath.Combine(FDir, Relative)) then
    begin
      FFatal:= 'not found: ' + TPath.Combine(FDir, Relative);
      Exit;
    end;
  var Probe: TJSONValue:= ProbeConverter(FDir, FFatal);
  if not Assigned(Probe) then
    Exit;
  var Grammar: TJSONValue:= nil;
  var Theme: TJSONValue:= nil;
  var Package: TJSONValue:= nil;
  try
    Grammar:= ParseFile(TPath.Combine(FDir, GRAMMAR_FILE));
    Theme:= ParseFile(TPath.Combine(FDir, THEME_FILE));
    Package:= ParseFile(TPath.Combine(FDir, PACKAGE_FILE));
    CheckConverter(Probe);
    CheckScopes(Probe, Theme, TFile.ReadAllText(TPath.Combine(FDir, GRAMMAR_FILE)));
    CheckDirectives(Grammar);
    CheckManifest(Package, Grammar);
    for var Relative: string in [GRAMMAR_FILE, THEME_FILE, LIB_FILE, GENERATOR_FILE] do
      CheckBytes(Relative);
  finally
    Package.Free;
    Theme.Free;
    Grammar.Free;
    Probe.Free;
  end;
end;

procedure TDLPs2601aPascalGrammarThemeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2601aPascalGrammarThemeTest.T1PascalGrammarThemeCheck(const pId: string);
begin
  Assert.AreEqual('', FFatal, 'FATAL');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add(METHOD_NAME, [ID_BGR, ID_RED, ID_LIME, ID_SYSTEM, ID_EMPTY, ID_DEF_FG, ID_DEF_BG, ID_ITALIC, ID_LEGACY, ID_SCOPE_COUNT, ID_SCOPE_SUFFIX,
    ID_MAP_SUFFIX, ID_THEME_COUNT, ID_THEME_DEAD, ID_MAP_DEAD, ID_THEME_BACK, ID_INCLUDES, ID_ORDER, ID_DIR_SCOPE, ID_BRACE, ID_LOOKAHEAD, ID_HAS_GRAMMAR,
    ID_LANGUAGE, ID_SCOPE_NAME, ID_GRAMMAR_PATH, ID_HAS_THEME, ID_THEME_PATH, ID_IGNORE,
    'pascal.tmLanguage.json' + CRLF_SUFFIX, 'pascal.tmLanguage.json' + ASCII_SUFFIX, 'delphi-ide.color-theme.json' + CRLF_SUFFIX,
    'delphi-ide.color-theme.json' + ASCII_SUFFIX, 'radcolors.js' + CRLF_SUFFIX, 'radcolors.js' + ASCII_SUFFIX, 'gen-theme.js' + CRLF_SUFFIX,
    'gen-theme.js' + ASCII_SUFFIX]);
  TDUnitX.RegisterTestFixture(TDLPs2601aPascalGrammarThemeTest);

end.
