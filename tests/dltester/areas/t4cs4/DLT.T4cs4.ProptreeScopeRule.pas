unit DLT.T4cs4.ProptreeScopeRule;

/// <summary>Twin of run_proptree_scope_rule.ps1: direct regression coverage for PickAncestorCandidateByScope, the shared same-unit -> uses -> framework-prefix -> decline rule that disambiguates a same-named ancestor candidate. Every case routes an ambiguous name through a TYPE ALIAS ancestor (`TAliasSrcN = TThingN;`) so proptree's bare-property-type resolution (a redeclared `property Marker;`) takes the live path; a wrong pick shows up as the decoy's type and a decline as the literal 'unknown'. Cases: 1 same-unit wins; 2 a unique uses-named candidate wins; 3 two uses-named candidates decline; 4 two same-prefix candidates decline; 5/6 an undotted scope with no derivable anchor declines; 7 exactly one same-framework-prefix candidate wins.</summary>
/// <remarks>16 runner checks (index + 15 case checks) -> 16 tests, 1:1. The 18 fixture units are written by the twin (the candidate units share one generator; the six scope units are spelled out). proptree is run with --no-write-back so the index is not changed by the query. Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_scope_rule.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ProptreeScopeRuleTest = class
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
    procedure T1ScopeRuleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  UNKNOWN = 'unknown';
  ID_INDEX = 'index exits 0';
  ID_1A = 'TRoot1.Marker resolves to same-unit ''TMark1Same''';
  ID_1B = 'TRoot1.Marker is NOT the decoy ''TMark1Decoy''';
  ID_2A = 'TRoot2.Marker resolves to used-unit ''TMark2Real''';
  ID_2B = 'TRoot2.Marker is NOT the decoy ''TMark2Decoy''';
  ID_3A = 'TRoot3.Marker is NOT ''TMarkA3'' (would be an array-order guess)';
  ID_3B = 'TRoot3.Marker is NOT ''TMarkB3'' (would be an array-order guess)';
  ID_3C = 'TRoot3.Marker stays ''unknown'' (genuine decline)';
  ID_4A = 'TRoot4.Marker is NOT ''TMarkA4''';
  ID_4B = 'TRoot4.Marker is NOT ''TMarkB4''';
  ID_4C = 'TRoot4.Marker stays ''unknown'' (genuine decline)';
  ID_5A = 'TRoot5.Marker is NOT ''TMarkOther5'' (no wildcard fallback)';
  ID_5B = 'TRoot5.Marker stays ''unknown'' (genuine decline)';
  ID_7A = 'TRoot7.Marker resolves to the Vcl candidate ''TMarkVcl7''';
  ID_7B = 'TRoot7.Marker is NOT the FMX decoy ''TMarkFmx7''';
  ID_7C = 'TRoot7.Marker is NOT ''unknown'' (rule 3 must actually decide, not just decline)';

/// <summary>A candidate unit: an enum type and a class TThingN whose published Marker has that enum type.</summary>
function Cand(const pUnit, pEnum, pThing, pLit1, pLit2: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10'interface'#10'type'#10'  ' + pEnum + ' = (' + pLit1 + ', ' + pLit2 + ');'#10
    + '  ' + pThing + ' = class(TObject)'#10'  private'#10'    FMarker: ' + pEnum + ';'#10'  published'#10
    + '    property Marker: ' + pEnum + ' read FMarker write FMarker;'#10'  end;'#10'implementation'#10'end.'#10;
end;

/// <summary>A scope unit: an alias ancestor and a root class whose bare `property Marker;` must bridge through it.</summary>
function Scope(const pUnit, pUses, pAlias, pRoot, pThing: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10'interface'#10 + (if pUses = '' then '' else 'uses'#10'  ' + pUses + ';'#10)
    + 'type'#10'  ' + pAlias + ' = ' + pThing + ';'#10'  ' + pRoot + ' = class(' + pAlias + ')'#10'  published'#10
    + '    property Marker;'#10'  end;'#10'implementation'#10'end.'#10;
end;

procedure PutAll(pFx: TC4Fx);
begin
  // Case 1: same-unit candidate wins (rule 1).
  pFx.Put('fixture\Scope1Kit.pas', '''
    unit Scope1Kit;
    interface
    type
      TMark1Same = (m1sA, m1sB);
      TThing1 = class(TObject)  // dl:ok rtti-unavailable@c5eb -- REVIEWED 2026-12-07 LINT168: fixture text: TThing1 is source text written into the engine input of the rule under test, it is never compiled or streamed
      private
        FMarker: TMark1Same;
      published
        property Marker: TMark1Same read FMarker write FMarker;
      end;
      TAliasSrc1 = TThing1;
      TRoot1 = class(TAliasSrc1)
      published
        property Marker;
      end;
    implementation
    end.
    ''');
  pFx.Put('fixture\Decoy1Kit.pas', Cand('Decoy1Kit', 'TMark1Decoy', 'TThing1', 'm1dA', 'm1dB'));
  // Case 2: a uses-named candidate wins when unique (rule 2).
  pFx.Put('fixture\Real2Kit.pas', Cand('Real2Kit', 'TMark2Real', 'TThing2', 'm2rA', 'm2rB'));
  pFx.Put('fixture\Decoy2Kit.pas', Cand('Decoy2Kit', 'TMark2Decoy', 'TThing2', 'm2dA', 'm2dB'));
  pFx.Put('fixture\Scope2Kit.pas', Scope('Scope2Kit', 'Real2Kit', 'TAliasSrc2', 'TRoot2', 'TThing2'));
  // Case 3: two uses-named candidates -> decline.
  pFx.Put('fixture\UsesA3Kit.pas', Cand('UsesA3Kit', 'TMarkA3', 'TThing3', 'a3X', 'a3Y'));
  pFx.Put('fixture\UsesB3Kit.pas', Cand('UsesB3Kit', 'TMarkB3', 'TThing3', 'b3X', 'b3Y'));
  pFx.Put('fixture\Scope3Kit.pas', Scope('Scope3Kit', 'UsesA3Kit, UsesB3Kit', 'TAliasSrc3', 'TRoot3', 'TThing3'));
  // Case 4: two same-framework-prefix candidates -> decline.
  pFx.Put('fixture\Vcl.CandA4.pas', Cand('Vcl.CandA4', 'TMarkA4', 'TThing4', 'a4X', 'a4Y'));
  pFx.Put('fixture\Vcl.CandB4.pas', Cand('Vcl.CandB4', 'TMarkB4', 'TThing4', 'b4X', 'b4Y'));
  pFx.Put('fixture\Vcl.Scope4.pas', Scope('Vcl.Scope4', '', 'TAliasSrc4', 'TRoot4', 'TThing4'));
  // Case 5/6: undotted scope, no derivable anchor.
  pFx.Put('fixture\Vcl.Controls5.pas', Cand('Vcl.Controls5', 'TMarkVclDotted5', 'TThing5', 'v5X', 'v5Y'));
  pFx.Put('fixture\Other5Kit.pas', Cand('Other5Kit', 'TMarkOther5', 'TThing5', 'o5X', 'o5Y'));
  pFx.Put('fixture\VclKit5.pas', Scope('VclKit5', '', 'TAliasSrc5', 'TRoot5', 'TThing5'));
  // Case 7: exactly one same-framework-prefix candidate -> rule 3 wins.
  pFx.Put('fixture\Vcl.Cand7.pas', Cand('Vcl.Cand7', 'TMarkVcl7', 'TThing7', 'v7X', 'v7Y'));
  pFx.Put('fixture\FMX.Cand7.pas', Cand('FMX.Cand7', 'TMarkFmx7', 'TThing7', 'f7X', 'f7Y'));
  pFx.Put('fixture\Vcl.Scope7.pas', Scope('Vcl.Scope7', '', 'TAliasSrc7', 'TRoot7', 'TThing7'));
end;

/// <summary>The runner's Get-MarkerType: the type of the leaf 'Marker' of `proptree --qname`; '&lt;null&gt;' when there is no such leaf.</summary>
function MarkerType(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb, '--no-write-back']);
  Result:= '<null>';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if J <> nil then
      for var O: TJSONObject in C4Objs(J, 'properties') do
        if C4Str(O, 'path') = 'Marker' then
          Exit(C4Str(O, 'type'));
  finally
    J.Free;
  end;
end;

procedure TDLT4cs4ProptreeScopeRuleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4scoperule');
  try
    PutAll(Fx);
    var Db: string:= Fx.P('scoperule.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var T1: string:= MarkerType(Fx, Db, 'Scope1Kit.TRoot1');
    FRec.Add(ID_1A, T1 = 'TMark1Same', 'type=' + T1);
    FRec.Add(ID_1B, T1 <> 'TMark1Decoy', 'type=' + T1);
    var T2: string:= MarkerType(Fx, Db, 'Scope2Kit.TRoot2');
    FRec.Add(ID_2A, T2 = 'TMark2Real', 'type=' + T2);
    FRec.Add(ID_2B, T2 <> 'TMark2Decoy', 'type=' + T2);
    var T3: string:= MarkerType(Fx, Db, 'Scope3Kit.TRoot3');
    FRec.Add(ID_3A, T3 <> 'TMarkA3', 'type=' + T3);
    FRec.Add(ID_3B, T3 <> 'TMarkB3', 'type=' + T3);
    FRec.Add(ID_3C, T3 = UNKNOWN, 'type=' + T3);
    var T4: string:= MarkerType(Fx, Db, 'Vcl.Scope4.TRoot4');
    FRec.Add(ID_4A, T4 <> 'TMarkA4', 'type=' + T4);
    FRec.Add(ID_4B, T4 <> 'TMarkB4', 'type=' + T4);
    FRec.Add(ID_4C, T4 = UNKNOWN, 'type=' + T4);
    var T5: string:= MarkerType(Fx, Db, 'VclKit5.TRoot5');
    FRec.Add(ID_5A, T5 <> 'TMarkOther5', 'type=' + T5);
    FRec.Add(ID_5B, T5 = UNKNOWN, 'type=' + T5);
    var T7: string:= MarkerType(Fx, Db, 'Vcl.Scope7.TRoot7');
    FRec.Add(ID_7A, T7 = 'TMarkVcl7', 'type=' + T7);
    FRec.Add(ID_7B, T7 <> 'TMarkFmx7', 'type=' + T7);
    FRec.Add(ID_7C, T7 <> UNKNOWN, 'type=' + T7);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4ProptreeScopeRuleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ProptreeScopeRuleTest.T1ScopeRuleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ScopeRuleCheck', [ID_INDEX, ID_1A, ID_1B, ID_2A, ID_2B, ID_3A, ID_3B, ID_3C, ID_4A, ID_4B, ID_4C, ID_5A, ID_5B, ID_7A, ID_7B, ID_7C]);
  TDUnitX.RegisterTestFixture(TDLT4cs4ProptreeScopeRuleTest);

end.
