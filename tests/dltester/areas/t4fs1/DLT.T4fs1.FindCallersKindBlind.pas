unit DLT.T4fs1.FindCallersKindBlind;

/// <summary>Twin of run_find_callers_kind_blind.ps1: `query find-callers` must not report a WRITE, or a read of a same-named LOCAL, as a caller. Five shapes of the name Ticks (real call, paren-less call, procedural value, write to a same-named local, read of that local): the first two and the procedural value (stated non-coverage) stay listed, the last two are not listed, and `usages` still sees the write (the shared query stays kind-blind).</summary>
/// <remarks>Same 7 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match; it indexes its own two-file fixture project (App.dpr + uProbe.pas) into a scratch DB in a TC4Fx folder. Spawned engine. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_find_callers_kind_blind.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1FindCallersKindBlindTest = class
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
    procedure T1KindBlindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4fs1.Common;

const
  Probe =
    'unit uProbe;'#10#10'interface'#10#10'procedure Run;'#10#10'implementation'#10#10'procedure Consume(const AValue: Integer);'#10'begin'#10'end;'#10#10 +
    'function Ticks: Integer;'#10'begin'#10'  Result := 42;'#10'end;'#10#10'type'#10'  TFn = function: Integer;'#10#10'procedure RealCall;'#10'begin'#10 +
    '  Consume(Ticks());'#10'end;'#10#10'procedure ParenlessCall;'#10'var'#10'  N: Integer;'#10'begin'#10'  N := Ticks;'#10'  Consume(N);'#10'end;'#10#10 +
    'procedure ProceduralValue;'#10'var'#10'  F: TFn;'#10'begin'#10'  F := Ticks;'#10'  Consume(F());'#10'end;'#10#10'procedure SameNamedLocal;'#10'var'#10 +
    '  Ticks: Integer;'#10'begin'#10'  Ticks := 7;'#10'  Consume(Ticks);'#10'end;'#10#10'procedure Run;'#10'begin'#10'  RealCall;'#10'end;'#10#10'end.'#10;
  DprText = 'program App;'#10'uses'#10'  uProbe in ''uProbe.pas'';'#10'begin'#10'end.'#10;

procedure TDLT4fs1FindCallersKindBlindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-fck');
  try
    Fx.Put('uProbe.pas', Probe);
    Fx.Put('App.dpr', DprText);
    var Db: string:= Fx.P('_D-RAG\App.sqlite');
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    var Src: string:= Fx.Text('uProbe.pas');
    var LnCall: Integer:= TT4s1.LineOf(Src, 'Consume(Ticks());');
    var LnParenless: Integer:= TT4s1.LineOf(Src, 'N := Ticks;');
    var LnProcVal: Integer:= TT4s1.LineOf(Src, 'F := Ticks;');
    var LnWrite: Integer:= TT4s1.LineOf(Src, 'Ticks := 7;');
    var LnLocalRead: Integer:= TT4s1.LineOf(Src, 'Consume(Ticks);');
    FRec.Add('all five fixture lines located', (LnCall > 0) and (LnParenless > 0) and (LnProcVal > 0) and (LnWrite > 0) and (LnLocalRead > 0),
      Format('call=%d parenless=%d procval=%d write=%d localread=%d', [LnCall, LnParenless, LnProcVal, LnWrite, LnLocalRead]));
    var Out: string:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Ticks', '--db', Db]).Both;
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var M: TMatch in TRegEx.Matches(Out, 'uProbe\.pas:(\d+):') do
        Lines.Add(StrToInt(M.Groups[1].Value));
      FRec.Add('CONTROL: the real call is still listed', Lines.Contains(LnCall), 'the filter removed a genuine call -- find-callers is now under-reporting');
      FRec.Add('CONTROL: the paren-less call is still listed', Lines.Contains(LnParenless), 'paren-less invocation is idiomatic Delphi and is a real caller');
      FRec.Add('NOT FIXED HERE (asserted as such): the procedural VALUE is still listed', Lines.Contains(LnProcVal),
        'if this now passes as EXCLUDED, the resolver work landed -- update this guard deliberately rather than deleting the case');
      FRec.Add('the WRITE to a same-named local is NOT listed', not Lines.Contains(LnWrite), 'a write is never a call -- kind alone disqualifies it');
      FRec.Add('the READ of that same-named local is NOT listed', not Lines.Contains(LnLocalRead),
        'the enclosing routine declares a local of that name, so Delphi scoping says this is the local');
    finally
      Lines.Free;
    end;
    var Usg: string:= TT3.Go(Fx, ['usages', '--name', 'Ticks', '--db', Db, '--format', 'json']).Both;
    FRec.Add('CONTROL: `usages` still sees the write (the shared query stayed kind-blind)', TRegEx.IsMatch(Usg, '"?writes"?', [roIgnoreCase]),
      'usages lost its writes group -- the filter was pushed into the shared store query, which also breaks rename');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs1FindCallersKindBlindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1FindCallersKindBlindTest.T1KindBlindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1KindBlindCheck', ['all five fixture lines located', 'CONTROL: the real call is still listed',
    'CONTROL: the paren-less call is still listed', 'NOT FIXED HERE (asserted as such): the procedural VALUE is still listed',
    'the WRITE to a same-named local is NOT listed', 'the READ of that same-named local is NOT listed',
    'CONTROL: `usages` still sees the write (the shared query stayed kind-blind)']);
  TDUnitX.RegisterTestFixture(TDLT4fs1FindCallersKindBlindTest);

end.
