unit DLT.V280ask28.ExitCodes;

/// <summary>The exit codes of the query verbs are the table of docs\wiki\exit-codes.md, measured.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v280ask28')]
  TDLV280ask28ExitCodeTest = class
  strict private
    FW: TD4Fx;
    function CodeOf(const pForm, pTail: string): Integer;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure EveryRowOfTheWikiTableHolds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V280ask28.Fixture;

type
  { found, nothing found and wrong usage as typed after `drag-lint`; '' = the verb has no such case }
  TVerbForms = record
    Verb, Found, None, Usage: string;
  end;

const
  VERBS: array[0..31] of TVerbForms = (
    (Verb: 'query --name'; Found: 'query --name TAlpha'; None: 'query --name Zzq9'; Usage: 'query'),
    (Verb: 'query --qname'; Found: 'query --qname uA.TAlpha'; None: 'query --qname uA.Zzq'; Usage: 'query --qname'),
    (Verb: 'query --text'; Found: 'query --text "needle text"'; None: 'query --text zzq9q'; Usage: 'query --text'),
    (Verb: 'query --pattern'; Found: 'query --pattern call --name Leaf'; None: 'query --pattern call --name Zzq'; Usage: 'query --pattern call-zzq'),
    (Verb: 'query --scm'; Found: 'query --scm "(statement) @x"'; None: 'query --scm "(with) @x"'; Usage: 'query --scm "(zzq) @x"'),
    (Verb: 'query --name-like'; Found: 'query --name-like Alp'; None: 'query --name-like Zzq'; Usage: 'query --name-like'),
    (Verb: 'query --concept'; Found: 'query --concept alpha'; None: 'query --concept zzqxx'; Usage: 'query --concept'),
    (Verb: 'query find-callers'; Found: 'query find-callers --name Leaf'; None: 'query find-callers --name Zzq'; Usage: 'query find-callers'),
    (Verb: 'query ancestors'; Found: 'query ancestors --name TBeta'; None: 'query ancestors --name TZzq'; Usage: 'query ancestors'),
    (Verb: 'query descendants'; Found: 'query descendants --of TInterfacedObject'; None: 'query descendants --of TZzq';
      Usage: 'query descendants'),
    (Verb: 'query unit-usage'; Found: 'query unit-usage --unit uA'; None: 'query unit-usage --unit uZzq'; Usage: 'query unit-usage'),
    (Verb: 'implementors'; Found: 'implementors --target IJob'; None: 'implementors --target IZzq'; Usage: 'implementors'),
    (Verb: 'query implementors'; Found: 'query implementors --target IJob'; None: 'query implementors --target IZzq';
      Usage: 'query implementors'),
    (Verb: 'usages'; Found: 'usages --name Leaf'; None: 'usages --name Zzq'; Usage: 'usages'),
    (Verb: 'outline'; Found: 'outline --in uA.pas'; None: 'outline --in zzq.pas'; Usage: 'outline'),
    (Verb: 'find-unit'; Found: 'find-unit --name TBeta --in uA.pas'; None: 'find-unit --name TZzq --in uB.pas'; Usage: 'find-unit'),
    (Verb: 'find-callees'; Found: 'find-callees --name Start'; None: 'find-callees --name Leaf'; Usage: 'find-callees'),
    (Verb: 'call-path'; Found: 'call-path --from uA.TAlpha.Start --to uA.TAlpha.Leaf';
      None: 'call-path --from uA.TAlpha.Leaf --to uA.TAlpha.Start'; Usage: 'call-path'),
    (Verb: 'callgraph'; Found: 'callgraph --qname uA.TAlpha.Start'; None: 'callgraph --qname uA.Zzq'; Usage: 'callgraph'),
    (Verb: 'reverse-calltree'; Found: 'reverse-calltree --qname uA.TAlpha.Leaf'; None: 'reverse-calltree --qname uA.Zzq';
      Usage: 'reverse-calltree'),
    (Verb: 'butterfly'; Found: 'butterfly --qname uA.TAlpha.Leaf'; None: 'butterfly --qname uA.Zzq'; Usage: 'butterfly'),
    (Verb: 'context'; Found: 'context --task "modify uA.TAlpha.Leaf"'; None: 'context --task "modify uA.Zzq"'; Usage: 'context'),
    (Verb: 'slice'; Found: 'slice --qname uA.TAlpha.Leaf'; None: 'slice --qname uA.Zzq'; Usage: 'slice'),
    (Verb: 'surface'; Found: 'surface --qname uA.TAlpha'; None: 'surface --qname uA.Zzq'; Usage: 'surface'),
    (Verb: 'hover'; Found: 'hover --qname uA.TAlpha'; None: 'hover --qname uA.Zzq'; Usage: 'hover'),
    (Verb: 'impact'; Found: 'impact --qname uA.TAlpha.Leaf'; None: 'impact --qname uA.Zzq'; Usage: 'impact'),
    (Verb: 'helpers-of'; Found: 'helpers-of TAlpha'; None: 'helpers-of TZzq'; Usage: 'helpers-of'),
    (Verb: 'wiring'; Found: 'wiring --qname IJob'; None: 'wiring --qname IZzq'; Usage: 'wiring'),
    (Verb: 'find-deadcode'; Found: 'find-deadcode'; None: 'find-deadcode --kind property'; Usage: 'find-deadcode --kind zzq'),
    (Verb: 'ambiguous-calls'; Found: 'ambiguous-calls'; None: ''; Usage: ''),
    (Verb: 'sql'; Found: 'sql --query "SELECT name FROM symbols"'; None: 'sql --query "SELECT name FROM symbols WHERE name = 1"';
      Usage: 'sql'),
    (Verb: 'ask'; Found: 'ask who-calls --target uA.TAlpha.Leaf --out-root out';
      None: 'ask who-calls --target uA.TAlpha.Zzq --out-root out'; Usage: 'ask who-calls'));

function TDLV280ask28ExitCodeTest.CodeOf(const pForm, pTail: string): Integer;
begin
  if pForm = '' then Exit(-1);
  var Args: TArray<string>:= nil;
  var Word: string:= '';
  var Quoted: Boolean:= False;
  for var C: Char in pForm + ' ' + pTail + ' ' do
    if C = '"' then Quoted:= not Quoted
    else if (C = ' ') and not Quoted then
    begin
      if Word = 'out' then Word:= TPath.Combine(FW.Work, 'out');
      if Word = '{db}' then Word:= FW.Db;
      if Word <> '' then Args:= Args + [Word];
      Word:= '';
    end
    else Word:= Word + C;
  Result:= TDLEngine.Run(Args, FW.Dir).ExitCode;
end;

procedure TDLV280ask28ExitCodeTest.SetupFixture;
begin
  FW:= NewAskFixture('ask28e');
end;

procedure TDLV280ask28ExitCodeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280ask28ExitCodeTest.EveryRowOfTheWikiTableHolds;

  function Cell(pCode: Integer): string;
  begin
    Result:= if pCode < 0 then '-' else IntToStr(pCode);
  end;

begin
  var Page: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.RepoRoot, 'docs\wiki\exit-codes.md'));
  var Failed: string:= '';
  for var V: TVerbForms in VERBS do
  begin
    var Row: string:= Format('| `%s` | %s | %s | %s | %s | %s |', [V.Verb, Cell(CodeOf(V.Found, '--db {db}')),
      Cell(CodeOf(V.None, '--db {db}')), Cell(CodeOf(V.Found, '--db nope.sqlite')), Cell(CodeOf(V.Found, '')),
      Cell(CodeOf(V.Usage, if V.Usage = '' then '' else '--db {db}'))]);
    if not Page.Contains(Row) then Failed:= Failed + #10 + Row;
  end;
  Assert.AreEqual('', Failed, 'measured rows that the wiki table does not hold:' + Failed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280ask28ExitCodeTest);

end.
