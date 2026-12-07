unit DLT.T4cs2.HoverMultidb;

/// <summary>Twin of run_hover_multidb.ps1 (v0.94.1): `hover --qname` must look in EVERY --db it is given, not only the last one. One symbol is indexed into one DB, then hovered with that DB first / in the middle / last of a three-DB list (two decoy DBs beside it) and the JSON model must come back each time; the mined returns, the return type and the params come through; a symbol in none of the DBs still ends with "No symbol matched".</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine; the two fixture units are written into a scratch folder. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2HoverMultidbTest = class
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
    procedure T1HoverMultidbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

const
  ID_TARGET_DB = 'target db built';
  ID_DECOY_DBS = 'decoy dbs built';
  ID_FIRST = 'target FIRST resolves';
  ID_MIDDLE = 'target MIDDLE resolves';
  ID_LAST = 'target LAST resolves';
  ID_FALSE = 'returns mined (False)';
  ID_RLINES = 'returns mined (rlines <> 0)';
  ID_RTYPE = 'return_type boolean';
  ID_PARAMS = 'params carry name+type';
  ID_ABSENT = 'absent symbol -> No symbol matched';
  QNAME_RX = '"qname":"MultiDbFixture\.GrabDIB"';
  TARGET_SRC = 'unit MultiDbFixture;'#10'interface'#10'function GrabDIB(const AWidth: integer): boolean;'#10'implementation'#10 +
    'function GrabDIB(const AWidth: integer): boolean;'#10'var rlines: integer;'#10'begin'#10'  Result := False;'#10'  rlines := AWidth;'#10 +
    '  Result := rlines <> 0;'#10'end;'#10'end.'#10;
  DECOY_SRC = 'unit DecoyFixture;'#10'interface'#10'procedure Nothing;'#10'implementation'#10'procedure Nothing; begin end;'#10'end.'#10;

/// <summary>The runner's HoverJson + JsonObj: hover the symbol with an ordered DB list, return the text from the first brace on.</summary>
function HoverJson(pFx: TC4Fx; const pDbs: array of string): string;
begin
  var Args: TArray<string>:= ['hover', '--qname', 'MultiDbFixture.GrabDIB'];
  for var D: string in pDbs do
    Args:= Args + ['--db', D];
  Args:= Args + ['--format', 'json'];
  Result:= TT3.Go(pFx, Args).Both;
end;

function JsonObj(const pText: string): string;
begin
  var I: Integer:= pText.IndexOf('{');
  Result:= (if I < 0 then '' else pText.Substring(I));
end;

procedure TDLT4cs2HoverMultidbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2multidb');
  try
    Fx.Put('target\MultiDbFixture.pas', TARGET_SRC);
    Fx.Put('decoy\DecoyFixture.pas', DECOY_SRC);
    var TargetDb: string:= Fx.P('target.sqlite');
    var Decoy1: string:= Fx.P('decoy1.sqlite');
    var Decoy2: string:= Fx.P('decoy2.sqlite');
    TT3.Go(Fx, ['index', Fx.P('target'), '--db', TargetDb]);
    FRec.Add(ID_TARGET_DB, TFile.Exists(TargetDb), '');
    TT3.Go(Fx, ['index', Fx.P('decoy'), '--db', Decoy1]);
    TT3.Go(Fx, ['index', Fx.P('decoy'), '--db', Decoy2]);
    FRec.Add(ID_DECOY_DBS, TFile.Exists(Decoy1) and TFile.Exists(Decoy2), '');
    var First: string:= JsonObj(HoverJson(Fx, [TargetDb, Decoy1, Decoy2]));
    FRec.Add(ID_FIRST, C4Rx(First, QNAME_RX), First);
    var Middle: string:= JsonObj(HoverJson(Fx, [Decoy1, TargetDb, Decoy2]));
    FRec.Add(ID_MIDDLE, C4Rx(Middle, QNAME_RX), Middle);
    // THE REGRESSION CASE: before the fix only the LAST db was used.
    var Last: string:= JsonObj(HoverJson(Fx, [Decoy1, Decoy2, TargetDb]));
    FRec.Add(ID_LAST, C4Rx(Last, QNAME_RX), Last);
    FRec.Add(ID_FALSE, C4Rx(First, 'False'), First);
    FRec.Add(ID_RLINES, C4Rx(First, 'rlines <> 0'), First);
    FRec.Add(ID_RTYPE, C4Rx(First, '"return_type":"boolean"'), First);
    FRec.Add(ID_PARAMS, C4Rx(First, '"name":"AWidth"'), First);
    var Absent: string:= HoverJson(Fx, [Decoy1, Decoy2]);
    FRec.Add(ID_ABSENT, C4Rx(Absent, 'No symbol matched'), Absent);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2HoverMultidbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2HoverMultidbTest.T1HoverMultidbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverMultidbCheck', [ID_TARGET_DB, ID_DECOY_DBS, ID_FIRST, ID_MIDDLE, ID_LAST, ID_FALSE, ID_RLINES, ID_RTYPE, ID_PARAMS, ID_ABSENT]);
  TDUnitX.RegisterTestFixture(TDLT4cs2HoverMultidbTest);

end.
