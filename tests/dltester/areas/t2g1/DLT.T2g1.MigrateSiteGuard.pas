unit DLT.T2g1.MigrateSiteGuard;

/// <summary>`.Migrate` is unreachable from a verb that did not ask to write (INBOX-read-verbs-migrate-the-db): every `.Migrate` call in
/// src\cli\*.pas is attributed to its top-level routine, which must be on the exemption ratchet; a listed routine with no `.Migrate`
/// left is stale; usages / typeat / deps-report / uses-report must not migrate. Positive controls: the same classifier run over a
/// synthetic unit attributes a `.Migrate` to DoUsages and to the parent of a nested routine.</summary>
/// <remarks>Twin of tests\autotest\run_migrate_site_guard.ps1, complete (P1, P2, V x2, T1-T4 = 8 tests). A pure source scan: no engine
/// run; the repo is the one TDLPaths.Repo resolves. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_migrate_site_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MigrateSiteGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the scan once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1SiteGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  /// <summary>Routines allowed to call .Migrate, with the reason. The unaudited part may only shrink (it is empty);
  /// the list grows only by a deliberate writes: entry with a runner that pins it (run_migrate_site_guard.ps1 header).</summary>
  // OutlineFreshParse (1.66 TAILS166-G, the deliberate growth 11 -> 12 REVFIX-166 records): migrates only the schema of
  // its own throw-away temp database; pinned by run_v166_TAILS_outline_namesake.ps1 (--db hash unchanged, temp DB gone).
  EXEMPT: array[0..11] of string = ('BuildPlanItemInScope', 'DoIndex', 'IndexDictionary', 'DoFbSnapshot', 'DoPurgeLocals', 'DoRefreshFindings', 'DoCompileCheck',
    'DoReconcileProject', 'DoSelfTestRecreate', 'DoTestStoreFreshness', 'DoDocFactsSelfTest', 'OutlineFreshParse');
  FIXED: array[0..3] of string = ('DoUsages', 'DoTypeAt', 'DoDepsReport', 'DoUsesReport');

type
  TSite = record
    Routine: string;
    Line: Integer;
    FileName: string;
  end;

/// <summary>Every .Migrate site of a text, attributed to the top-level routine that contains it.</summary>
function FindSites(const pLines: TArray<string>; const pFileName: string): TArray<TSite>;
begin
  Result:= nil;
  var Cur: string:= '(before any routine)';
  var InUses: Boolean:= False;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var L: string:= pLines[I];
    if TRegEx.IsMatch(L, '^\s*uses\b', [roIgnoreCase]) then
      InUses:= True;
    if InUses then
    begin
      if L.Contains(';') then
        InUses:= False;
      Continue;
    end;
    var M: TMatch:= TRegEx.Match(L, '^(function|procedure)\s+([A-Za-z_][A-Za-z0-9_.]*)', [roIgnoreCase]);
    if M.Success then
      Cur:= M.Groups[2].Value;
    if TRegEx.IsMatch(L, '^\s*//') then
      Continue;
    if TRegEx.IsMatch(L, '\.Migrate\b', [roIgnoreCase]) then
    begin
      var S: TSite;
      S.Routine:= Cur;
      S.Line:= I + 1;
      S.FileName:= pFileName;
      Result:= Result + [S];
    end;
  end;
end;

/// <summary>Where a site is, for assertion messages.</summary>
function Where(const pS: TSite): string;
begin
  Result:= Format('%s (%s:%d)', [pS.Routine, pS.FileName, pS.Line]);
end;

procedure TDLT2g1MigrateSiteGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Syn: string:= 'unit Synthetic;'#13#10'interface'#13#10'implementation'#13#10 +
    'function DoUsages(const AArgs: TArgs): Integer;'#13#10'begin'#13#10'  Store:= TSQLiteSymbolStore.Create(DbPath);'#13#10'  Store.Migrate;'#13#10'end;'#13#10 +
    'function DoIndex(const AArgs: TArgs): Integer;'#13#10'  procedure Nested;'#13#10'  begin'#13#10'    Store.Migrate;'#13#10'  end;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  var Ctl: TArray<TSite>:= FindSites(Syn.Replace(#13#10, #10).Split([#10]), 'Synthetic.pas');
  FRec.Add('P1', (Length(Ctl) = 2) and (Ctl[0].Routine = 'DoUsages') and (Ctl[1].Routine = 'DoIndex'), 'expected DoUsages + DoIndex, got ' + IntToStr(Length(Ctl)) + ' site(s)');
  var CtlBad: Integer:= 0;
  for var S: TSite in Ctl do
    if MatchText(S.Routine, FIXED) then
      Inc(CtlBad);
  FRec.Add('P2', CtlBad = 1, 'the control flagged ' + IntToStr(CtlBad) + ' site(s); the fixed-verb assertion could not fail');

  var CliDir: string:= TDLPaths.Repo('src\cli');
  var Files: TArray<string>:= TDirectory.GetFiles(CliDir, '*.pas');
  FRec.Add('V1', Length(Files) > 0, 'no .pas files in ' + CliDir);
  var All: TArray<TSite>:= nil;
  for var F: string in Files do
    All:= All + FindSites(TFile.ReadAllLines(F), TPath.GetFileName(F));
  FRec.Add('V2', Length(All) > 0, 'the scan found no .Migrate sites at all (a broken scan, not a clean tree)');

  var Outside: string:= '';
  var Regressed: string:= '';
  var Present: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var S: TSite in All do
    begin
      Present.AddOrSetValue(LowerCase(S.Routine), True);
      if not MatchText(S.Routine, EXEMPT) then
        Outside:= Outside + Where(S) + ', ';
      if MatchText(S.Routine, FIXED) then
        Regressed:= Regressed + Where(S) + ', ';
    end;
    FRec.Add('T1', Outside = '', 'outside the exemption list: ' + Outside + ' -- a read verb goes through OpenReadOnlyStore + StaleDbRefusesRun');
    FRec.Add('T2', Regressed = '', 'migrating again: ' + Regressed);
    var Stale: string:= '';
    for var E: string in EXEMPT do
      if not Present.ContainsKey(LowerCase(E)) then
        Stale:= Stale + E + ' ';
    FRec.Add('T3', Stale = '', 'no longer migrate -- remove from the list: ' + Stale);
  finally
    Present.Free;
  end;
  var Readmitted: string:= '';
  for var Fv: string in FIXED do
    if MatchText(Fv, EXEMPT) then
      Readmitted:= Readmitted + Fv + ' ';
  FRec.Add('T4', Readmitted = '', Readmitted);
end;

procedure TDLT2g1MigrateSiteGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MigrateSiteGuardTest.G1SiteGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1SiteGuardCheck', ['P1', 'P2', 'V1', 'V2', 'T1', 'T2', 'T3', 'T4']);
  TDUnitX.RegisterTestFixture(TDLT2g1MigrateSiteGuardTest);

end.
