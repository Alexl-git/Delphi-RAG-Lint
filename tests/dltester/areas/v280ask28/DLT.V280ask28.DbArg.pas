unit DLT.V280ask28.DbArg;

/// <summary>Every verb that takes --db, given a path that is not there: it names the path, says resolve-dbs and makes
/// no file; a placeholder stops the run.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v280ask28')]
  TDLV280ask28DbArgTest = class
  strict private
    FW: TD4Fx;
    class function Words(const pForm: string): TArray<string>;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure MissingDbIsNamedAndNotMade;
    [Test]
    procedure PlaceholderStopsTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.V280ask28.Fixture;

const
  FORMS: array[0..111] of string = (
    'query --name TAlpha', 'query --qname uA.TAlpha', 'query --text total', 'query --concept alpha',
    'query --name-like Alp', 'query --kind class --all', 'query find-callers --name Run',
    'query ancestors --name TAlpha', 'query descendants --of TObject', 'query unit-usage --unit uB',
    'query type-usage --name TAlpha', 'query typecat --name TAlpha', 'query regions --list', 'query hints',
    'query find --name TAlpha', 'query implementors --target IJob', 'usages --name Run', 'outline --in uA.pas',
    'implementors --target IJob', 'find-unit --name TAlpha --in uA.pas', 'find-callees --name Run', 'ambiguous-calls',
    'find-deadcode', 'context --task "modify uA.TAlpha.Leaf"', 'slice --qname uA.TAlpha.Run',
    'surface --qname uA.TAlpha', 'impact --qname uA.TAlpha.Leaf', 'hover --qname uA.TAlpha', 'typeat uA.pas:20:3',
    'wiring --qname uA.TAlpha', 'wiring --coverage', 'helpers-of TAlpha', 'graph', 'callgraph --qname uA.TAlpha.Run',
    'reverse-calltree --qname uA.TAlpha.Leaf', 'butterfly --qname uA.TAlpha.Run',
    'call-path --from uA.TAlpha.Start --to uA.TAlpha.Leaf', 'flow --from uA.TAlpha.Start',
    'proptree --qname uA.TAlpha --no-write-back', 'exception-facts --target uA.TAlpha.Run',
    'doc-drift --qname uA.TAlpha.Run', 'check-ast uA.pas', 'check-unit uA.pas', 'dump-call-edges', 'dump-refs uA.pas',
    'deps-report', 'uses-report --output u.csv', 'uses-audit uA.pas', 'uses-fix uA.pas', 'cycles', 'schema',
    'overview', 'report', 'syntax-count', 'metrics', 'top', 'sql --query "SELECT 1"', 'info', 'export enums',
    'communities', 'datamodule list', 'wiki --list', 'link-orm', 'purge-locals', 'exceptions-sync',
    'rename --kind symbol --name uA.TAlpha.Leaf --to X --plan', 'safe-delete --name uA.TAlpha.Leaf',
    'change-signature --name uA.TAlpha.Leaf --add "x: Integer=1"', 'document --qname uA.TAlpha.Run',
    'document --unit uA.pas', 'document-all', 'generate-docs --qname uA.TAlpha.Run',
    'generate-test --qname uA.TAlpha.Run', 'create-enum-helper --qname uA.TAlpha',
    'create-overload --name uA.TAlpha.Leaf --signature "(x: Integer)" --plan', 'extract-method --in uA.pas',
    'extract-interface --qname uA.TAlpha --name IX', 'extract-superclass --qname uA.TAlpha --name TX --plan',
    'lazy-init --qname uA.TAlpha.Leaf', 'narrow-param --qname uA.TAlpha.Leaf',
    'move-member --qname uA.TAlpha.Leaf --to uB.TBeta --plan', 'unwith --in uA.pas --plan', 'lint uA.pas', 'lint-all',
    'lint-project', 'lint-tree --unit uA', 'compile-check uA.pas', 'verify-edit uA.pas', 'verify-index', 'lsp-stats',
    'typefacts uA.pas', 'check-init uA.TAlpha.Leaf', 'convert-validate --rules x.rules',
    'convert-reemit --rules x.rules --in uA.pas', 'convert-scaffold --from TAlpha --to TBeta',
    'convert-apply --unit uA.pas --rules x.rules', 'glyph-vacuum --root . --output out', 'forms-csv --project P.dpr',
    'menu-tree --project P.dpr', 'menu-drift --project P.dpr', 'reconcile-project P.dpr', 'arch-diagram',
    'refresh-findings --project P.dpr', 'warm-rule-cache', 'ask who-calls --target uA.TAlpha.Leaf', 'bench-context',
    'mcp-config --claude-code', 'project-facts --dproj P.dpr', 'pr-report --base HEAD --output c.md',
    'import-log P.dpr', 'serve', 'lsp');

class function TDLV280ask28DbArgTest.Words(const pForm: string): TArray<string>;
begin
  Result:= nil;
  var Word: string:= '';
  var Quoted: Boolean:= False;
  for var C: Char in pForm + ' ' do
    if C = '"' then Quoted:= not Quoted
    else if (C = ' ') and not Quoted then
    begin
      if Word <> '' then Result:= Result + [Word];
      Word:= '';
    end
    else Word:= Word + C;
end;

procedure TDLV280ask28DbArgTest.SetupFixture;
begin
  FW:= NewAskFixture('ask28d');
end;

procedure TDLV280ask28DbArgTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280ask28DbArgTest.MissingDbIsNamedAndNotMade;
begin
  var Missing: string:= TPath.Combine(FW.Work, 'nope.sqlite');
  var Failed: string:= '';
  for var Form: string in FORMS do
  begin
    var Run: TDLRunResult:= TDLEngine.Run(Words(Form) + ['--db', Missing], FW.Dir);
    var Why: string:= '';
    if not Run.Both.Contains('nope.sqlite') then Why:= ' no path';
    if not Run.Both.Contains('resolve-dbs') then Why:= Why + ' no resolve-dbs';
    if TFile.Exists(Missing) then
    begin
      Why:= Why + ' MADE THE FILE';
      TFile.Delete(Missing);
    end;
    if Why <> '' then Failed:= Failed + #10 + Format('  %s [exit %d]%s', [Form, Run.ExitCode, Why]);
  end;
  Assert.AreEqual('', Failed, Failed);
end;

procedure TDLV280ask28DbArgTest.PlaceholderStopsTheRun;
begin
  for var Form: string in ['query --name TAlpha', 'index uA.pas', 'ask who-calls --target uA.TAlpha.Leaf'] do
  begin
    var Run: TDLRunResult:= TDLEngine.Run(Words(Form) + ['--db', '<db>'], FW.Dir);
    Assert.AreEqual(2, Run.ExitCode, Form + ': ' + Run.Both);
    Assert.Contains(Run.StdErr, 'placeholder');
    Assert.Contains(Run.StdErr, 'resolve-dbs');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280ask28DbArgTest);

end.
