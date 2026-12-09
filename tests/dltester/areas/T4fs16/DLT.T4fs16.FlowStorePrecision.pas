unit DLT.T4fs16.FlowStorePrecision;

/// <summary>Twin of run_flow_store_precision.ps1: the two flow checks that need a SYMBOL STORE to be right, on a hermetic two-database world (FakeVcl.pas = TComponent + TTimer indexed into library-Test.sqlite, the code under test into proj.sqlite; `lint-all --db proj --db lib`). A -- object-leak resolves ownership through the LIBRARY store: TTimer.Create(Self) is owned (no object-leak), TTimer.Create(nil) IS a leak (positive control); B -- intra-item evaluation order is modelled: `if TryFetch('k', G) and (G.Tag > 1)` is NOT reported as used-before-assignment.</summary>
/// <remarks>Twin of run_flow_store_precision.ps1. Same 5 checks as the runner (1:1); the three labels that print a fixture line number carry a * for it. Spawned CLI calls (index x2, lint-all) on scratch fixture DBs; findings are read from the merged stdout + stderr with the runner's regex. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_store_precision.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16FlowStorePrecisionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16FlowStoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SrcVcl = 'unit FakeVcl;'#10#10'interface'#10#10'type'#10'  TComponent = class'#10'  public'#10'    constructor Create(AOwner: TComponent);'#10'  end;'#10#10'  TTimer = class(TComponent)'#10'  end;'#10#10 +
    'implementation'#10#10'constructor TComponent.Create(AOwner: TComponent);'#10'begin'#10'end;'#10#10'end.'#10;
  SrcCases = 'unit FlowCases;'#10#10'interface'#10#10'uses'#10'  FakeVcl;'#10#10'type'#10'  TWirer = class(TComponent)'#10'  public'#10'    Tag: Integer;'#10'    procedure Owned;'#10'    procedure Orphan;'#10'  end;'#10#10 +
    'procedure ShortCircuitRead;'#10#10'implementation'#10#10'function TryFetch(const AKey: string; out AValue: TWirer): Boolean;'#10'begin'#10'  AValue := nil;'#10'  Result := True;'#10'end;'#10#10 +
    'procedure TWirer.Owned;'#10'var'#10'  T: TTimer;'#10'begin'#10'  T := TTimer.Create(Self);'#10'end;'#10#10'procedure TWirer.Orphan;'#10'var'#10'  T: TTimer;'#10'begin'#10'  T := TTimer.Create(nil);'#10'end;'#10#10 +
    'procedure ShortCircuitRead;'#10'var'#10'  G: TWirer;'#10'begin'#10'  if TryFetch(''k'', G) and (G.Tag > 1) then Writeln(''hit'');'#10'end;'#10#10'end.'#10;

/// <summary>The runner's LineOf: the 1-based line whose trimmed text equals pNeedle, -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLT4fs16FlowStorePrecisionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-flowstore');
  try
    Fx.Put('lib\FakeVcl.pas', SrcVcl);
    Fx.Put('proj\FlowCases.pas', SrcCases);
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('proj\FlowCases.pas'));
    var LnOwned: Integer:= LineOf(Lines, 'T := TTimer.Create(Self);');
    var LnOrphan: Integer:= LineOf(Lines, 'T := TTimer.Create(nil);');
    var LnShort: Integer:= LineOf(Lines, 'if TryFetch(''k'', G) and (G.Tag > 1) then Writeln(''hit'');');
    FRec.Add('all three fixture statements located', (LnOwned <> -1) and (LnOrphan <> -1) and (LnShort <> -1),
      'lines ' + IntToStr(LnOwned) + ', ' + IntToStr(LnOrphan) + ', ' + IntToStr(LnShort));
    var LibDb: string:= TT4fDb.Guard(Fx.P('library-Test.sqlite'));
    var ProjDb: string:= TT4fDb.Guard(Fx.P('proj.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    TT3.Go(Fx, ['index', Fx.P('proj'), '--db', ProjDb]);
    FRec.Add('both indexes built', TFile.Exists(LibDb) and TFile.Exists(ProjDb));
    var Raw: string:= TT3.Go(Fx, ['lint-all', '--db', ProjDb, '--db', LibDb]).Both;
    var Fired: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var L: string in Raw.Split([#10]) do
      begin
        var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+([a-z0-9-]+):');
        if M.Success then
          Fired.AddOrSetValue(M.Groups[2].Value + '@' + M.Groups[1].Value, True);
      end;
      FRec.Add('TTimer.Create(Self) is OWNED, not a leak (line *)', not Fired.ContainsKey('object-leak@' + IntToStr(LnOwned)),
        'line ' + IntToStr(LnOwned) + ': TTimer is absent from the project index and present in the library index');
      FRec.Add('TTimer.Create(nil) IS a leak (line *)', Fired.ContainsKey('object-leak@' + IntToStr(LnOrphan)),
        'line ' + IntToStr(LnOrphan) + ': one argument apart from the case above');
      FRec.Add('short-circuited read after an out-def is NOT reported (line *)', not Fired.ContainsKey('used-before-assignment@' + IntToStr(LnShort)),
        'line ' + IntToStr(LnShort) + ': left-to-right and/or sequencing is modelled');
    finally
      Fired.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16FlowStorePrecisionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16FlowStorePrecisionTest.T1S16FlowStoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16FlowStoreCheck', ['all three fixture statements located', 'both indexes built', 'TTimer.Create(Self) is OWNED, not a leak (line *)',
    'TTimer.Create(nil) IS a leak (line *)', 'short-circuited read after an out-def is NOT reported (line *)']);
  TDUnitX.RegisterTestFixture(TDLT4fs16FlowStorePrecisionTest);

end.
