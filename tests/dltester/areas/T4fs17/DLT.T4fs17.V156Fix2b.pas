unit DLT.T4fs17.V156Fix2b;

/// <summary>Twin of run_v156_FIX2B.ps1 (1.56 lane FIX2-B, REV-2 findings F3 / F4 / F5 / F7 and one nit): F3 `repo read-dfm --db` on a schema-4 repository prints no "no such column DERIVED_KIND" and one stated lineage skip line (control: schema 5 still proposes the derived row); F4 `repo gen-wiki` never overwrites a page it did not generate and names it as refused (control: a second run over its own pages writes 0 and refuses none); F5 `ask risk` with no imported coverage says so in the meta and the chart, not 0 % (control: after import-coverage no note and real percentages); F7 every github / bitbucket purl of rules\sbom-libraries.json is lowercase (control: the predicate flags an upper-case purl); N1 the sbom schema README line 1 names run_v156_SBOM1.ps1.</summary>
/// <remarks>Twin of run_v156_FIX2B.ps1. 16 checks as the runner (1:1). The fixtures (tests\fixtures\v156\LIN2, tests\fixtures\g51, the xtable v4 backup) are copied or read from the worktree; every repository, index and wiki lives in a scratch folder and every engine call is spawned against the private engine (stdout and stderr merged, as the runner's Run does). The F5 ask reports render through Graphviz: DRAGLINT_DOT is set to the dot.exe DLT.DotExe finds; with no Graphviz on the box F5a..F5c SKIP with DotSkipReason, as every dot twin does. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FIX2B.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V156Fix2bTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17V156Fix2bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common,
  DLT.T4f.Common,
  DLT.T4fs17.H3Common;

const
  IdS0 = 'S0 the fixture copy indexes';
  IdS1 = 'S1 the schema-5 repository seeds';
  IdF3a = 'F3a schema 4: restore ok, read-dfm exits 0, no "no such column", and no change reads the missing column (SQLite answers a double-quoted unknown column with its own name: old value "DERIVED_KIND")';
  IdF3b = 'F3b schema 4: one stated skip line naming the schema and the way out, no derived row';
  IdF3c = 'F3c control: schema 5, same index and DFM: the derived row is still proposed, no skip line';
  IdF4a = 'F4a first run writes pages, refuses none';
  IdF4b = 'F4b control: a second run over its own pages rewrites nothing and refuses nothing';
  IdF4c = 'F4c a hand-written page of a generated name survives byte for byte';
  IdF4d = 'F4d the run names it as refused';
  IdF4e = 'F4e text output says "refused page: <name>" and why';
  IdF5a = 'F5a no coverage: the meta says "no coverage imported -- complexity only"';
  IdF5b = 'F5b no coverage: the chart carries the note and no node claims "coverage 0.0%"';
  IdF5c = 'F5c control: with coverage imported there is no note and real percentages are drawn';
  IdF7a = 'F7a every github/bitbucket purl is lowercase';
  IdF7b = 'F7b control: the predicate flags an upper-case purl';
  IdN1 = 'N1 README line 1 names tests\autotest\run_v156_SBOM1.ps1 and has no control character';
  NoCoverageNote = 'no coverage imported -- complexity only';
  RowText = '[DL_FIELDS_INFO ORDERS|TOTAL]'#13#10'VISIBLE=true'#13#10'TRIGGERED=false'#13#10'DISPLAY_WIDTH=0'#13#10'BG_COLOR=false'#13#10'FG_COLOR=false'#13#10'UNIQUE_FLAG=false'#13#10 +
    'FIELD_KIND=1'#13#10'PRIMARY_KEY=false'#13#10'CUSTOM_TYPE=false'#13#10'ISCALCULATED=false'#13#10'ISLOOKUP=false'#13#10'ISENUM=false'#13#10'UI_TAG=0'#13#10#13#10'#end DL_FIELDS_INFO 9';
  SkipLine = '^warning: lineage: skipped \(the repository is schema 4: derived fields need schema 5; run repo migrate --apply\)\r?$';
  ReadmeLine1 = 'CycloneDX 1.6 JSON schema, vendored unchanged for tests\autotest\run_v156_SBOM1.ps1.';

/// <summary>The runner's Run: an engine call with stdout and stderr merged.</summary>
function RunEngine(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs);
end;

/// <summary>The runner's JsonOf: the text from the first '{' parsed as JSON; nil when there is none or it does not parse. The caller frees it.</summary>
function JsonOf(const pText: string): TJSONValue;
begin
  Result:= nil;
  var I: Integer:= pText.IndexOf('{');
  if I >= 0 then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(I));
end;

function CountOf(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= Length(TT4s1.Arr(pO, pKey));
end;

function Contains(pO: TJSONValue; const pKey, pName: string): Boolean;
begin
  Result:= False;
  for var V: TJSONValue in TT4s1.Arr(pO, pKey) do
    if SameText(V.Value, pName) then
      Exit(True);
end;

/// <summary>The F7 predicate: a github / bitbucket purl that is not already lowercase.</summary>
function BadPurl(const pPurl: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pPurl, '^pkg:(github|bitbucket)/') and (pPurl <> pPurl.ToLowerInvariant);
end;

procedure CollectPurl(pItem: TJSONValue; var pPurls: TArray<string>);
begin
  var P: string:= TT4s1.Str(pItem, 'purl');
  if (pItem is TJSONObject) and (P <> '') then
    pPurls:= pPurls + [P];
end;

procedure TDLT4fs17V156Fix2bTest.SetupFixture;  // dl:ok cyclomatic-complexity@d5dc -- REVIEWED 2026-12-09 DTEST4F: one sequential script of 16 runner checks, 1:1 with the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-fix2b');
  try
    // ---- F3 / F4 share the LIN-2 fixture ----
    for var N: string in ['uLin2.pas', 'uLin2.dfm', 'lin2_schema.sql'] do
    begin
      TDirectory.CreateDirectory(Fx.P('fx'));
      TFile.Copy(TDLPaths.Repo('tests\fixtures\v156\LIN2\' + N), Fx.P('fx\' + N), True);
    end;
    var Db: string:= TT4fDb.Guard(Fx.P('idx.sqlite'));
    var Ix: TDLProcResult:= RunEngine(Fx, ['index', Fx.P('fx'), '--db', Db]);
    FRec.Add(IdS0, (Ix.ExitCode = 0) and TFile.Exists(Db), Ix.Both);
    var Dfm: string:= Fx.P('fx\uLin2.dfm');
    var X5: string:= Fx.P('v5.dlrepo');
    RunEngine(Fx, ['repo', 'init', '--repo', X5]);
    var Sd: TDLProcResult:= RunEngine(Fx, ['repo', 'seed-fb', '--ddl', Fx.P('fx\lin2_schema.sql'), '--repo', X5, '--apply']);
    FRec.Add(IdS1, Sd.ExitCode = 0, Sd.Both);

    // F3: a schema-4 repository (restore of the XTABLE v4 backup) with the same index
    var B4: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\fieldrepo\xtable\xtable_v4.txt')).Replace('#end DL_FIELDS_INFO 8', RowText);
    var B4File: string:= Fx.P('v4.txt');
    TFile.WriteAllText(B4File, B4, TEncoding.ASCII);
    var X4: string:= Fx.P('v4.dlrepo');
    var Rs: TDLProcResult:= RunEngine(Fx, ['repo', 'restore', '--repo', X4, '--in', B4File]);
    var R4: TDLProcResult:= RunEngine(Fx, ['repo', 'read-dfm', '--repo', X4, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--db', Db]);
    FRec.Add(IdF3a, (Rs.ExitCode = 0) and (R4.ExitCode = 0) and not R4.Both.Contains('no such column') and not TRegEx.IsMatch(R4.Both, 'DERIVED_KIND("|:)? -> '),
      Rs.Both + #10 + R4.Both);
    FRec.Add(IdF3b, TRegEx.IsMatch(R4.Both, SkipLine, [roMultiLine, roIgnoreCase]) and not R4.Both.Contains('derived('), R4.Both);
    var R5: TDLProcResult:= RunEngine(Fx, ['repo', 'read-dfm', '--repo', X5, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--db', Db]);
    FRec.Add(IdF3c, (R5.ExitCode = 0) and TRegEx.IsMatch(R5.Both, 'derived\(direct\)', [roIgnoreCase]) and not R5.Both.Contains('the repository is schema'), R5.Both);

    // F4: gen-wiki
    var Wiki: string:= Fx.P('wiki');
    var G1: TDLProcResult:= RunEngine(Fx, ['repo', 'gen-wiki', '--repo', X5, '--out', Wiki, '--json']);
    var J1: TJSONValue:= JsonOf(G1.Both);
    try
      FRec.Add(IdF4a, (G1.ExitCode = 0) and (J1 <> nil) and (TT17H3.IntOf(J1, 'written') > 0) and (CountOf(J1, 'refused') = 0), G1.Both);
      var G2: TDLProcResult:= RunEngine(Fx, ['repo', 'gen-wiki', '--repo', X5, '--out', Wiki, '--json']);
      var J2: TJSONValue:= JsonOf(G2.Both);
      try
        FRec.Add(IdF4b, (G2.ExitCode = 0) and (J2 <> nil) and (TT17H3.IntOf(J2, 'written') = 0) and (CountOf(J2, 'refused') = 0), G2.Both);
      finally
        J2.Free;
      end;
      var Pages: TArray<TJSONValue>:= TT4s1.Arr(J1, 'pages');
      var Victim: string:= (if Length(Pages) > 0 then Pages[0].Value else '');
      var Vp: string:= TPath.Combine(Wiki, Victim);
      var Hand: string:= 'My own notes about this table.'#13#10'Do not lose them.'#13#10;
      TFile.WriteAllText(Vp, Hand, TEncoding.ASCII);
      var G3: TDLProcResult:= RunEngine(Fx, ['repo', 'gen-wiki', '--repo', X5, '--out', Wiki, '--json']);
      var J3: TJSONValue:= JsonOf(G3.Both);
      try
        FRec.Add(IdF4c, TFile.ReadAllText(Vp) = Hand, G3.Both);
        FRec.Add(IdF4d, (G3.ExitCode = 0) and (J3 <> nil) and Contains(J3, 'refused', Victim), G3.Both);
      finally
        J3.Free;
      end;
      var G4: TDLProcResult:= RunEngine(Fx, ['repo', 'gen-wiki', '--repo', X5, '--out', Wiki]);
      FRec.Add(IdF4e, TRegEx.IsMatch(G4.Both, '^refused page: ' + TRegEx.Escape(Victim) + ' \(not written: ', [roMultiLine, roIgnoreCase]), G4.Both);
    finally
      J1.Free;
    end;

    // F5: ask risk, no coverage, then with coverage (renders through Graphviz: DRAGLINT_DOT = the dot.exe DLT.DotExe finds; none = SKIP of F5a..F5c)
    var Dot: string:= DotExe;
    if Dot = '' then
      FSkip:= DotSkipReason
    else
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
    try
    Fx.CopyFixture('tests\fixtures\g51', 'g51');
    var Rdb: string:= TT4fDb.Guard(Fx.P('g51.sqlite'));
    var Rx: TDLProcResult:= RunEngine(Fx, ['index', Fx.P('g51'), '--db', Rdb]);
    var O1: string:= Fx.P('risk1');
    var A1: TDLProcResult:= TT17H3.Ask(Fx, 'risk', 'project', Rdb, O1, []);
    var M1: TJSONValue:= TT17H3.MetaOf(O1);
    try
      var E1: TJSONValue:= (if M1 = nil then nil else M1.FindValue('emitter'));
      FRec.Add(IdF5a, (Rx.ExitCode = 0) and (A1.ExitCode = 0) and (E1 <> nil) and (TT4s1.Str(E1, 'CoverageImported') = 'false') and (TT4s1.Str(E1, 'Note') = NoCoverageNote),
        A1.Both + #10 + (if E1 = nil then '' else E1.ToJSON));
    finally
      M1.Free;
    end;
    var Dt: string:= TT17H3.DotText(O1, 'graph.dot');
    FRec.Add(IdF5b, TRegEx.IsMatch(Dt, NoCoverageNote, [roIgnoreCase]) and not Dt.Contains('coverage 0.0%'), Dt);
    var Imp: TDLProcResult:= RunEngine(Fx, ['import-coverage', '--file', Fx.P('g51\coverage.xml'), '--db', Rdb]);
    var O2: string:= Fx.P('risk2');
    TT17H3.Ask(Fx, 'risk', 'project', Rdb, O2, []);
    var M2: TJSONValue:= TT17H3.MetaOf(O2);
    var Dt2: string:= TT17H3.DotText(O2, 'graph.dot');
    try
      var E2: TJSONValue:= (if M2 = nil then nil else M2.FindValue('emitter'));
      FRec.Add(IdF5c, (Imp.ExitCode = 0) and (E2 <> nil) and (TT4s1.Str(E2, 'CoverageImported') = 'true') and (TT4s1.Str(E2, 'Note') = '') and not Dt2.Contains('no coverage imported')  // dl:ok boolean-expression-complexity@9194 -- REVIEWED 2026-12-09 DTEST4F: the runner states this check as one conjunction
        and TRegEx.IsMatch(Dt2, 'coverage \d', [roIgnoreCase]), Imp.Both + #10 + Dt2);
    finally
      M2.Free;
    end;
    finally
      SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;

    // F7: purls
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sbom-libraries.json')));
    var Purls: TArray<string>:= nil;
    var BadList: string:= '';
    try
      if Cat is TJSONObject then
        for var Pair: TJSONPair in TJSONObject(Cat) do
          if Pair.JsonValue is TJSONArray then
            for var Item: TJSONValue in TJSONArray(Pair.JsonValue) do
              CollectPurl(Item, Purls)
          else
            CollectPurl(Pair.JsonValue, Purls);
    finally
      Cat.Free;
    end;
    var BadCount: Integer:= 0;
    for var P: string in Purls do
      if BadPurl(P) then
      begin
        Inc(BadCount);
        BadList:= BadList + (if BadList = '' then '' else ' ') + P;
      end;
    FRec.Add(IdF7a, (Length(Purls) > 0) and (BadCount = 0), BadList);
    FRec.Add(IdF7b, BadPurl('pkg:github/IndySockets/Indy'));
    // nit
    var L1: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\sbom\schema\README.txt')).Split([#10])[0].TrimRight([#13]);
    FRec.Add(IdN1, L1 = ReadmeLine1, L1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17V156Fix2bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V156Fix2bTest.T1S17V156Fix2bCheck(const pId: string);
begin
  if (FSkip <> '') and (pId.StartsWith('F5')) then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17V156Fix2bCheck', [IdS0, IdS1, IdF3a, IdF3b, IdF3c, IdF4a, IdF4b, IdF4c, IdF4d, IdF4e, IdF5a, IdF5b, IdF5c, IdF7a, IdF7b, IdN1]);
  TDUnitX.RegisterTestFixture(TDLT4fs17V156Fix2bTest);

end.
