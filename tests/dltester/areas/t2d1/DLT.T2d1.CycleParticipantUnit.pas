unit DLT.T2d1.CycleParticipantUnit;

/// <summary>Lint rule cycle-participant-unit: one info finding on each member's `unit` line of a circular-uses
/// group (interface and implementation-only variants), none on a bystander, the per-file view of a non-anchor
/// member, and the controls (circular-uses sees the same cycle; the rule is ON by default since 1.67).</summary>
/// <remarks>Twin of tests\autotest\run_cycle_participant_unit.ps1 (9 checks -> 9 tests). Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cycle_participant_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1CycleParticipantUnitTest = class
  strict private
    FWork, FIntf, FImpl, FDbI, FDbP: string;
    function Findings(const pArgs: array of string; const pRule: string): TArray<string>;
    function Where(const pLines: TArray<string>): string;
    function CountMatch(const pLines: TArray<string>; const pPattern: string): Integer;
  public
    /// <summary>Writes both fixtures and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: both fixture indexes were built.</summary>
    [Test] procedure V_IndexesBuilt;
    /// <summary>T1: exactly uA and uB, each anchored on its unit line (3).</summary>
    [Test] procedure T1_UaUbLine3;
    /// <summary>T1b: both say the coupling runs through an INTERFACE.</summary>
    [Test] procedure T1b_Interface;
    /// <summary>T1c: the message names the group and points at cycles --plan.</summary>
    [Test] procedure T1c_GroupAndPlan;
    /// <summary>T2: the bystander gets no finding.</summary>
    [Test] procedure T2_Bystander;
    /// <summary>T3: per-file lint of uB shows its finding.</summary>
    [Test] procedure T3_PerFile;
    /// <summary>T4: an implementation-only cycle: two findings saying implementation-only.</summary>
    [Test] procedure T4_ImplOnly;
    /// <summary>P1: control, circular-uses sees the same cycle.</summary>
    [Test] procedure P1_CircularUsesSame;
    /// <summary>P2: control, the rule is ON by default since 1.67 (DEFAULTS167): a plain lint-all prints exactly the T1 findings.</summary>
    [Test] procedure P2_OnByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.T2d1.Common;

function UnitText(const pName, pIntfUses, pImplUses: string): string;
begin
  var Iu: string:= '';
  if pIntfUses <> '' then
    Iu:= #10'uses ' + pIntfUses + ';'#10;
  var Mu: string:= '';
  if pImplUses <> '' then
    Mu:= #10'uses ' + pImplUses + ';'#10;
  Result:= '{ header comment }'#10#10'unit ' + pName + ';'#10#10'interface' + Iu + #10'procedure Go' + pName + ';'#10#10'implementation' + Mu +
    #10'procedure Go' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

function TDLT2d1CycleParticipantUnitTest.Findings(const pArgs: array of string; const pRule: string): TArray<string>;
begin
  Result:= nil;
  var R:= TDA.Run(pArgs, FWork);
  for var L: string in R.Both.Split([#10]) do
    if L.Contains(' ' + pRule + ': ') then
      Result:= Result + [L.TrimRight([#13])];
end;

function TDLT2d1CycleParticipantUnitTest.Where(const pLines: TArray<string>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var Line: string in pLines do
    begin
      var M: TMatch:= TRegEx.Match(Line, '([^\\/]+\.pas):(\d+):');
      if M.Success then
        L.Add(M.Groups[1].Value + ':' + M.Groups[2].Value)
      else
        L.Add('');
    end;
    L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

function TDLT2d1CycleParticipantUnitTest.CountMatch(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TDA.RxCs(L, pPattern) then
      Inc(Result);
end;

procedure TDLT2d1CycleParticipantUnitTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-cycpart');
  FIntf:= TPath.Combine(FWork, 'intf');
  FImpl:= TPath.Combine(FWork, 'impl');
  TDirectory.CreateDirectory(FIntf);
  TDirectory.CreateDirectory(FImpl);
  TDA.Write(TPath.Combine(FIntf, 'uA.pas'), UnitText('uA', 'uB', ''));
  TDA.Write(TPath.Combine(FIntf, 'uB.pas'), UnitText('uB', '', 'uA'));
  TDA.Write(TPath.Combine(FIntf, 'uBystander.pas'), UnitText('uBystander', '', ''));
  TDA.Write(TPath.Combine(FIntf, 'App.dpr'), 'program App;'#10'uses'#10'  uA in ''uA.pas'','#10'  uB in ''uB.pas'','#10 +
    '  uBystander in ''uBystander.pas'';'#10'begin'#10'end.'#10);
  TDA.Write(TPath.Combine(FImpl, 'uP.pas'), UnitText('uP', '', 'uQ'));
  TDA.Write(TPath.Combine(FImpl, 'uQ.pas'), UnitText('uQ', '', 'uP'));
  TDA.Write(TPath.Combine(FImpl, 'Imp.dpr'), 'program Imp;'#10'uses'#10'  uP in ''uP.pas'','#10'  uQ in ''uQ.pas'';'#10'begin'#10'end.'#10);
  FDbI:= TPath.Combine(FWork, 'intf.sqlite');
  FDbP:= TPath.Combine(FWork, 'impl.sqlite');
  TDA.Run(['index', '--project', TPath.Combine(FIntf, 'App.dpr'), '--db', FDbI], FWork);
  TDA.Run(['index', '--project', TPath.Combine(FImpl, 'Imp.dpr'), '--db', FDbP], FWork);
end;

procedure TDLT2d1CycleParticipantUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CycleParticipantUnitTest.V_IndexesBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDbI) and TFile.Exists(FDbP), 'both fixture indexes were built');
end;

procedure TDLT2d1CycleParticipantUnitTest.T1_UaUbLine3;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI, '--rule', 'cycle-participant-unit'], 'cycle-participant-unit');
  Assert.AreEqual('uA.pas:3,uB.pas:3', Where(F), 'findings by file:line');
end;

procedure TDLT2d1CycleParticipantUnitTest.T1b_Interface;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI, '--rule', 'cycle-participant-unit'], 'cycle-participant-unit');
  Assert.AreEqual(2, CountMatch(F, 'INTERFACE coupling'), string.Join(' | ', F));
end;

procedure TDLT2d1CycleParticipantUnitTest.T1c_GroupAndPlan;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI, '--rule', 'cycle-participant-unit'], 'cycle-participant-unit');
  var N: Integer:= 0;
  for var L: string in F do
    if TDA.RxCs(L, '\(uA, uB\)') and TDA.RxCs(L, 'cycles --plan') then
      Inc(N);
  Assert.AreEqual(2, N, string.Join(' | ', F));
end;

procedure TDLT2d1CycleParticipantUnitTest.T2_Bystander;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI, '--rule', 'cycle-participant-unit'], 'cycle-participant-unit');
  Assert.AreEqual(0, CountMatch(F, 'uBystander'), string.Join(' | ', F));
end;

procedure TDLT2d1CycleParticipantUnitTest.T3_PerFile;
begin
  var F: TArray<string>:= Findings(['lint', TPath.Combine(FIntf, 'uB.pas'), '--db', FDbI, '--rule', 'cycle-participant-unit'],
    'cycle-participant-unit');
  Assert.AreEqual(1, Integer(Length(F)), string.Join(' | ', F));
  Assert.AreEqual('uB.pas:3', Where(F), 'anchor');
end;

procedure TDLT2d1CycleParticipantUnitTest.T4_ImplOnly;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbP, '--rule', 'cycle-participant-unit'], 'cycle-participant-unit');
  Assert.AreEqual(2, Integer(Length(F)), string.Join(' | ', F));
  Assert.AreEqual(2, CountMatch(F, 'implementation-only'), string.Join(' | ', F));
end;

procedure TDLT2d1CycleParticipantUnitTest.P1_CircularUsesSame;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI, '--rule', 'circular-uses'], 'circular-uses');
  Assert.AreEqual(1, Integer(Length(F)), string.Join(' | ', F));
  Assert.IsTrue(TDA.RxCs(F[0], 'uA') and TDA.RxCs(F[0], 'uB'), F[0]);
end;

procedure TDLT2d1CycleParticipantUnitTest.P2_OnByDefault;
begin
  var F: TArray<string>:= Findings(['lint-all', '--db', FDbI], 'cycle-participant-unit');
  Assert.AreEqual('uA.pas:3,uB.pas:3', Where(F), string.Join(' | ', F));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CycleParticipantUnitTest);

end.
