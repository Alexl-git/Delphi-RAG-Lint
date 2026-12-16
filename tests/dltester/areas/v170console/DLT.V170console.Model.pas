unit DLT.V170console.Model;

/// <summary>The DL Console's command model: usage lines of the engine become forms, forms become command lines.</summary>
/// <remarks>White-box on DRagLint.Console.Model; the last test reads the help of the real engine
/// (TDLPaths.EngineExe) and proves that no bracketed flag of any usage line is lost. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Usage parser, argument builder and project-bar defaults.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleModelTest = class
  public
    /// <summary>Words, flags, kinds and the needed mark of a plain usage line.</summary>
    [Test] procedure Usage_WordsFlagsAndKinds;
    /// <summary>a|b|c without angle brackets is a pick list; a|--flag is two parameters.</summary>
    [Test] procedure Usage_EnumChoices;
    /// <summary>(a | b) marks both as alternatives, and neither is lost.</summary>
    [Test] procedure Usage_Alternatives;
    /// <summary>`x...` and `--db ...` repeat; `a.dfm[;...]` is one argument.</summary>
    [Test] procedure Usage_Repeatable;
    /// <summary>The explanation behind the usage adds no field and lands in Help.</summary>
    [Test] procedure Usage_ProseIsHelpNotFields;
    /// <summary>Only the Usage section counts, and the indented lines go to the command above.</summary>
    [Test] procedure Help_SectionAndContinuation;
    /// <summary>Empty optional fields leave no trace; a switch adds its flag only.</summary>
    [Test] procedure Build_OmitsEmpty;
    /// <summary>Blanks and quotes are quoted by the Windows rules.</summary>
    [Test] procedure Build_Quotes;
    /// <summary>A repeatable field with two parts gives two flags.</summary>
    [Test] procedure Build_RepeatsFlag;
    /// <summary>The project bar fills --db and a needed --project.</summary>
    [Test] procedure Default_ProjectAndDb;
    /// <summary>`index &lt;folder&gt;` never gets the project database.</summary>
    [Test] procedure Default_IndexFolderGetsNoDb;
    /// <summary>On the real engine: the well-known verbs are there, and every bracketed flag has a field.</summary>
    [Test] procedure RealHelp_EveryVerbAndBracketedFlag;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Console.Model,
  DLT.Paths,
  DLT.Process;

const
  { Flags that the help itself writes inside its prose, or on a second command after a '|' on the same line. The
    structured command data of slice S2 replaces the text; the window shows the whole usage line meanwhile. }
  NOT_PARSED: array[0..2] of string = ('todos --json', 'repo backup list --apply', 'repo backup list --dry-run');
  MIN_FORMS = 200;  // 1.69.0 prints 261 usage lines

{ Every parameter of a form: the flag, or the argument text of a positional. }
function Names(const pForm: TDLCommandForm): string;
begin
  Result := '';
  for var P: TDLParam in pForm.Params do
    Result := (Result + ' ' + (if P.Flag <> '' then P.Flag else P.Arg)).Trim;
end;

function HasVerb(const pForms: TArray<TDLCommandForm>; const pWords: string): Boolean;
begin
  Result := False;
  for var F: TDLCommandForm in pForms do
    if F.Words = pWords then
      Exit(True);
end;

procedure TDLTV170ConsoleModelTest.Usage_WordsFlagsAndKinds;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('query find-callers --name <symbol> [--db <file.sqlite>] [--limit N] [--json] [--out-dir <dir>] [--output <f.json>]');
  Assert.AreEqual('query find-callers', F.Words);
  Assert.AreEqual('--name --db --limit --json --out-dir --output', Names(F));
  Assert.IsTrue(F.Params[0].Kind = pkText, 'name is text');
  Assert.AreEqual('--name *', F.Params[0].Caption);
  Assert.IsTrue(F.Params[1].Kind = pkDb, 'db');
  Assert.AreEqual('--db', F.Params[1].Caption);
  Assert.IsTrue(F.Params[2].Kind = pkInt, 'limit');
  Assert.IsTrue(F.Params[3].Kind = pkSwitch, 'json');
  Assert.IsTrue(F.Params[4].Kind = pkFolder, 'folder');
  Assert.IsTrue(F.Params[5].Kind = pkFile, 'file');
end;

procedure TDLTV170ConsoleModelTest.Usage_EnumChoices;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('index --project <file.dproj> [--platform win32|win64] [--recompile|--rebuild] [--format json|--no-backup]');
  Assert.AreEqual('--project --platform --recompile --rebuild --format --no-backup', Names(F));
  Assert.IsTrue(F.Params[1].Kind = pkEnum, 'platform');
  Assert.AreEqual('win32,win64', string.Join(',', F.Params[1].Choices));
  Assert.IsTrue(F.Params[2].Kind = pkSwitch, 'recompile');
  Assert.AreEqual('json', F.Params[4].Arg);
end;

procedure TDLTV170ConsoleModelTest.Usage_Alternatives;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('forms (--db <index> | --project <project file>) [--json]');
  Assert.AreEqual('--db --project --json', Names(F));
  Assert.IsTrue(F.Params[0].Alternative and F.Params[1].Alternative, 'both are alternatives');
  Assert.IsFalse(F.Params[2].Alternative, 'json is not');
  Assert.AreEqual('<project file>', F.Params[1].Arg);
  F := ParseUsage('ghost <dproj> ( --unit <a.pas> | --all ) [--json]');
  Assert.AreEqual('<dproj> --unit --all --json', Names(F), 'blanks inside the parentheses');
end;

procedure TDLTV170ConsoleModelTest.Usage_Repeatable;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('migrate-reports <file-or-folder>... [--db ...] [--library-db <lib.sqlite> ...] [--dfm <file.dfm>[;...]]');
  Assert.AreEqual('<file-or-folder> --db --library-db --dfm', Names(F));
  Assert.IsTrue(F.Params[0].Repeatable, 'positional');
  Assert.IsTrue(F.Params[1].Repeatable and (F.Params[1].Kind = pkDb), '--db ...');
  Assert.IsTrue(F.Params[2].Repeatable, '--library-db');
  Assert.IsFalse(F.Params[3].Repeatable, 'a ;-list is one argument');
end;

procedure TDLTV170ConsoleModelTest.Usage_ProseIsHelpNotFields;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('compare            --in <U.pas> --line <L> [--update-doc]            the remarks block at the caret');
  Assert.AreEqual('--in --line --update-doc', Names(F));
  Assert.AreEqual('the remarks block at the caret', F.Help);
  F := ParseUsage('gen-x --repo <file> [--json]   (--apply rewrites it, hand edits are lost)');
  Assert.AreEqual('--repo --json', Names(F));
  F := ParseUsage('lsp   --db <file.sqlite>    (LSP stdio server) [--stdio]');
  Assert.IsTrue(F.IndexOf('--stdio') > 0, 'syntax goes on after a remark');
end;

procedure TDLTV170ConsoleModelTest.Help_SectionAndContinuation;
var
  Forms: TArray<TDLCommandForm>;
begin
  Forms := ParseEngineHelp('drag-lint 1.0'#13#10'  drag-lint not-a-form'#13#10'Usage:'#13#10
    + '  drag-lint lint <path> [--json]'#13#10'                 lints one file'#13#10#13#10
    + '  drag-lint info --db <file.sqlite>'#13#10'Flag aliases:'#13#10'  drag-lint neither');
  Assert.AreEqual(2, Integer(Length(Forms)));
  Assert.AreEqual('lint', Forms[0].Words);
  Assert.AreEqual('lints one file', Forms[0].Help);
  Assert.AreEqual('lint <path> [--json]', Forms[0].Title);
  Assert.AreEqual('info', Forms[1].Words);
end;

procedure TDLTV170ConsoleModelTest.Build_OmitsEmpty;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('lint <path> [--rule <id>] [--json] [--labels]');
  Assert.AreEqual('lint C:\a.pas --json', BuildArgs(F, ['C:\a.pas', '', '1', '']));  // dl:ok hardcoded-absolute-path@0f72 -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
  Assert.AreEqual('lint C:\a.pas', BuildArgs(F, ['C:\a.pas']), 'missing trailing values');  // dl:ok hardcoded-absolute-path@db92 -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
end;

procedure TDLTV170ConsoleModelTest.Build_Quotes;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('lint <path> [--reason <text>]');
  Assert.AreEqual('lint "C:\a b\u.pas" --reason "say \"hi\""', BuildArgs(F, ['C:\a b\u.pas', 'say "hi"']));  // dl:ok hardcoded-absolute-path@19ad -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
  Assert.AreEqual('"C:\a b\\"', QuoteArg('C:\a b\'), 'a final backslash is doubled before the closing quote');  // dl:ok hardcoded-absolute-path@8690 -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
  Assert.AreEqual('""', QuoteArg(''));
end;

procedure TDLTV170ConsoleModelTest.Build_RepeatsFlag;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('query --name <n> [--db ...]');
  Assert.AreEqual('query --name X --db a.sqlite --db "b c.sqlite"', BuildArgs(F, ['X', 'a.sqlite;b c.sqlite']));
end;

procedure TDLTV170ConsoleModelTest.Default_ProjectAndDb;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('index --project <file.dproj> [--db <file.sqlite>] [--json]');
  Assert.AreEqual('P.dproj', DefaultValue(F, 0, 'P.dproj', 'P.sqlite'));
  Assert.AreEqual('P.sqlite', DefaultValue(F, 1, 'P.dproj', 'P.sqlite'));
  Assert.AreEqual('', DefaultValue(F, 2, 'P.dproj', 'P.sqlite'));
  F := ParseUsage('forms (--db <index> | --project <project file>)');
  Assert.AreEqual('P.sqlite', DefaultValue(F, 0, 'P.dproj', 'P.sqlite'));
  Assert.AreEqual('', DefaultValue(F, 1, 'P.dproj', 'P.sqlite'), 'one alternative is enough');
  F := ParseUsage('rules [--project <x.dproj>]');
  Assert.AreEqual('', DefaultValue(F, 0, 'P.dproj', 'P.sqlite'), 'an optional project stays empty');
end;

procedure TDLTV170ConsoleModelTest.Default_IndexFolderGetsNoDb;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('index <path> [--db <file.sqlite>]');
  Assert.AreEqual(1, F.IndexOf('--db'));
  Assert.AreEqual('', DefaultValue(F, 1, 'P.dproj', 'P.sqlite'));
end;

procedure TDLTV170ConsoleModelTest.RealHelp_EveryVerbAndBracketedFlag;
var
  Forms: TArray<TDLCommandForm>;
  F: TDLCommandForm;
  M: TMatch;
  Lost: string;
begin
  Forms := ParseEngineHelp(TDLProcess.Run(TDLPaths.EngineExe, ['--help']).StdOut);
  Assert.IsTrue(Length(Forms) >= MIN_FORMS, Format('%d forms', [Length(Forms)]));
  for var Verb: string in ['lint', 'lint-all', 'index', 'query', 'query find-callers', 'outline', 'context', 'ask', 'resolve-dbs', 'repo init'] do
    Assert.IsTrue(HasVerb(Forms, Verb), 'no form for ' + Verb);
  Lost := '';
  for F in Forms do
    for M in TRegEx.Matches(F.Usage, '\[(--[a-z][A-Za-z0-9-]*)') do
      if (F.IndexOf(M.Groups[1].Value) < 0) and not MatchStr(F.Words + ' ' + M.Groups[1].Value, NOT_PARSED) then
        Lost := Lost + F.Words + ' ' + M.Groups[1].Value + '; ';
  Assert.AreEqual('', Lost, 'flags without a field');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleModelTest);

end.
