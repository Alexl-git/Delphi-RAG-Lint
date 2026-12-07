unit DLT.T4as5.V1523Taintfields;

/// <summary>Twin of run_v1523_TAINTFIELDS.ps1 (1.52.3 SLZ-TAINTFP): taint-path-traversal no longer reports a value that a callee wrote into ONE field of a var parameter when nothing downstream reads that field (lines 43, 51, 98), and still reports the three reads (67, 80, 88), exactly three findings.</summary>
/// <remarks>Same 7 checks as the runner (3 non-hits, 3 kept hits, the exact count); the engine is spawned for the index and for lint-all with an empty config. The fixture is tests\lint\taint-path-traversal\uFieldOut.pas. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_TAINTFIELDS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V1523TaintfieldsTest = class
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
    procedure T5TaintfieldsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as5.Common;

procedure TDLT4as5V1523TaintfieldsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5taintfields');
  try
    TTwinKit.CopyOne(Fx, 'tests\lint\taint-path-traversal\uFieldOut.pas', 'a');
    Fx.Put('empty.json', '{}');
    TT45.Go(Fx, ['index', Fx.P('a'), '--db', Fx.Db]);
    var All: TArray<TTwinFind>:= TTwinKit.FindsOf(TT45.Go(Fx, ['lint-all', '--db', Fx.Db, '--json', '--quiet', '--config', Fx.P('empty.json')]).StdOut);
    var Lines: TArray<Integer>:= nil;
    for var F: TTwinFind in All do
      if F.Rule = 'taint-path-traversal' then
        Lines:= Lines + [F.Line];
    var Shown: string:= '';
    for var L: Integer in Lines do
      Shown:= Shown + (if Shown = '' then '' else ',') + IntToStr(L);
    FRec.Add('non-hit: field-only taint not read downstream (line 43)', not TT45.InList(Lines, 43), '');  // dl:ok large-magic-number@e5d6, magic-literal@e5d6 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('non-hit: field-only taint not read downstream (line 51)', not TT45.InList(Lines, 51), '');  // dl:ok large-magic-number@fa21, magic-literal@fa21 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('non-hit: field-only taint not read downstream (line 98)', not TT45.InList(Lines, 98), '');  // dl:ok large-magic-number@4aaa, magic-literal@4aaa -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('hit kept (line 67)', TT45.InList(Lines, 67), 'lines: ' + Shown);  // dl:ok large-magic-number@9952, magic-literal@9952 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('hit kept (line 80)', TT45.InList(Lines, 80), 'lines: ' + Shown);  // dl:ok large-magic-number@387d, magic-literal@387d -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('hit kept (line 88)', TT45.InList(Lines, 88), 'lines: ' + Shown);  // dl:ok large-magic-number@e1f5, magic-literal@e1f5 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('exactly three taint-path-traversal findings', Length(Lines) = 3, 'got ' + IntToStr(Length(Lines)));  // dl:ok magic-literal@ac2c -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V1523TaintfieldsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V1523TaintfieldsTest.T5TaintfieldsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5TaintfieldsCheck', ['non-hit: field-only taint not read downstream (line 43)', 'non-hit: field-only taint not read downstream (line 51)',
    'non-hit: field-only taint not read downstream (line 98)', 'hit kept (line 67)', 'hit kept (line 80)', 'hit kept (line 88)', 'exactly three taint-path-traversal findings']);
  TDUnitX.RegisterTestFixture(TDLT4as5V1523TaintfieldsTest);

end.
