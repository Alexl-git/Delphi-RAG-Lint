unit DLT.T3s5b.CyclefixW6Rest;

/// <summary>Twin of run_cyclefix_w6_rest.ps1 (lane CYC-C, the rest of W6): C6 lexical robustness of the manual-edit refusals (c6a end. with a comment, c6b heritage over two lines, c6c a comment after the class end), C2 duplicate-identifier in the leaf (reuse an identical declaration, else the lowest free suffix), C4 overloaded-routine (arity-unique binding) and C7 qualified use / assigned value of the inverted routine.</summary>
/// <remarks>Same 46 checks as the runner (one test per Check line). `cycles --plan` runs against the ONE scratch copy of the platform library DB (DLT.T3s5b.Common TT3s5bLib: one copy per DLTester process, deleted at process end; the real library DB is never given to an engine). Every engine call is a spawned hermetic engine; tools\follow-cycle-plan.ps1 runs in a pwsh child. Every write lands in a TC4Fx scratch copy of tests\fixtures\cyclefix. Without the platform library DB every test passes as SKIP (the runner prints SKIP and exits 0). Category t3s5b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_w6_rest.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5b')]
  TDLT3s5bCyclefixW6RestTest = class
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
    procedure T1CyclefixW6RestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s5b.Common;

const
  LF = #10;
  /// <summary>The line of R1Title.Untangle.pas the C2 cases extend.</summary>
  StyleLine = '  TR1TitleStyle = (tsPlain, tsBold);';
  /// <summary>The call line of R1Form.pas the C7 cases follow with one more line.</summary>
  CallLine = '  Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));';

type
  /// <summary>The run state of one script run.</summary>
  TW6Rest = class(TW6Script)
  strict private
    function R1(const pTag: string; const pEdit: TProc<string>): TW6Plan;
    function R2(const pTag: string; const pEdit: TProc<string>): TW6Plan;
    function Ovl(const pTag, pExtra: string): TW6Plan;
    function AddLine(const pTag, pExtra: string): TW6Plan;
    procedure RunC6;
    procedure RunC2;
    procedure RunC4C7;
  public
    procedure Run; override;
  end;

function TW6Rest.R1(const pTag: string; const pEdit: TProc<string>): TW6Plan;
begin
  Result:= FW.Plan('r1extend', 'R1Extend.dproj', pTag, pEdit);
end;

function TW6Rest.R2(const pTag: string; const pEdit: TProc<string>): TW6Plan;
begin
  Result:= FW.Plan('r2extend', 'R2Extend.dproj', pTag, pEdit);
end;

function TW6Rest.Ovl(const pTag, pExtra: string): TW6Plan;
begin
  Result:= R1(pTag,
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'R1Title.pas'), '/// <summary>Title of one item.</summary>', pExtra + LF + LF + '/// <summary>Title of one item.</summary>');
    end);
end;

function TW6Rest.AddLine(const pTag, pExtra: string): TW6Plan;
begin
  Result:= R1(pTag,
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'R1Form.pas'), CallLine, CallLine + LF + pExtra);
    end);
end;

procedure TW6Rest.RunC6;
begin
  // (c6a) end. followed by a block comment
  FW.Mechanical('c6a-eof', R1('c6a-eof',
    procedure(pRoot: string)
    begin
      var F: string:= TPath.Combine(pRoot, 'R1Title.pas');
      TT3s5bTx.SetText(F, TFile.ReadAllText(F, TEncoding.ASCII).TrimRight + ' { eof }' + #13#10);
    end), 'manual-edit');
  FW.Refused('c6a-eof-bad', R1('c6a-eof-bad',
    procedure(pRoot: string)
    begin
      var F: string:= TPath.Combine(pRoot, 'R1Title.pas');
      TT3s5bTx.SetText(F, TFile.ReadAllText(F, TEncoding.ASCII).TrimRight + ' x' + #13#10);
    end), 'manual-edit');
  // (c6b) R2 heritage over two lines; (c6c) block comment after the class end
  FW.Mechanical('c6b-heritage', R2('c6b-heritage',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'DemoGagePort.pas'), 'TDemoGagePort = class(TComponent)', 'TDemoGagePort = class(TComponent' + #13#10 + '    )');
    end), 'manual-edit');
  var HerOpen: TW6Plan:= R2('c6b-open',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'DemoGagePort.pas'), 'TDemoGagePort = class(TComponent)', 'TDemoGagePort = class(TComponent,' + #13#10 + '    IUnknown');
    end);
  FRec.Add('c6b-open never mechanical (unbalanced heritage)', not SameText(HerOpen.Verdict, 'mechanical'), HerOpen.Detail);
  FW.Mechanical('c6c-endcomment', R2('c6c-endcomment',
    procedure(pRoot: string)
    begin
      var F: string:= TPath.Combine(pRoot, 'DemoGagePort.pas');
      var T: string:= TFile.ReadAllText(F, TEncoding.ASCII);
      var M: TMatch:= TRegEx.Match(T, '(?m)^  end;');
      if M.Success then
        T:= T.Substring(0, M.Index - 1) + '  end; { TDemoGagePort }' + T.Substring(M.Index - 1 + M.Length);
      TT3s5bTx.SetText(F, T);
    end), 'manual-edit');
end;

procedure TW6Rest.RunC2;
begin
  // (c2) duplicate-identifier in the leaf: reuse an identical declaration, else the lowest free suffix
  var C2a: TW6Plan:= R1('c2a-same',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'R1Title.Untangle.pas'), StyleLine,
        StyleLine + LF + '  TR1TitleOfPtr = function(const pId: Integer): string;' + LF + 'var' + LF + '  R1TitleOfPtr: TR1TitleOfPtr;');
    end);
  FW.Mechanical('c2a-same', C2a, 'duplicate-identifier');
  FRec.Add('c2a-same reused: the leaf gets no second TR1TitleOfPtr, the consumer calls R1TitleOfPtr',
    (not C2a.Text.Contains('  TR1TitleOfPtr = function')) and C2a.Text.Contains('R1TitleOfPtr(pId)'));
  FW.FollowedCheck('c2a-same followed (exit 0) and no cycle remains', FW.FollowAndCycles(C2a, 'c2a'));
  var C2b: TW6Plan:= R1('c2b-diff',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'R1Title.Untangle.pas'), StyleLine, StyleLine + LF + '  TR1TitleOfPtr = Integer;');
    end);
  FW.Mechanical('c2b-diff', C2b, 'duplicate-identifier');
  FRec.Add('c2b-diff takes the lowest free suffix: TR1TitleOfPtr2 declared, assigned and called',
    C2b.Text.Contains('  TR1TitleOfPtr2 = function(const pId: Integer): string;') and C2b.Text.Contains('R1TitleOfPtr2 := R1TitleOf;') and
    C2b.Text.Contains('R1TitleOfPtr2(pId)'));
  FW.FollowedCheck('c2b-diff followed (exit 0) and no cycle remains', FW.FollowAndCycles(C2b, 'c2b'));
  var C2c: TW6Plan:= R1('c2c-diff2',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'R1Title.Untangle.pas'), StyleLine, StyleLine + LF + '  TR1TitleOfPtr = Integer;' + LF + '  TR1TitleOfPtr2 = Integer;');
    end);
  FRec.Add('c2c-diff2 skips a taken suffix: TR1TitleOfPtr3', C2c.Text.Contains('  TR1TitleOfPtr3 = function') and SameText(C2c.Verdict, 'mechanical'), C2c.Detail);
end;

procedure TW6Rest.RunC4C7;
begin
  // (c4) overloaded-routine: arity-unique binding
  var C4a: TW6Plan:= Ovl('c4a-arity', 'function R1TitleOf(const pId, pExtra: Integer): string; overload;');
  FW.Mechanical('c4a-arity', C4a, 'overloaded-routine');
  FRec.Add('c4a-arity binds the one-argument overload: type declared with the signature of the call',
    C4a.Text.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;'));
  FW.Refused('c4b-same-arity', Ovl('c4b-same-arity', 'function R1TitleOf(const pName: string): string; overload;'), 'overloaded-routine');
  FW.Refused('c4c-default', Ovl('c4c-default', 'function R1TitleOf(const pId, pExtra: Integer; pMore: Integer = 0): string; overload;'), 'overloaded-routine');
  // (c7) qualified use and assigned value of the inverted routine
  var C7a: TW6Plan:= AddLine('c7a-qualified', '  Writeln(R1Title.R1TitleOf(pId + 1));');
  FW.Mechanical('c7a-qualified', C7a, 'qualified-ref');
  FRec.Add('c7a-qualified redirected to the pointer', C7a.Text.Contains('Writeln(R1TitleOfPtr(pId + 1));'));
  FW.FollowedCheck('c7a-qualified followed (exit 0) and no cycle remains', FW.FollowAndCycles(C7a, 'c7a'));
  FW.Refused('c7a-other-member', AddLine('c7a-other', '  Writeln(R1Title.R1TitleCount);'), 'qualified-ref');
  FW.Refused('c7a-address', AddLine('c7a-addr', '  Fn := @R1Title.R1TitleOf;'), 'qualified-ref');
  var C7b: TW6Plan:= AddLine('c7b-value', '  Fn := R1TitleOf;');
  FW.Mechanical('c7b-value', C7b, 'routine-not-called');
  FRec.Add('c7b-value redirected to the pointer', C7b.Text.Contains('Fn := R1TitleOfPtr;'));
  FW.Refused('c7b-address', AddLine('c7b-addr', '  Fn := @R1TitleOf;'), 'routine-not-called');
end;

procedure TW6Rest.Run;
begin
  RunC6;
  RunC2;
  RunC4C7;
end;

procedure TDLT3s5bCyclefixW6RestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if TT3s5bLib.Available then
    TW6Rest.Execute('t3s5bw6rest', FRec);
end;

procedure TDLT3s5bCyclefixW6RestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5bCyclefixW6RestTest.T1CyclefixW6RestCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Pass('SKIP: no platform library DB at ' + TT3s5bLib.Source);
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixW6RestCheck', [
    'c6a-eof m0 planned (exit 0)', 'c6a-eof m1 no refused: manual-edit', 'c6a-eof m2 verdict mechanical',
    'c6a-eof-bad r0 planned (exit 0)', 'c6a-eof-bad r1 refused: manual-edit',
    'c6b-heritage m0 planned (exit 0)', 'c6b-heritage m1 no refused: manual-edit', 'c6b-heritage m2 verdict mechanical',
    'c6b-open never mechanical (unbalanced heritage)',
    'c6c-endcomment m0 planned (exit 0)', 'c6c-endcomment m1 no refused: manual-edit', 'c6c-endcomment m2 verdict mechanical',
    'c2a-same m0 planned (exit 0)', 'c2a-same m1 no refused: duplicate-identifier', 'c2a-same m2 verdict mechanical',
    'c2a-same reused: the leaf gets no second TR1TitleOfPtr, the consumer calls R1TitleOfPtr',
    'c2a-same followed (exit 0) and no cycle remains',
    'c2b-diff m0 planned (exit 0)', 'c2b-diff m1 no refused: duplicate-identifier', 'c2b-diff m2 verdict mechanical',
    'c2b-diff takes the lowest free suffix: TR1TitleOfPtr2 declared, assigned and called',
    'c2b-diff followed (exit 0) and no cycle remains',
    'c2c-diff2 skips a taken suffix: TR1TitleOfPtr3',
    'c4a-arity m0 planned (exit 0)', 'c4a-arity m1 no refused: overloaded-routine', 'c4a-arity m2 verdict mechanical',
    'c4a-arity binds the one-argument overload: type declared with the signature of the call',
    'c4b-same-arity r0 planned (exit 0)', 'c4b-same-arity r1 refused: overloaded-routine',
    'c4c-default r0 planned (exit 0)', 'c4c-default r1 refused: overloaded-routine',
    'c7a-qualified m0 planned (exit 0)', 'c7a-qualified m1 no refused: qualified-ref', 'c7a-qualified m2 verdict mechanical',
    'c7a-qualified redirected to the pointer', 'c7a-qualified followed (exit 0) and no cycle remains',
    'c7a-other-member r0 planned (exit 0)', 'c7a-other-member r1 refused: qualified-ref',
    'c7a-address r0 planned (exit 0)', 'c7a-address r1 refused: qualified-ref',
    'c7b-value m0 planned (exit 0)', 'c7b-value m1 no refused: routine-not-called', 'c7b-value m2 verdict mechanical',
    'c7b-value redirected to the pointer',
    'c7b-address r0 planned (exit 0)', 'c7b-address r1 refused: routine-not-called']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5bCyclefixW6RestTest);

end.
