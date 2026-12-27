unit DLT.T4bs6.Rcg3Rules;

/// <summary>Twin of run_v167_RCG3_rules.ps1 (DTEST4B slice 6, 1.68): RC-G3 (PLAN-RULES-167 P2.3): five rules; file-exists-toctou ON by default since 1.67, the other four OFF -- FIRE lines, plain lint ON / OFF, overlap with the near rules, the catalog rows.</summary>
/// <remarks>Same 49 checks as the runner (one test per Check line); the case table and the per-rule logic live in DLT.T4bs6.Rcg. Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCG3_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6Rcg3RulesTest = class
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
    procedure T1Rcg3RulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4bs6.Rcg;

procedure TDLT4bs6Rcg3RulesTest.SetupFixture;  // dl:ok duplicate-code@83b9 -- REVIEWED 2026-12-07 DTEST4B: each RCG twin holds its own runner case table (1:1 with the runner); the shared logic already lives in TT6Rcg, the rest is per-runner data
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6rcg3');
  try
    var Cases: TArray<TRcgCase>:= [
      TT6Rcg.Mk('dunitx-expected-exception-without-fail', 'tests\fixtures\v167\rcg3\DunitxExpect.pas', '', 'other', 'warning', 0, False, ['dunitx-test-without-assert', 'try-except-swallowed'], '', ''),
      TT6Rcg.Mk('inline-declaration-captured-by-anonymous', 'tests\fixtures\v167\rcg3\InlineCapture.pas', '', 'bug-patterns', 'warning', 0, False, ['closure-captures-loop-local'], '', ''),
      TT6Rcg.Mk('monitor-wait-not-in-loop', 'tests\fixtures\v167\rcg3\MonitorWait.pas', '', 'concurrency', 'warning', 2, False, ['wait-while-holding-lock'], '', ''),
      TT6Rcg.Mk('raise-in-hash-or-tostring', 'tests\fixtures\v167\rcg3\RaiseHash.pas', '', 'bug-patterns', 'warning', 2, False, ['raise-in-destructor', 'raise-bare-exception'], '', ''),
      TT6Rcg.Mk('file-exists-toctou', 'tests\lint\file-exists-toctou.pas', '', 'security', 'hint', 2, True, ['stat-gated-destructive'], '', '')];
    TT6Rcg.Cases(FRec, Fx, Cases, True, False);
    TT6Rcg.Catalog(FRec, Fx, Cases, False);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6Rcg3RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6Rcg3RulesTest.T1Rcg3RulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: dunitx-expected-exception-without-fail
// positive-control: inline-declaration-captured-by-anonymous
// positive-control: monitor-wait-not-in-loop
// positive-control: raise-in-hash-or-tostring

initialization
  TC4Registry.Add('T1Rcg3RulesCheck', [
    'fires DunitxExpect L36',
    'dunitx-expected-exception-without-fail silent elsewhere in DunitxExpect (1 FIRE line(s))',
    'dunitx-expected-exception-without-fail has firing controls (1 >= 1)',
    'dunitx-expected-exception-without-fail OFF by default: a plain lint reports 0',
    'overlap dunitx-expected-exception-without-fail L36: near rules silent (others: none)',
    'fires InlineCapture L27',
    'fires InlineCapture L101',
    'fires InlineCapture L106',
    'fires InlineCapture L111',
    'fires InlineCapture L116',
    'fires InlineCapture L121',
    'inline-declaration-captured-by-anonymous silent elsewhere in InlineCapture (6 FIRE line(s))',
    'inline-declaration-captured-by-anonymous has firing controls (6 >= 1)',
    'inline-declaration-captured-by-anonymous OFF by default: a plain lint reports 0',
    'overlap inline-declaration-captured-by-anonymous L27: near rules silent (others: none)',
    'overlap inline-declaration-captured-by-anonymous L101: near rules silent (others: none)',
    'overlap inline-declaration-captured-by-anonymous L106: near rules silent (others: none)',
    'overlap inline-declaration-captured-by-anonymous L111: near rules silent (others: none)',
    'overlap inline-declaration-captured-by-anonymous L116: near rules silent (others: none)',
    'overlap inline-declaration-captured-by-anonymous L121: near rules silent (others: none)',
    'fires MonitorWait L28',
    'fires MonitorWait L40',
    'monitor-wait-not-in-loop silent elsewhere in MonitorWait (2 FIRE line(s))',
    'monitor-wait-not-in-loop has firing controls (2 >= 2)',
    'monitor-wait-not-in-loop OFF by default: a plain lint reports 0',
    'overlap monitor-wait-not-in-loop L28: near rules silent (others: none)',
    'overlap monitor-wait-not-in-loop L40: near rules silent (others: used-before-assignment)',
    'fires RaiseHash L26',
    'fires RaiseHash L35',
    'raise-in-hash-or-tostring silent elsewhere in RaiseHash (2 FIRE line(s))',
    'raise-in-hash-or-tostring has firing controls (2 >= 2)',
    'raise-in-hash-or-tostring OFF by default: a plain lint reports 0',
    'overlap raise-in-hash-or-tostring L26: near rules silent (others: none)',
    'overlap raise-in-hash-or-tostring L35: near rules silent (others: none)',
    'fires file-exists-toctou L17',
    'fires file-exists-toctou L22',
    'file-exists-toctou silent elsewhere in file-exists-toctou (2 FIRE line(s))',
    'near-miss file-exists-toctou L40 silent',
    'near-miss file-exists-toctou L41 silent',
    'near-miss file-exists-toctou L42 silent',
    'file-exists-toctou has firing controls (2 >= 2)',
    'file-exists-toctou ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines',
    'overlap file-exists-toctou L17: near rules silent (others: default-encoding-io)',
    'overlap file-exists-toctou L22: near rules silent (others: none)',
    'rules lists dunitx-expected-exception-without-fail (other, warning, enabled=false)',
    'rules lists inline-declaration-captured-by-anonymous (bug-patterns, warning, enabled=false)',
    'rules lists monitor-wait-not-in-loop (concurrency, warning, enabled=false)',
    'rules lists raise-in-hash-or-tostring (bug-patterns, warning, enabled=false)',
    'rules lists file-exists-toctou (security, hint, enabled=false)']);
  TDUnitX.RegisterTestFixture(TDLT4bs6Rcg3RulesTest);

end.