unit DLT.T4ds3.LintRuleHelp;

/// <summary>Twin of run_lint_rule_help.ps1 (BACKLOG LINT-PROJECT-RULE-HELP): `--rule help` lists every catalog rule on every lint form (lint --project, lint &lt;file&gt;, lint-project, --json), with the project-level rules listed apart, a real unknown rule still exits 2 on lint and lint-project, and every rule the lint-project registry entry names after --rule is accepted.</summary>
/// <remarks>All 10 checks (1:1; check 8 carries the rule count in the runner's name, the twin leaves the count out of the id). Scratch unit + dpr indexed with `index --project`; the catalog is `rules --json`; stdout only (the runner's 2&gt;$null). Reads features\entries\lint-project.json of the tree. Spawned engine. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_rule_help.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintRuleHelpTest = class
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
    procedure T1LintRuleHelpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

/// <summary>Catalog ids missing from the lines of an answer (trimmed, exact).</summary>
function MissingOf(const pCatalog: TArray<string>; const pStdout: string): TArray<string>;
begin
  Result:= nil;
  var Have: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var L: string in pStdout.Replace(#13, '').Split([#10]) do
      Have.AddOrSetValue(L.Trim, True);
    for var Id: string in pCatalog do
      if not Have.ContainsKey(Id) then
        Result:= Result + [Id];
  finally
    Have.Free;
  end;
end;

/// <summary>Whether two id lists hold the same ids (order-free, like Compare-Object on distinct ids).</summary>
function SameIds(const pA, pB: TArray<string>): Boolean;
begin
  Result:= Length(pA) = Length(pB);
  if not Result then
    Exit;
  for var A: string in pA do
  begin
    Result:= False;
    for var B: string in pB do
      if A = B then
      begin
        Result:= True;
        Break;
      end;
    if not Result then
      Exit;
  end;
end;

procedure TDLT4ds3LintRuleHelpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TDLProcess.PlainDefaults:= True; { the subject is the list of ids: maybe- ids must arrive as they are written }
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3rulehelp');
  try
    Fx.Put('uA.pas', 'unit uA;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('layers.json', '{"layers":[{"name":"UI","match":["u*"]}]}'); { layering-violation refuses a run without one, and that is no unknown rule }
    Fx.Put('App.dpr', 'program App;'#13#10'uses uA in ''uA.pas'';'#13#10'begin'#13#10'end.'#13#10);
    var Db: string:= Fx.P('fx.sqlite');
    var Dpr: string:= Fx.P('App.dpr');
    var Unit1: string:= Fx.P('uA.pas');
    var Ix:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
    if (Ix.ExitCode <> 0) or not TFile.Exists(Db) then
      raise EInvalidOpException.Create('fixture did not index: ' + Ix.Both);
    var Catalog: TArray<string>:= TT43.RulesList(TT3.Go(Fx, ['rules', '--json']).StdOut, True);
    FRec.Add('1 catalog is real', Length(Catalog) > 100, 'count=' + IntToStr(Length(Catalog)));  // dl:ok magic-literal@c13c -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var R2:= TT3.Go(Fx, ['lint', '--project', Dpr, '--rule', 'help', '--db', Db]);
    FRec.Add('2a lint --project --rule help: exit 0', R2.ExitCode = 0, 'exit=' + IntToStr(R2.ExitCode));
    var M2: TArray<string>:= MissingOf(Catalog, R2.StdOut);
    FRec.Add('2b no catalog rule omitted', Length(M2) = 0, Format('missing %d: %s', [Length(M2), string.Join(' ', M2)]));
    var Text: string:= R2.StdOut.Replace(#13, '');
    var IxProject: Integer:= (Pos('unit-not-in-library', Text) - 1);
    var IxRest: Integer:= (Pos('need a unit', Text) - 1);
    FRec.Add('3 project-level rules apart, before the rest', (IxProject >= 0) and (IxRest > IxProject) and ((Pos('unit-not-in-dpr', Text) - 1) < IxRest),
      Format('project=%d rest=%d', [IxProject, IxRest]));
    var R4:= TT3.Go(Fx, ['lint', Unit1, '--rule', 'help', '--db', Db]);
    FRec.Add('4 lint <file> --rule help', (R4.ExitCode = 0) and (Length(MissingOf(Catalog, R4.StdOut)) = 0), 'exit=' + IntToStr(R4.ExitCode));
    var R5:= TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', 'help']);
    FRec.Add('5 lint-project --rule help', (R5.ExitCode = 0) and (Length(MissingOf(Catalog, R5.StdOut)) = 0), 'exit=' + IntToStr(R5.ExitCode));
    var R6:= TT3.Go(Fx, ['lint', '--project', Dpr, '--rule', 'help', '--json', '--db', Db]);
    FRec.Add('6 --json rules[] = catalog', SameIds(TT43.RulesList(R6.StdOut, False), Catalog), R6.StdOut.Substring(0, Min(80, R6.StdOut.Length)));  // dl:ok large-magic-number@6f09, magic-literal@6f09 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var R7a:= TT3.Go(Fx, ['lint', Unit1, '--rule', 'no-such-rule', '--db', Db]);
    FRec.Add('7a lint: unknown rule exit 2', R7a.ExitCode = 2, 'exit=' + IntToStr(R7a.ExitCode));
    var R7b:= TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', 'no-such-rule']);
    FRec.Add('7b lint-project: unknown rule exit 2', R7b.ExitCode = 2, 'exit=' + IntToStr(R7b.ExitCode));
    var Entry: string:= TFile.ReadAllText(TDLPaths.Repo('features\entries\lint-project.json'));
    var Named: TArray<string>:= TRegEx.Match(Entry, '--rule ([a-z|-]+)\]').Groups[1].Value.Split(['|']);
    var Rejected: string:= '';
    for var R: string in Named do
      if TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', R, '--layers', Fx.P('layers.json')]).ExitCode = 2 then
        Rejected:= Rejected + ' ' + R;
    FRec.Add('8 every rule lint-project names is accepted', (Length(Named) > 5) and (Rejected = ''), 'rejected:' + Rejected);  // dl:ok magic-literal@a8d6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    TDLProcess.PlainDefaults:= False;
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintRuleHelpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintRuleHelpTest.T1LintRuleHelpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintRuleHelpCheck', ['1 catalog is real', '2a lint --project --rule help: exit 0', '2b no catalog rule omitted',
    '3 project-level rules apart, before the rest', '4 lint <file> --rule help', '5 lint-project --rule help', '6 --json rules[] = catalog',
    '7a lint: unknown rule exit 2', '7b lint-project: unknown rule exit 2', '8 every rule lint-project names is accepted']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintRuleHelpTest);

end.
