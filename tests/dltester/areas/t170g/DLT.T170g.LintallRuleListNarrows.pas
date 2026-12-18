unit DLT.T170g.LintallRuleListNarrows;

/// <summary>Twin of run_lintall_rule_list_narrows_project_rules.ps1 (TAILS168E item 1): `lint-all --rule a,b` hands the PROJECT-rules pass the listed
/// project ids, so no unnamed project rule runs. Observable: DRAGLINT_DEBUG prints `[project-rule] &lt;id&gt;` for each project rule block that runs.
/// Every "did not run" assertion has a positive control (the named rules DO run; a bare run runs many).</summary>
/// <remarks>All 5 checks of the runner, one test case each. DRAGLINT_DEBUG is set for the spawned engines only and restored. Only a scratch folder is
/// written; the index is a scratch DB. Category t170g.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_rule_list_narrows_project_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t170g')]
  TDLT170gLintallRuleListNarrowsTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RuleListCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170g.LintAll;

const
  CTimeoutMs = 600000;
  CPub = 'unused-public-symbol';
  CPriv = 'unused-private-member';
  CMinBareRules = 5;

/// <summary>The distinct sorted ids of the `[project-rule] id` lines of a DRAGLINT_DEBUG lint-all run (the runner's RanIds).</summary>
function RanIds(const pExe, pDb, pWork: string; const pExtra: array of string): TArray<string>;
begin
  var Args: TArray<string>:= ['lint-all', '--db', pDb, '--library-db', 'none', '--no-stand-down'];
  for var E: string in pExtra do
    Args:= Args + [E];
  SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
  var Text: string;
  try
    Text:= TDLProcess.Run(pExe, Args, pWork, CTimeoutMs).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
  end;
  var Seen: TList<string>:= TList<string>.Create;
  try
    for var L: string in Text.Replace(#13#10, #10).Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, '^\[project-rule\] (\S+)', [roIgnoreCase]);
      if M.Success and not Seen.Contains(M.Groups[1].Value) then
        Seen.Add(M.Groups[1].Value);
    end;
    Seen.Sort;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

procedure TDLT170gLintallRuleListNarrowsTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1RuleListCheck');
  var Work: string:= TDLWorkDir.New('rulelist');
  try
    var Exe: string:= TT3.Exe;
    TDirectory.CreateDirectory(TPath.Combine(Work, 'src'));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'src\uPl.pas'), 'unit uPl;'#10'interface'#10'type'#10'  TPl = class'#10'  public'#10 +
      '    procedure NeverCalled;'#10'  end;'#10'implementation'#10'procedure TPl.NeverCalled;'#10'begin'#10'end;'#10'end.'#10);
    var Db: string:= TLA170.IndexSection(Exe, Work, 'SecPl', 'pl.sqlite');
    if Db = '' then
      Db:= TPath.Combine(Work, 'out\pl.sqlite');

    var Bare: TArray<string>:= RanIds(Exe, Db, Work, []);
    FRec.Add('C0 CONTROL: a bare run executes many project rules', Length(Bare) > CMinBareRules, 'ran: ' + IntToStr(Length(Bare)));

    var One: TArray<string>:= RanIds(Exe, Db, Work, ['--rule', CPub]);
    FRec.Add('C1 CONTROL: one named rule runs', TLA170.Has(One, CPub), 'ran: ' + string.Join(' ', One));
    FRec.Add('C1 one named rule runs no other project rule', Length(TLA170.Others(One, [CPub])) = 0, 'ran: ' + string.Join(' ', One));

    var Two: TArray<string>:= RanIds(Exe, Db, Work, ['--rule', CPub + ',' + CPriv]);
    FRec.Add('L0 CONTROL: both named rules run', TLA170.Has(Two, CPub) and TLA170.Has(Two, CPriv), 'ran: ' + string.Join(' ', Two));
    var Extra: TArray<string>:= TLA170.Others(Two, [CPub, CPriv]);
    FRec.Add('L1 a two-rule list runs no unnamed project rule', Length(Extra) = 0, 'also ran: ' + string.Join(' ', Extra));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170gLintallRuleListNarrowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170gLintallRuleListNarrowsTest.T1RuleListCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RuleListCheck', ['C0 CONTROL: a bare run executes many project rules', 'C1 CONTROL: one named rule runs',
    'C1 one named rule runs no other project rule', 'L0 CONTROL: both named rules run', 'L1 a two-rule list runs no unnamed project rule']);
  TDUnitX.RegisterTestFixture(TDLT170gLintallRuleListNarrowsTest);

end.
