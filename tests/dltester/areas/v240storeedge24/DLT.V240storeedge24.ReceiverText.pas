unit DLT.V240storeedge24.ReceiverText;

/// <summary>2.4 STOREEDGE24: ISymbolStore.GetCallEdgesFromSymbol returns the call-site receiver text
/// (refs.receiver_text) on each edge, so a rule that judges "call on which object" can see it.</summary>
/// <remarks>Fixture: Run calls A.Foo (receiver 'A') and the bare Bar (receiver ''). The bare call is the
/// control: a receiver-less call stays empty. Category v240storeedge24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Receiver text on the edges the store hands back.</summary>
  [TestFixture]
  [Category('v240storeedge24')]
  TDLTV240storeedge24ReceiverTextTest = class
  strict private
    FDir: string;
    FDb : string;
    function ReceiverOf(const pCallee: string): string;
  public
    /// <summary>Writes the fixture unit and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A.Foo carries receiver 'A'.</summary>
    [Test] procedure Receiver_Filled_ForQualifiedCall;
    /// <summary>Control: the bare call Bar keeps an empty receiver.</summary>
    [Test] procedure Receiver_Empty_ForBareCall;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.WorkDir;

const
  SRC =
    'unit RcFx;'#13#10#13#10'interface'#13#10#13#10'type'#13#10 +
    '  TA = class'#13#10'    procedure Foo;'#13#10'  end;'#13#10#13#10 +
    'procedure Bar;'#13#10'procedure Run;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TA.Foo;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure Bar;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure Run;'#13#10'var'#13#10'  A: TA;'#13#10'begin'#13#10'  A.Foo;'#13#10'  Bar;'#13#10'end;'#13#10#13#10'end.'#13#10;

procedure TDLTV240storeedge24ReceiverTextTest.SetupFixture;
var
  R: TDLRunResult;
begin
  FDir:= TDLWorkDir.New('v240storeedge24');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'fx'));
  TFile.WriteAllText(TPath.Combine(FDir, 'fx\RcFx.pas'), SRC, TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'rc.sqlite');
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx'), '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + R.Both);
end;

procedure TDLTV240storeedge24ReceiverTextTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLTV240storeedge24ReceiverTextTest.ReceiverOf(const pCallee: string): string;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var Run: TArray<TSymbol>:= Store.FindSymbolsByQualifiedName('RcFx.Run');
  Assert.IsTrue(Length(Run) = 1, 'RcFx.Run indexed');
  var Target: TArray<TSymbol>:= Store.FindSymbolsByQualifiedName(pCallee);
  Assert.IsTrue(Length(Target) = 1, pCallee + ' indexed');
  Result:= '<no edge>';
  for var E in Store.GetCallEdgesFromSymbol(Run[0].Id) do
    if E.TargetSymbolId = Target[0].Id then
      Exit(E.ReceiverText);
end;

procedure TDLTV240storeedge24ReceiverTextTest.Receiver_Filled_ForQualifiedCall;
begin
  Assert.AreEqual('A', ReceiverOf('RcFx.TA.Foo'));
end;

procedure TDLTV240storeedge24ReceiverTextTest.Receiver_Empty_ForBareCall;
begin
  Assert.AreEqual('', ReceiverOf('RcFx.Bar'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240storeedge24ReceiverTextTest);

end.
