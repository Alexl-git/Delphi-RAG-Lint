unit DLT.T4e4.CyclesPlanFollowable;

/// <summary>Twin of run_cycles_plan_followable.ps1 (docs\INBOX-test-cycle-playbook-followability-haiku-flash.md): `cycles --plan` is a MECHANICAL playbook -- a kind + recipe per moved symbol with exact declaration lines, the class method-body ranges and the base-class extraction, a consumer list per symbol, a per-unit uses decision, the new units with their full content and uses rule, .dpr / .dproj registration, a DONE definition and an optional Part B, and a numbered checklist ending in the exact expected `cycles` output.</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1, on a COPY of the repo's circular-demo (never edited in place). The runner's end-to-end proof (apply the playbook, compile) is run by hand and is not part of it, so the twin starts no compiler. The engine is a SPAWNED engine (TT3.Go); the plan text is CRLF-normalised to LF, as in the runner. The failure message of a plan check is the plan's first 400 characters, not the whole plan. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_plan_followable.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4CyclesPlanFollowableTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclesPlanFollowableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T4e4.Common;

const
  KEYS: array[0..29] of string = (
  'san',
  'pos',
  'k1',
  'k2',
  'k3',
  'k4',
  'k5',
  'k6',
  'c1',
  'c2',
  'c3',
  'u1',
  'u2',
  'n1',
  'n2',
  'n3',
  'n4',
  'r1',
  'r2',
  'e1',
  'e2',
  'd1',
  'd2',
  'd3',
  'l1',
  'l2',
  'l3',
  'l4',
  'l5',
  'o1');
  CHECKS: array[0..29] of string = (
  'SANITY: the ten demo units indexed with no errors',
  'POSITIVE CONTROL: plain report finds the 4-unit group with interface coupling',
  'TDemoLogLevel: kind enum + exact declaration lines (doc comment included)',
  'TDemoAuditKind: kind enum + exact declaration lines',
  'TDemoSession: kind class-with-methods + declaration lines',
  'TDemoSession: the method-body line ranges are listed',
  'TDemoSession: base-class extraction chosen, class kept in place',
  'TDemoSession: the choice is justified by what the bodies use',
  'consumers of TDemoLogLevel: DemoConfig interface, first use line 23',
  'consumers of TDemoLogLevel: the .dpr, first use line 56',
  'consumers of TDemoSessionBase: DemoLogger lines 40 and 53 switch to the base',
  'DemoConfig: DemoLogger moves from interface to implementation uses',
  'DemoSession: DemoAudit moves from interface to implementation uses',
  'new unit DemoLogger.Untangle: full content given',
  'new unit DemoAudit.Untangle: full content given',
  'new unit DemoSession.Untangle: full content given',
  'new units: the uses rule names the cycle units it must never use',
  '.dpr registration line for a new unit',
  '.dproj DCCReference line for a new unit',
  'edits: bottom-up ordering is stated',
  'edits: the class header replacement is spelled out',
  'DONE is defined',
  'Part B is present and marked optional',
  'Part B names the global that keeps the implementation cycle alive',
  'checklist is present',
  'checklist has a compile step',
  'checklist says to save new units as ASCII + CRLF',
  'checklist gives the re-index command for this project',
  'checklist predicts the implementation-only result: three groups, the 4-unit one implementation-only',
  'the old "cycle N should be gone" promise is gone');

function Has(const pText, pLiteral: string): Boolean;
begin
  Result:= ContainsStr(pText, pLiteral);
end;

const
  HEAD_LEN = 400;
  DEMO_UNITS = 10;

function Head(const pText: string): string;
begin
  Result:= Copy(pText, 1, HEAD_LEN);
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4CyclesPlanFollowableTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4CyclesPlanFollowableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4cyclesplanfollowable');
  try
    TT4.CopyMasks('circular-demo', Fx.Work, ['*.pas', '*.dpr', '*.dproj']);
    var Db: string:= Fx.P('demo.sqlite');
    var Dproj: string:= Fx.P('CircularDemo.dproj');
    var Idx: string:= TT4.Both(Fx, ['index', '--project', Dproj, '--db', Db]);
    // 2026-10-19 (E18): the demo grew from 4 units to 10; the 4-unit cycle and its line numbers are unchanged.
    Chk('san', TRegEx.Matches(Idx, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors', [roIgnoreCase]).Count = DEMO_UNITS, Head(Idx));
    var Report: string:= TT4.Both(Fx, ['cycles', '--db', Db]);
    Chk('pos', C4Rx(Report, '\[4 units\].*has interface coupling'), Head(Report));
    var Plan: string:= TT4.Both(Fx, ['cycles', '--plan', '--library-db', 'none', '--db', Db]).Replace(#13#10, #10);
    var H: string:= Head(Plan);
    // 1. kind + recipe per symbol
    Chk('k1', Has(Plan, '`TDemoLogLevel` -- **enum**, declared at `DemoLogger.pas` lines 14-15'), H);
    Chk('k2', Has(Plan, '`TDemoAuditKind` -- **enum**, declared at `DemoAudit.pas` lines 23-24'), H);
    Chk('k3', Has(Plan, '`TDemoSession` -- **class with methods**, declared at `DemoSession.pas` lines 14-47'), H);
    Chk('k4', Has(Plan, 'method bodies at `DemoSession.pas` lines 64-73, 75-80, 82-86, 88-95, 97-100'), H);
    Chk('k5', Has(Plan, 'extract a base class') and Has(Plan, '`TDemoSessionBase`') and Has(Plan, 'becomes `TDemoSession = class(TDemoSessionBase)`'), H);
    Chk('k6', C4Rx(Plan, 'bodies use [^\n]*`GDemoAuditTrail`'), H);
    // 2. consumers per symbol
    Chk('c1', Has(Plan, '`DemoConfig.pas` interface (first use: line 23)'), H);
    Chk('c2', Has(Plan, '`CircularDemo.dpr` program uses (first use: line 56)'), H);
    Chk('c3', Has(Plan, '`DemoLogger.pas` lines 40, 53'), H);
    // 3. per-unit uses decisions
    Chk('u1', C4Rx(Plan, '`DemoConfig\.pas` / `DemoLogger`: [^\n]*\*\*move\*\* it from the interface uses to the implementation uses'), H);
    Chk('u2', C4Rx(Plan, '`DemoSession\.pas` / `DemoAudit`: [^\n]*\*\*move\*\*'), H);
    // 4. new units + their uses rule
    Chk('n1', Has(Plan, 'unit DemoLogger.Untangle;'), H);
    Chk('n2', Has(Plan, 'unit DemoAudit.Untangle;'), H);
    Chk('n3', Has(Plan, 'unit DemoSession.Untangle;'), H);
    Chk('n4', Has(Plan, 'never a unit of this cycle'), H);
    // 5. registration
    Chk('r1', Has(Plan, 'DemoLogger.Untangle in ''DemoLogger.Untangle.pas'''), H);
    Chk('r2', Has(Plan, '<DCCReference Include="DemoLogger.Untangle.pas"/>'), H);
    // 6. edits are bottom-up with the current text quoted
    Chk('e1', Has(Plan, 'from the bottom of the file to the top'), H);
    Chk('e2', Has(Plan, '  TDemoSession = class(TDemoSessionBase)'), H);
    // 7. DONE + optional Part B
    Chk('d1', Has(Plan, '### DONE'), H);
    Chk('d2', Has(Plan, '### Part B (optional)'), H);
    Chk('d3', Has(Plan, '`GDemoSettings`'), H);
    // 8. checklist with exact expected output
    Chk('l1', Has(Plan, '### Checklist'), H);
    Chk('l2', C4Rx(Plan, '\d+\. \[ \] Compile '), H);
    Chk('l3', C4Rx(Plan, '\[ \] Create `[^`]+` with the exact text given for `[^`]+`\. Save it as plain ASCII with Windows CRLF line endings'), H);
    Chk('l4', Has(Plan, 'index --project "' + Dproj + '" --db "' + Db + '"'), H);
    Chk('l5', C4Rx(Plan, '3 circular unit group\(s\) found:') and C4Rx(Plan, '\[4 units\] [a-z <\->]+   \(implementation-only -- legal, lower impact\)'), H);
    // the old, unfollowable wording is gone
    Chk('o1', not C4Rx(Plan, 'should be gone'), H);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4CyclesPlanFollowableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4CyclesPlanFollowableTest.T1CyclesPlanFollowableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1CyclesPlanFollowableCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4CyclesPlanFollowableTest);

end.