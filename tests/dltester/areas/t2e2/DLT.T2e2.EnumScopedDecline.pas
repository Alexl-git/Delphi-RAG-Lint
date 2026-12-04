unit DLT.T2e2.EnumScopedDecline;

/// <summary>A bare read of a SCOPEDENUMS enum value is not bound (switch from host, include, nested include), unscoped enums and switches in dead branches still bind, qualified reads bind with member_accesses, the decline is counted in the index summary, and enum-bare-read-scoped flags exactly the three unbound reads.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (12 Checks -> 12 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_enum_scoped_decline.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fEnumScopedDeclineTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TScScoped / TScInc / TScNest carry scopedenums.</summary>
    [Test] procedure ScopedFactsFromHostIncludeNested;
    /// <summary>TScPlain, TScIncOff, TScIncDead, TScDeadIn carry nothing.</summary>
    [Test] procedure NegativeFactsCarryNothing;
    /// <summary>L10 csOne, L13 ciOne, L15 cnOne are not bound.</summary>
    [Test] procedure BareScopedReadsNotBound;
    /// <summary>L12 cpOne, L16 coOne, L18 cdOne, L19 cxOne bind to their enum values.</summary>
    [Test] procedure UnscopedReadsBind;
    /// <summary>L11 / L14 qualified scoped values are bound (both).</summary>
    [Test] procedure QualifiedScopedValuesBound;
    /// <summary>L11 / L14 produce member_accesses read rows with the right receiver type.</summary>
    [Test] procedure QualifiedMemberAccessRows;
    /// <summary>The store counts both qualified reads as Shape B (2) and resolver and store agree.</summary>
    [Test] procedure WrittenValuesShapeBCount;
    /// <summary>L17 bare ccOne binds to the const, not the scoped value.</summary>
    [Test] procedure ConstBeatsScopedValue;
    /// <summary>No bare ref anywhere is bound to a scoped value.</summary>
    [Test] procedure NoBareRefBoundToScopedValue;
    /// <summary>The decline is counted: scoped = 4.</summary>
    [Test] procedure DeclineIsCounted;
    /// <summary>enum-bare-read-scoped: hint at L10/L13/L15, L17 silent.</summary>
    [Test] procedure BareReadHintsAtThreeLines;
    /// <summary>enum-bare-read-scoped: exactly 3 findings.</summary>
    [Test] procedure BareReadNothingElse;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function FactOf(const pFacts, pType: string): string;
begin
  var M: TMatch:= TRegEx.Match(pFacts, '(?m)^\s*' + pType + '=(\S*)\s*$');
  if M.Success then  // dl:ok ifthen-to-if-expression@b6d6 -- REVIEWED 2026-12-03 DTEST2e-B: test data
    Result:= M.Groups[1].Value
  else
    Result:= '<missing>';
end;

function BindOf(const pBinds: string; pLine: Integer; const pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pBinds, '(?m)^\s*L' + IntToStr(pLine) + '\|' + pName + '\|(\S+)\s*$');
  if M.Success then  // dl:ok ifthen-to-if-expression@b6d6 -- REVIEWED 2026-12-03 DTEST2e-B: test data
    Result:= M.Groups[1].Value
  else
    Result:= '<no read ref>';
end;

function EbrAt(const pLines: TArray<string>; pLine: Integer; const pSev: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L.Contains('uScUse.pas:' + IntToStr(pLine) + ':') and L.Contains('[' + pSev + ']') then
      Inc(Result);
end;

procedure TDLT2fEnumScopedDeclineTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('enumsc');
  var Src: string:= TPath.Combine(FWork, 'src');
  TT2e.Put(TPath.Combine(Src, 'scon.inc'), '{$SCOPEDENUMS ON}');
  TT2e.Put(TPath.Combine(Src, 'scoff.inc'), '{$SCOPEDENUMS OFF}');
  TT2e.Put(TPath.Combine(Src, 'scnest.inc'), '{$I scon.inc}');
  TT2e.Put(TPath.Combine(Src, 'scdeadin.inc'), '''
    {$IFDEF E14_NEVER_DEFINED}
    {$SCOPEDENUMS ON}
    {$ENDIF}
    ''');
  TT2e.Put(TPath.Combine(Src, 'uScTypes.pas'), '''
    unit uScTypes;
    interface
    type
      TScPlain = (cpOne, cpTwo);
    {$SCOPEDENUMS ON}
      TScScoped = (csOne, csTwo);
      TScClash = (ccOne, ccTwo);
    {$SCOPEDENUMS OFF}
    {$I scon.inc}
      TScInc = (ciOne, ciTwo);
    {$I scoff.inc}
      TScIncOff = (coOne, coTwo);
    {$IFDEF E14_NEVER_DEFINED}
    {$I scon.inc}
    {$ENDIF}
      TScIncDead = (cdOne, cdTwo);
    {$I scnest.inc}
      TScNest = (cnOne, cnTwo);
    {$SCOPEDENUMS OFF}
    {$I scdeadin.inc}
      TScDeadIn = (cxOne, cxTwo);
    const
      ccOne = 7;
    implementation
    end.
    ''');
  TT2e.Put(TPath.Combine(Src, 'uScUse.pas'), '''
    unit uScUse;
    interface
    uses uScTypes;
    procedure P;
    implementation
    procedure P;
    var
      S: TScScoped; A: TScPlain; I: TScInc; N: TScNest; O: TScIncOff; D: TScIncDead; X: TScDeadIn; K: Integer;
    begin
      S := csOne;
      S := TScScoped.csTwo;
      A := cpOne;
      I := ciOne;
      I := TScInc.ciTwo;
      N := cnOne;
      O := coOne;
      K := ccOne;
      D := cdOne;
      X := cxOne;
    end;
    end.
    ''');
  var Manifest: string:= TPath.Combine(FWork, 'manifest.drag-lint.json');
  TT2e.Put(Manifest, '{' + #10 +
    '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },' + #10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "SecSc", "db": "sc.sqlite", "include": ["src"] } ] }' + #10 + '}');
  var Db: string:= TPath.Combine(FWork, 'out\sc.sqlite');
  var IdxOut: string:= TT2e.Eng(['index', '--all', '--config', Manifest, '--only', 'SecSc', '--jobs', '1'], FWork).Both;
  Assert.IsTrue(TFile.Exists(Db), 'manifest index did not create ' + Db + ': ' + IdxOut);
  var Facts: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select name || ''='' || coalesce(directives, '''') from symbols where kind = ''enum'' order by name'], FWork).Both;
  var Binds: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select ''L'' || r.start_line || ''|'' || r.name_text || ''|'' || coalesce(s.kind || '':'' || s.qualified_name, ''NULL'') ' +
    'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id ' +
    'where f.path like ''%uScUse.pas'' and r.kind = ''read'' and r.start_line between 10 and 19'], FWork).Both;
  var LintOut: string:= TT2e.Eng(['lint-all', '--db', Db, '--quiet'], FWork).Both;
  FO.Rec('ScopedFactsFromHostIncludeNested', (FactOf(Facts, 'TScScoped') = 'scopedenums') and (FactOf(Facts, 'TScInc') = 'scopedenums') and (FactOf(Facts, 'TScNest') = 'scopedenums'),
    'scoped=' + FactOf(Facts, 'TScScoped') + ' inc=' + FactOf(Facts, 'TScInc') + ' nest=' + FactOf(Facts, 'TScNest'));
  FO.Rec('NegativeFactsCarryNothing', (FactOf(Facts, 'TScPlain') = '') and (FactOf(Facts, 'TScIncOff') = '') and (FactOf(Facts, 'TScIncDead') = '') and (FactOf(Facts, 'TScDeadIn') = ''),
    'plain=' + FactOf(Facts, 'TScPlain') + ' off=' + FactOf(Facts, 'TScIncOff') + ' dead=' + FactOf(Facts, 'TScIncDead') + ' deadin=' + FactOf(Facts, 'TScDeadIn'));
  FO.Rec('BareScopedReadsNotBound', (BindOf(Binds, 10, 'csOne') = 'NULL') and (BindOf(Binds, 13, 'ciOne') = 'NULL') and (BindOf(Binds, 15, 'cnOne') = 'NULL'),
    BindOf(Binds, 10, 'csOne') + ' ' + BindOf(Binds, 13, 'ciOne') + ' ' + BindOf(Binds, 15, 'cnOne'));
  FO.Rec('UnscopedReadsBind', (BindOf(Binds, 12, 'cpOne') = 'enum_value:uScTypes.TScPlain.cpOne') and (BindOf(Binds, 16, 'coOne') = 'enum_value:uScTypes.TScIncOff.coOne') and
    (BindOf(Binds, 18, 'cdOne') = 'enum_value:uScTypes.TScIncDead.cdOne') and (BindOf(Binds, 19, 'cxOne') = 'enum_value:uScTypes.TScDeadIn.cxOne'),  // dl:ok large-magic-number@f5ef -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
    BindOf(Binds, 12, 'cpOne') + ' ' + BindOf(Binds, 16, 'coOne') + ' ' + BindOf(Binds, 18, 'cdOne') + ' ' + BindOf(Binds, 19, 'cxOne'));  // dl:ok large-magic-number@d7a2 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Q: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select count(*) from refs r join symbols s on s.id = r.symbol_id join files f on f.id = r.file_id ' +
    'where f.path like ''%uScUse.pas'' and s.qualified_name in (''uScTypes.TScScoped.csTwo'', ''uScTypes.TScInc.ciTwo'')'], FWork).Both;
  FO.Rec('QualifiedScopedValuesBound', TRegEx.IsMatch(Q, '(?m)^\s*2\s*$'), Q.Trim);
  var Ma: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select ''L'' || r.start_line || ''|'' || r.name_text || ''|'' || m.mode || ''|'' || coalesce(t.qualified_name, ''NULL'') ' +
    'from refs r join files f on f.id = r.file_id join member_accesses m on m.ref_id = r.id left join symbols t on t.id = m.receiver_type_symbol_id ' +
    'where f.path like ''%uScUse.pas'' and r.start_line in (11, 14)'], FWork).Both;
  FO.Rec('QualifiedMemberAccessRows', TRegEx.IsMatch(Ma, '(?m)^\s*L11\|csTwo\|read\|uScTypes\.TScScoped\s*$') and TRegEx.IsMatch(Ma, '(?m)^\s*L14\|ciTwo\|read\|uScTypes\.TScInc\s*$'), Ma.Trim);
  var EvAll: string:= '';
  for var L: string in IdxOut.Split([#10]) do
    if L.Contains('enum-values:') then
      EvAll:= EvAll + L + ' ';
  var M: TMatch:= TRegEx.Match(EvAll, '(\d+) qualified bound \(Shape B\)');
  var GotQual: Integer:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
  FO.Rec('WrittenValuesShapeBCount', (GotQual = 2) and EvAll.Contains('resolver and store agree'), 'qualified=' + IntToStr(GotQual) + ' line=' + EvAll);
  FO.Rec('ConstBeatsScopedValue', BindOf(Binds, 17, 'ccOne') = 'const:uScTypes.ccOne', BindOf(Binds, 17, 'ccOne'));  // dl:ok large-magic-number@8a7e -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Wrong: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select count(*) from refs r join symbols v on v.id = r.symbol_id join symbols e on e.id = v.parent_id ' +
    'where v.kind = ''enum_value'' and coalesce(r.receiver_text, '''') = '''' and e.directives = ''scopedenums'''], FWork).Both;
  FO.Rec('NoBareRefBoundToScopedValue', TRegEx.IsMatch(Wrong, '(?m)^\s*0\s*$'), Wrong.Trim);
  M:= TRegEx.Match(EvAll, 'scoped \(bare form unreachable\) (\d+)');
  var GotScoped: Integer:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
  FO.Rec('DeclineIsCounted', GotScoped = 4, 'scoped=' + IntToStr(GotScoped) + ' line=' + EvAll);  // dl:ok magic-literal@e70f -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Ebr: TArray<string>:= [];
  for var L: string in LintOut.Split([#10]) do
    if L.Contains('enum-bare-read-scoped') then
      Ebr:= Ebr + [L];
  FO.Rec('BareReadHintsAtThreeLines', (EbrAt(Ebr, 10, 'hint') = 1) and (EbrAt(Ebr, 13, 'hint') = 1) and (EbrAt(Ebr, 15, 'hint') = 1) and (EbrAt(Ebr, 17, 'warning') = 0), string.Join(' | ', Ebr));  // dl:ok large-magic-number@8cac -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('BareReadNothingElse', Length(Ebr) = 3, 'got ' + IntToStr(Length(Ebr)));  // dl:ok magic-literal@8fab -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
end;

procedure TDLT2fEnumScopedDeclineTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fEnumScopedDeclineTest.ScopedFactsFromHostIncludeNested;
begin
  FO.Expect('ScopedFactsFromHostIncludeNested');
end;

procedure TDLT2fEnumScopedDeclineTest.NegativeFactsCarryNothing;
begin
  FO.Expect('NegativeFactsCarryNothing');
end;

procedure TDLT2fEnumScopedDeclineTest.BareScopedReadsNotBound;
begin
  FO.Expect('BareScopedReadsNotBound');
end;

procedure TDLT2fEnumScopedDeclineTest.UnscopedReadsBind;
begin
  FO.Expect('UnscopedReadsBind');
end;

procedure TDLT2fEnumScopedDeclineTest.QualifiedScopedValuesBound;
begin
  FO.Expect('QualifiedScopedValuesBound');
end;

procedure TDLT2fEnumScopedDeclineTest.QualifiedMemberAccessRows;
begin
  FO.Expect('QualifiedMemberAccessRows');
end;

procedure TDLT2fEnumScopedDeclineTest.WrittenValuesShapeBCount;
begin
  FO.Expect('WrittenValuesShapeBCount');
end;

procedure TDLT2fEnumScopedDeclineTest.ConstBeatsScopedValue;
begin
  FO.Expect('ConstBeatsScopedValue');
end;

procedure TDLT2fEnumScopedDeclineTest.NoBareRefBoundToScopedValue;
begin
  FO.Expect('NoBareRefBoundToScopedValue');
end;

procedure TDLT2fEnumScopedDeclineTest.DeclineIsCounted;
begin
  FO.Expect('DeclineIsCounted');
end;

procedure TDLT2fEnumScopedDeclineTest.BareReadHintsAtThreeLines;
begin
  FO.Expect('BareReadHintsAtThreeLines');
end;

procedure TDLT2fEnumScopedDeclineTest.BareReadNothingElse;
begin
  FO.Expect('BareReadNothingElse');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fEnumScopedDeclineTest);

end.
