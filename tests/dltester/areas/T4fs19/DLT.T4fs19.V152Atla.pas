unit DLT.T4fs19.V152Atla;

/// <summary>Twin of run_v152_ATLA.ps1: the 1.52 ATLA acceptance checks (gap-matrix set A) -- the rules catalog rows (reserved-word-identifier and implicit-package-import ON; architecture-contract-content and noreturn-returns not ids), contract-unit-declares-class through a drag-lint.json "contractUnits" glob read from DRAGLINT_MANIFEST (positive, exception-class / class-reference control, non-matching glob control, no double report for a *.Contract unit), and implicit-package-import on a package whose units sit one folder below the .dpk (positive + outside-contains control).</summary>
/// <remarks>Twin of run_v152_ATLA.ps1. The same 10 checks, one per runner Check, same arms and conditions. Spawns the private engine (rules --json, lint --json); DRAGLINT_MANIFEST is set around the glob arms and restored in a finally exactly as the runner does. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_ATLA.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V152AtlaTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the engine calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19V152AtlaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common;

const
  CRule = 'contract-unit-declares-class';
  CRuleImplicit = 'implicit-package-import';
  CGlobLine = 11;
  CImplicitLine = 5;

/// <summary>The runner's Lint: lint --json is a bare array; returns the start_line of every finding of pRule.</summary>
function LintLines(pFx: TC4Fx; const pFile, pCfg, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  var Txt: string:= Trim(TT3.Go(pFx, ['lint', pFile, '--config', pCfg, '--json']).StdOut);
  if Txt = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = pRule) then
          Result:= Result + [TJSONObject(E).GetValue<Integer>('start_line', 0)];
  finally
    J.Free;
  end;
end;

/// <summary>The runner's Manifest: the engine dir's drag-lint.json (when present) plus contractUnits = pGlobs, written under the scratch dir; returns its path.</summary>
function WriteManifest(pFx: TC4Fx; const pName: string; const pGlobs: array of string): string;
begin
  var Obj: TJSONObject:= nil;
  var Src: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'drag-lint.json');
  if TFile.Exists(Src) then
    Obj:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Src)) as TJSONObject;
  if Obj = nil then
    Obj:= TJSONObject.Create;
  try
    var Arr: TJSONArray:= TJSONArray.Create;
    for var G: string in pGlobs do
      Arr.Add(G);
    Obj.RemovePair('contractUnits').Free;
    Obj.AddPair('contractUnits', Arr);
    pFx.Put(pName, Obj.ToJSON);
  finally
    Obj.Free;
  end;
  Result:= pFx.P(pName);
end;

procedure TDLT4fs19V152AtlaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-atla');
  try
    // 1. catalog
    var Rules: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Arr: TJSONArray:= nil;
      if Rules is TJSONArray then
        Arr:= TJSONArray(Rules)
      else if (Rules is TJSONObject) and (TJSONObject(Rules).GetValue('rules') is TJSONArray) then
        Arr:= TJSONArray(TJSONObject(Rules).GetValue('rules'));
      var Ids: TArray<string>:= nil;
      var Enabled: TArray<Boolean>:= nil;
      if Arr <> nil then
        for var E: TJSONValue in Arr do
        begin
          Ids:= Ids + [TJSONObject(E).GetValue<string>('id', '')];
          Enabled:= Enabled + [TJSONObject(E).GetValue<Boolean>('default_enabled', False)];
        end;
      var Has: TFunc<string, Integer>:=
        function(pId: string): Integer
        begin
          Result:= -1;
          for var I: Integer:= 0 to High(Ids) do
            if Ids[I] = pId then
              Exit(I);
        end;
      var R1: Integer:= Has('reserved-word-identifier');
      FRec.Add('catalog: reserved-word-identifier is ON', (R1 >= 0) and Enabled[R1], 'rules=' + IntToStr(Length(Ids)));
      var R2: Integer:= Has(CRuleImplicit);
      FRec.Add('catalog: implicit-package-import is ON', (R2 >= 0) and Enabled[R2], 'rules=' + IntToStr(Length(Ids)));
      FRec.Add('catalog: no architecture-contract-content id (expansion of contract-unit-declares-class)', Has('architecture-contract-content') < 0, '');
      FRec.Add('catalog: no noreturn-returns id (parked: needs an extractor fact)', Has('noreturn-returns') < 0, '');
    finally
      Rules.Free;
    end;

    // 2. contract glob
    Fx.Put('enable.json', '{ "enabled": ["contract-unit-declares-class"] }');
    var Cfg: string:= Fx.P('enable.json');
    var Fixture: string:= TDLPaths.Repo('tests\lint\architecture-contract-content.pas');
    var Saved: string:= GetEnvironmentVariable('DRAGLINT_MANIFEST');
    try
      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(WriteManifest(Fx, 'manifest-a.json', ['App.Orders.*'])));
      var F: TArray<Integer>:= LintLines(Fx, Fixture, Cfg, CRule);
      var At11: Integer:= 0;
      for var L: Integer in F do
        if L = CGlobLine then
          Inc(At11);
      FRec.Add('contract glob: TOrderList (line 11) reported', At11 = 1, 'lines=' + TT3.Show(F));
      FRec.Add('contract glob: exception class and class reference not reported', Length(F) = 1, 'lines=' + TT3.Show(F));

      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(WriteManifest(Fx, 'manifest-b.json', ['Other.*'])));
      F:= LintLines(Fx, Fixture, Cfg, CRule);
      FRec.Add('contract glob: a non-matching glob stays silent', Length(F) = 0, 'lines=' + TT3.Show(F));

      // 3. no double report
      Fx.Put('App.Orders.Contract.pas', 'unit App.Orders.Contract;'#10'interface'#10'type'#10'  TOrderList = class'#10'  end;'#10'implementation'#10'end.'#10);
      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(WriteManifest(Fx, 'manifest-c.json', ['*.Contract'])));
      F:= LintLines(Fx, Fx.P('App.Orders.Contract.pas'), Cfg, CRule);
      FRec.Add('suffix unit + matching glob: reported once (got 1)', Length(F) = 1, 'got ' + IntToStr(Length(F)));
    finally
      if Saved = '' then
        SetEnvironmentVariable('DRAGLINT_MANIFEST', nil)
      else
        SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Saved));
    end;

    // 4. implicit-package-import in a package whose units sit one folder below the .dpk
    Fx.Put('pkg\AtlaPkg.dpk', 'package AtlaPkg;'#10'requires'#10'  rtl;'#10'contains'#10'  AtlaA in ''src\AtlaA.pas'';'#10'end.'#10);
    Fx.Put('pkg\src\AtlaA.pas', 'unit AtlaA;'#10'interface'#10'uses'#10'  System.SysUtils,'#10'  AtlaB'#10'  {$IFDEF MSWINDOWS}, AtlaC{$ENDIF};'#10'implementation'#10'end.'#10);  // 2.8: a use under a directive is not reported
    Fx.Put('pkg\src\AtlaB.pas', 'unit AtlaB;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('pkg\src\AtlaC.pas', 'unit AtlaC;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('none.json', '{ }');
    var G: TArray<Integer>:= LintLines(Fx, Fx.P('pkg\src\AtlaA.pas'), Fx.P('none.json'), CRuleImplicit);
    FRec.Add('implicit-package-import: AtlaB (line 5) reported from the parent-folder package', (Length(G) = 1) and (G[0] = CImplicitLine), 'lines=' + TT3.Show(G));
    G:= LintLines(Fx, Fx.P('pkg\src\AtlaB.pas'), Fx.P('none.json'), CRuleImplicit);
    FRec.Add('implicit-package-import: a unit outside contains is not checked', Length(G) = 0, 'lines=' + TT3.Show(G));

    // 2.8: the package of a newer compiler version beside it has the used unit, so the older one is only out of date
    Fx.Put('pkg\AtlaPkgNew.dpk', 'package AtlaPkgNew;'#10'requires'#10'  rtl;'#10'contains'#10'  AtlaA in ''src\AtlaA.pas'','#10'  AtlaB in ''src\AtlaB.pas'';'#10'end.'#10);
    G:= LintLines(Fx, Fx.P('pkg\src\AtlaA.pas'), Fx.P('none.json'), CRuleImplicit);
    FRec.Add('implicit-package-import: silent when a package beside it has the unit', Length(G) = 0, 'lines=' + TT3.Show(G));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19V152AtlaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V152AtlaTest.T1S19V152AtlaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19V152AtlaCheck', ['catalog: reserved-word-identifier is ON', 'catalog: implicit-package-import is ON',
    'catalog: no architecture-contract-content id (expansion of contract-unit-declares-class)',
    'catalog: no noreturn-returns id (parked: needs an extractor fact)',
    'contract glob: TOrderList (line 11) reported', 'contract glob: exception class and class reference not reported',
    'contract glob: a non-matching glob stays silent', 'suffix unit + matching glob: reported once (got 1)',
    'implicit-package-import: AtlaB (line 5) reported from the parent-folder package',
    'implicit-package-import: a unit outside contains is not checked',
    'implicit-package-import: silent when a package beside it has the unit']);
  TDUnitX.RegisterTestFixture(TDLT4fs19V152AtlaTest);

end.
