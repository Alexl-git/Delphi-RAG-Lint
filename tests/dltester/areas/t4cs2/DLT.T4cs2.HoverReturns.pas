unit DLT.T4cs2.HoverReturns;

/// <summary>Twin of run_hover_returns.ps1: `hover --qname` mines the values a routine assigns to Result and reports them (JSON "returns", "returns_lines", "return_type", "params"; markdown "Returns (observed)"): a boolean expression, three distinct int constants de-duplicated and carrying their first-seen source lines, a procedure with none, and a call to an unrelated local proc `ExitLoop(AVal)` that must NOT be mined as a value-form Exit() return.</summary>
/// <remarks>15 runner checks -> 15 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine; the fixture unit is written into a scratch folder with the runner's exact line layout (the pinned source lines 12 and 16/17/18 depend on it). Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_returns.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2HoverReturnsTest = class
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
    procedure T1HoverReturnsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

const
  ID_DB = 'db created';
  ID_B_MINED = 'bool: mined Result := S2.Length > 0';
  ID_B_TYPE = 'bool: return_type boolean';
  ID_B_LINES = 'bool: returns_lines carries the Result:= source line (12)';
  ID_I_OK = 'int: ERROR_OK present';
  ID_I_NOUSER = 'int: ERROR_NO_USER present';
  ID_I_BAD = 'int: ERROR_BAD present';
  ID_I_DEDUP = 'int: ERROR_OK dedup (1 occurrence)';
  ID_I_LINES = 'int: returns_lines are the first-seen source lines [16,17,18]';
  ID_P_EMPTY = 'proc: empty returns';
  ID_PARAMS = 'params carry name+type';
  ID_EXITLOOP = 'ExitLoop(AVal) call not mined as a return';
  ID_LOOPER = 'Looper: Result := ERROR_OK is mined (not AVal)';
  ID_MD_BOOL = 'md: Returns (observed) line shows the mined case';
  ID_MD_PROC = 'md: procedure has NO Returns (observed) line';
  FIXTURE: array[0..33] of string = ('unit RetFixture;', 'interface', 'function IsPos(const S2: string): boolean;',
    'function Authy(const AUser: string): Integer;', 'procedure DoStuff;', 'procedure ExitLoop(x: Integer);',
    'function Looper(const AVal: Integer): Integer;', 'implementation', 'const ERROR_OK = 0; ERROR_NO_USER = 1; ERROR_BAD = 2;',
    'function IsPos(const S2: string): boolean;', 'begin', '  Result := S2.Length > 0;', 'end;',
    'function Authy(const AUser: string): Integer;', 'begin', '  Result := ERROR_OK;', '  if AUser = '''' then Result := ERROR_NO_USER;',
    '  if AUser = ''x'' then Result := ERROR_BAD;', '  Result := ERROR_OK; // duplicate -- must dedup', 'end;', 'procedure DoStuff;',
    'begin', '  Beep;', 'end;', 'procedure ExitLoop(x: Integer);', 'begin', '  Beep;', 'end;', 'function Looper(const AVal: Integer): Integer;',
    'begin', '  ExitLoop(AVal);', '  Result := ERROR_OK;', 'end;', 'end.');

/// <summary>The runner's `hover --qname RetFixture.&lt;pName&gt; --db --format &lt;pFormat&gt;` with stderr merged.</summary>
function Hover(pFx: TC4Fx; const pDb, pName, pFormat: string): string;
begin
  Result:= TT3.Go(pFx, ['hover', '--qname', 'RetFixture.' + pName, '--db', pDb, '--format', pFormat]).Both;
end;

procedure TDLT4cs2HoverReturnsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2returns');
  try
    var Src: string:= '';
    for var L: string in FIXTURE do
      Src:= Src + L + #10;
    Fx.Put('src\RetFixture.pas', Src);
    var Db: string:= Fx.P('ret.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(ID_DB, TFile.Exists(Db), '');

    var BoolJson: string:= Hover(Fx, Db, 'IsPos', 'json');
    FRec.Add(ID_B_MINED, C4Rx(BoolJson, '"returns":\["S2\.Length > 0"\]'), BoolJson);
    FRec.Add(ID_B_TYPE, C4Rx(BoolJson, '"return_type":"boolean"'), BoolJson);
    FRec.Add(ID_B_LINES, C4Rx(BoolJson, '"returns_lines":\[12\]'), BoolJson);

    var IntJson: string:= Hover(Fx, Db, 'Authy', 'json');
    FRec.Add(ID_I_OK, C4Rx(IntJson, 'ERROR_OK'), IntJson);
    FRec.Add(ID_I_NOUSER, C4Rx(IntJson, 'ERROR_NO_USER'), IntJson);
    FRec.Add(ID_I_BAD, C4Rx(IntJson, 'ERROR_BAD'), IntJson);
    var OkCount: Integer:= C4Cnt(IntJson, 'ERROR_OK');
    FRec.Add(ID_I_DEDUP, OkCount = 1, 'count=' + IntToStr(OkCount));
    FRec.Add(ID_I_LINES, C4Rx(IntJson, '"returns_lines":\[16,17,18\]'), IntJson);

    var ProcJson: string:= Hover(Fx, Db, 'DoStuff', 'json');
    FRec.Add(ID_P_EMPTY, C4Rx(ProcJson, '"returns":\[\]'), ProcJson);
    FRec.Add(ID_PARAMS, C4Rx(BoolJson, '"name":"S2","type":"string"'), BoolJson);

    // ExitRhs hardening: ExitLoop(AVal) is a call to an unrelated local proc, not a value-form Exit().
    var LooperJson: string:= Hover(Fx, Db, 'Looper', 'json');
    FRec.Add(ID_EXITLOOP, not C4Rx(LooperJson, '"returns":\["AVal"\]'), LooperJson);
    FRec.Add(ID_LOOPER, C4Rx(LooperJson, '"returns":\["ERROR_OK"\]'), LooperJson);

    var BoolMd: string:= Hover(Fx, Db, 'IsPos', 'md');
    FRec.Add(ID_MD_BOOL, C4Rx(BoolMd, '\*\*Returns \(observed\):\*\*.*S2\.Length > 0'), BoolMd);
    var ProcMd: string:= Hover(Fx, Db, 'DoStuff', 'md');
    FRec.Add(ID_MD_PROC, not C4Rx(ProcMd, 'Returns \(observed\)'), ProcMd);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2HoverReturnsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2HoverReturnsTest.T1HoverReturnsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverReturnsCheck', [ID_DB, ID_B_MINED, ID_B_TYPE, ID_B_LINES, ID_I_OK, ID_I_NOUSER, ID_I_BAD, ID_I_DEDUP, ID_I_LINES,
    ID_P_EMPTY, ID_PARAMS, ID_EXITLOOP, ID_LOOPER, ID_MD_BOOL, ID_MD_PROC]);
  TDUnitX.RegisterTestFixture(TDLT4cs2HoverReturnsTest);

end.
