unit DLT.V250fpfix251.Rules;

/// <summary>FPFIX25-1 (2.5, FP floor, group G1 AstChecks + CloneChecks): one false-positive shape per rule row is
/// linted on a small fixture unit and must report 0, and the rule's positive control on the same engine must still
/// report its finding. Rules: missing-inherited-ctor / -dtor (ancestor TObject / TInterfacedObject declared in the
/// file), control-flow-in-finally (Break of a loop inside the finally), path-traversal (SQL text handed to a dataset
/// Open), float-equality-comparison (the equality primitive, the degenerate-range guard, a stored file stamp),
/// hardcoded-absolute-path (no-sink literal in a test unit), stat-gated-destructive (Append-else-Rewrite log idiom,
/// test scratch cleanup), dataset-open-without-close (function Result, a connection) and string-equality-comparison
/// on the index path (code-token literals), unsafe-shellexecute (nil verb = default verb). Two rows were already silent on the base and are kept as regression guards:
/// a local query freed in a finally (fix21) and clones in an ORM-generated unit (fix23, Lint.GeneratedCode).</summary>
/// <remarks>Every engine call is spawned on a scratch fixture; the engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it,
/// so the same area runs RED on the base engine and GREEN on the fixed one). Category v250fpfix251.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250fpfix251')]
  TDLV250FpFix251Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250FpFix251Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  CRLF = #13#10;
  R_CTOR = 'missing-inherited-ctor';
  R_DTOR = 'missing-inherited-dtor';
  R_CFIF = 'control-flow-in-finally';
  R_PATH = 'path-traversal';
  R_FLOAT = 'float-equality-comparison';
  R_HAP = 'hardcoded-absolute-path';
  R_STAT = 'stat-gated-destructive';
  R_DS = 'dataset-open-without-close';
  R_DUP = 'duplicate-code';
  R_STR = 'string-equality-comparison';
  R_SHELL = 'unsafe-shellexecute';

  IdCtorObj   = 'fix01 ctor of class(TObject) without inherited: 0';
  IdDtorIntf  = 'fix02 dtor of class(TInterfacedObject) without inherited: 0';
  IdCtorTp    = 'tp03 POSITIVE CONTROL: ctor of class(TComponent) without inherited: 1';
  IdHookTp    = 'tp04 POSITIVE CONTROL: AfterConstruction of class(TInterfacedObject) without inherited: 1';
  IdCfLoop    = 'fix05 Break of a for loop INSIDE the finally: 0';
  IdCfExitTp  = 'tp06 POSITIVE CONTROL: Exit in a finally: 1';
  IdCfBrkTp   = 'tp07 POSITIVE CONTROL: Break in a finally, loop OUTSIDE the try: 1';
  IdPathSql   = 'fix08 Q.Open(''SELECT * FROM '' + T): 0';
  IdPathTp    = 'tp09 POSITIVE CONTROL: AssignFile(F, Dir + Name): 1';
  IdFloatPrim = 'fix10 Result:= A = B on two Double parameters: 0';
  IdFloatRng  = 'fix11 if Hi = Lo then Exit before / (Hi - Lo): 0';
  IdFloatStmp = 'fix12 TFile.GetLastWriteTimeUtc(P) <> Stamp: 0';
  IdFloatTp   = 'tp13 POSITIVE CONTROL: if X = 0.1 then: 1';
  IdHapTest   = 'fix14 no-sink path const in a [TestFixture] unit: 0';
  IdHapTp     = 'tp15 POSITIVE CONTROL: LoadFromFile(''C:\Data\cfg.ini'') in a plain unit: 1';
  IdStatLog   = 'fix16 if FileExists then Append(T) else Rewrite(T): 0';
  IdStatTest  = 'fix17 FileExists -> DeleteFile in a test unit: 0';
  IdStatTp    = 'tp18 POSITIVE CONTROL: FileExists -> DeleteFile in a plain unit: 1';
  IdDsResult  = 'fix19 function opens its own Result: 0';
  IdDsConn    = 'fix20 local TFDConnection.Open: 0';
  IdDsFree    = 'fix21 local query Create / Open / finally Free (already silent on base): 0';
  IdDsTp      = 'tp22 POSITIVE CONTROL: local query Open, no Close / Free: 1';
  IdDupGen    = 'fix23 two identical bodies in an ORM-generated unit (already silent on base, Lint.GeneratedCode): 0';
  IdDupTp     = 'tp24 POSITIVE CONTROL: the same two bodies in a hand-written unit: 1';
  IdStrNode   = 'fix25 index path T = ''exprParens'' (lowerCamel token): 0';
  IdStrFlag   = 'fix26 index path A = ''--no-reindex'' / ''find_symbol'' (flag / snake token): 0';
  IdStrTp     = 'tp27 POSITIVE CONTROL: index path S = ''yes'' and S = ''Alex'': 2';
  IdShellNil  = 'fix28 ShellExecute(0, nil, PChar(SaveDialog.FileName), nil, nil, 1): 0';
  IdShellTp   = 'tp29 POSITIVE CONTROL: nil verb with runtime lpParameters: 1';
  IdFloatLim  = 'tp30 POSITIVE CONTROL: (V = LSL) or (V = USL) beside T:= V - LSL (no division): 2';

function U(const pIntf, pImpl: string): string;
begin
  Result:= 'unit u;' + CRLF + 'interface' + CRLF + pIntf + 'implementation' + CRLF + pImpl + 'end.' + CRLF;
end;

function Hits(const pOut, pRule: string): Integer;
begin
  Result:= TRegEx.Matches(pOut, '\[\w+\]\s+' + TRegEx.Escape(pRule) + ':').Count;
end;

function CountHits(pFx: TC4Fx; const pName, pText, pRule: string): Integer;
begin
  pFx.Put(pName, pText);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint', pFx.P(pName), '--enable', pRule], pFx.Work).Both;
  Result:= Hits(Out1, pRule);
end;

{ Two copies of one routine body with enough vocabulary to pass the clone floor. }
function CloneBodies: string;
const
  BODY = 'var' + CRLF + '  Total, Count: Integer;' + CRLF + '  Name: string;' + CRLF + 'begin' + CRLF
    + '  Total:= 0;' + CRLF + '  Count:= Length(AItems);' + CRLF + '  for var Item in AItems do' + CRLF
    + '  begin' + CRLF + '    Name:= Trim(Item.Caption) + IntToStr(Item.Tag);' + CRLF
    + '    if Pos(''#'', Name) > 0 then Inc(Total, Item.Width * 3) else Dec(Total, Item.Height div 2);' + CRLF
    + '    Writeln(Format(''%s=%d/%d'', [Name, Total, Count]));' + CRLF
    + '    if Item.Visible and not Item.Enabled then Total:= Total xor $FF;' + CRLF
    + '    case Item.Align of' + CRLF + '      alTop: Inc(Count, Item.Top);' + CRLF
    + '      alBottom: Dec(Count, Item.Left mod 5);' + CRLF + '    else' + CRLF
    + '      Count:= Max(Count, Item.ClientWidth - Item.ClientHeight);' + CRLF + '    end;' + CRLF
    + '    while Total > 1000 do Total:= Total shr 1;' + CRLF
    + '    Name:= StringReplace(Name, ''-'', ''_'', [rfReplaceAll, rfIgnoreCase]);' + CRLF
    + '    Item.Hint:= UpperCase(Name) + '' / '' + FloatToStr(Total / (Count + 1));' + CRLF + '  end;' + CRLF
    + '  Result:= Total + Count * 7;' + CRLF + 'end;' + CRLF;
begin
  Result:= 'function SumA(const AItems: TArray<TControl>): Integer;' + CRLF + BODY
    + 'function SumB(const AItems: TArray<TControl>): Integer;' + CRLF + BODY;
end;

procedure TDLV250FpFix251Test.SetupFixture;
  procedure Check(pFx: TC4Fx; const pId, pName, pText, pRule: string; pWant: Integer);
  begin
    var N: Integer:= CountHits(pFx, pName, pText, pRule);
    FRec.Add(pId, N = pWant, 'hits=' + IntToStr(N) + ' want=' + IntToStr(pWant));
  end;
const
  TEST_USES = 'uses DUnitX.TestFramework;' + CRLF;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250-fpfix251');
  try
    { missing-inherited-ctor / -dtor }
    Check(Fx, IdCtorObj, 'ctor1.pas', U('type' + CRLF + '  TP = class(TObject)' + CRLF + '  public' + CRLF
      + '    constructor Create;' + CRLF + '  end;' + CRLF, 'constructor TP.Create;' + CRLF + 'begin' + CRLF
      + '  Writeln(1);' + CRLF + 'end;' + CRLF), R_CTOR, 0);
    Check(Fx, IdDtorIntf, 'dtor1.pas', U('type' + CRLF + '  TP = class(TInterfacedObject)' + CRLF + '  public' + CRLF
      + '    destructor Destroy; override;' + CRLF + '  end;' + CRLF, 'destructor TP.Destroy;' + CRLF + 'begin' + CRLF
      + '  Writeln(1);' + CRLF + 'end;' + CRLF), R_DTOR, 0);
    Check(Fx, IdCtorTp, 'ctor2.pas', U('uses System.Classes;' + CRLF + 'type' + CRLF + '  TP = class(TComponent)'
      + CRLF + '  public' + CRLF + '    constructor Create(AOwner: TComponent); override;' + CRLF + '  end;' + CRLF,
      'constructor TP.Create(AOwner: TComponent);' + CRLF + 'begin' + CRLF + '  Writeln(1);' + CRLF + 'end;' + CRLF),
      R_CTOR, 1);
    Check(Fx, IdHookTp, 'hook1.pas', U('type' + CRLF + '  TP = class(TInterfacedObject)' + CRLF + '  public' + CRLF
      + '    procedure AfterConstruction; override;' + CRLF + '  end;' + CRLF, 'procedure TP.AfterConstruction;' + CRLF
      + 'begin' + CRLF + '  Writeln(1);' + CRLF + 'end;' + CRLF), R_CTOR, 1);

    { control-flow-in-finally }
    Check(Fx, IdCfLoop, 'cf1.pas', U('', 'procedure P(const A: TArray<Integer>);' + CRLF + 'begin' + CRLF + '  try'
      + CRLF + '    Writeln(0);' + CRLF + '  finally' + CRLF + '    for var I in A do' + CRLF + '    begin' + CRLF
      + '      if I < 0 then Break;' + CRLF + '      if I = 0 then Continue;' + CRLF + '      Writeln(I);' + CRLF
      + '    end;' + CRLF + '  end;' + CRLF + 'end;' + CRLF), R_CFIF, 0);
    Check(Fx, IdCfExitTp, 'cf2.pas', U('', 'procedure P;' + CRLF + 'begin' + CRLF + '  try' + CRLF + '    Writeln(0);'
      + CRLF + '  finally' + CRLF + '    Exit;' + CRLF + '  end;' + CRLF + 'end;' + CRLF), R_CFIF, 1);
    Check(Fx, IdCfBrkTp, 'cf3.pas', U('', 'procedure P(const A: TArray<Integer>);' + CRLF + 'begin' + CRLF
      + '  for var I in A do' + CRLF + '  begin' + CRLF + '    try' + CRLF + '      Writeln(I);' + CRLF + '    finally'
      + CRLF + '      Break;' + CRLF + '    end;' + CRLF + '  end;' + CRLF + 'end;' + CRLF), R_CFIF, 1);

    { path-traversal }
    Check(Fx, IdPathSql, 'pt1.pas', U('', 'procedure P(Q: TFDQuery; const T: string);' + CRLF + 'begin' + CRLF
      + '  Q.Open(''SELECT * FROM '' + T);' + CRLF + 'end;' + CRLF), R_PATH, 0);
    Check(Fx, IdPathTp, 'pt2.pas', U('', 'procedure P(const Dir, Name: string);' + CRLF + 'var' + CRLF + '  F: TextFile;'
      + CRLF + 'begin' + CRLF + '  AssignFile(F, Dir + Name);' + CRLF + 'end;' + CRLF), R_PATH, 1);

    { float-equality-comparison }
    Check(Fx, IdFloatPrim, 'fe1.pas', U('', 'function SameF(A, B: Double): Boolean;' + CRLF + 'begin' + CRLF
      + '  Result:= A = B;' + CRLF + 'end;' + CRLF), R_FLOAT, 0);
    Check(Fx, IdFloatRng, 'fe2.pas', U('', 'function Scale(W, Hi, Lo: Double): Double;' + CRLF + 'begin' + CRLF
      + '  if Hi = Lo then Exit(0);' + CRLF + '  Result:= W / (Hi - Lo);' + CRLF + 'end;' + CRLF), R_FLOAT, 0);
    Check(Fx, IdFloatStmp, 'fe3.pas', U('', 'procedure Touch(const P: string; Stamp: TDateTime);' + CRLF + 'begin'
      + CRLF + '  if TFile.GetLastWriteTimeUtc(P) <> Stamp then TFile.SetLastWriteTimeUtc(P, Stamp);' + CRLF + 'end;'
      + CRLF), R_FLOAT, 0);
    Check(Fx, IdFloatTp, 'fe4.pas', U('', 'procedure P(X: Double);' + CRLF + 'begin' + CRLF
      + '  if X = 0.1 then Writeln(X);' + CRLF + 'end;' + CRLF), R_FLOAT, 1);

    Check(Fx, IdFloatLim, 'fe5.pas', U('', 'function Status(V, LSL, USL: Double): Double;' + CRLF + 'begin' + CRLF
      + '  Result:= V - LSL;' + CRLF + '  if (V = LSL) or (V = USL) then Result:= 1;' + CRLF + 'end;' + CRLF), R_FLOAT, 2);

    { hardcoded-absolute-path }
    Check(Fx, IdHapTest, 'hap1.pas', 'unit hap1;' + CRLF + 'interface' + CRLF + TEST_USES + 'type' + CRLF
      + '  [TestFixture]' + CRLF + '  TT = class' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + 'const' + CRLF
      + '  STUB = ''C:\stub\a.pas'';' + CRLF + 'end.' + CRLF, R_HAP, 0);
    Check(Fx, IdHapTp, 'hap2.pas', U('uses System.Classes;' + CRLF, 'procedure P(L: TStringList);' + CRLF + 'begin'
      + CRLF + '  L.LoadFromFile(''C:\Data\cfg.ini'');' + CRLF + 'end;' + CRLF), R_HAP, 1);

    { stat-gated-destructive; 2.11: a delete of the very file that was found is no finding any more, so both cases delete when a file is missing }
    Check(Fx, IdStatLog, 'sg1.pas', U('', 'procedure Log(const F, S: string);' + CRLF + 'var' + CRLF + '  T: TextFile;'
      + CRLF + 'begin' + CRLF + '  AssignFile(T, F);' + CRLF + '  if FileExists(F) then Append(T) else Rewrite(T);'
      + CRLF + '  Writeln(T, S);' + CRLF + '  CloseFile(T);' + CRLF + 'end;' + CRLF), R_STAT, 0);
    Check(Fx, IdStatTest, 'sg2.pas', 'unit sg2;' + CRLF + 'interface' + CRLF + TEST_USES + 'implementation' + CRLF
      + 'procedure Cleanup(const Tmp: string);' + CRLF + 'begin' + CRLF + '  if not FileExists(Tmp + ''.keep'') then DeleteFile(Tmp);'
      + CRLF + 'end;' + CRLF + 'end.' + CRLF, R_STAT, 0);
    Check(Fx, IdStatTp, 'sg3.pas', U('', 'procedure Cleanup(const Tmp: string);' + CRLF + 'begin' + CRLF
      + '  if not FileExists(Tmp + ''.keep'') then DeleteFile(Tmp);' + CRLF + 'end;' + CRLF), R_STAT, 1);

    { dataset-open-without-close }
    Check(Fx, IdDsResult, 'ds1.pas', U('', 'function OpenRepo(const F: string): TFDQuery;' + CRLF + 'begin' + CRLF
      + '  Result:= TFDQuery.Create(nil);' + CRLF + '  Result.SQL.Text:= F;' + CRLF + '  Result.Open;' + CRLF + 'end;'
      + CRLF), R_DS, 0);
    Check(Fx, IdDsConn, 'ds2.pas', U('', 'procedure P(const F: string);' + CRLF + 'var' + CRLF
      + '  C: TFDConnection;' + CRLF + 'begin' + CRLF + '  C:= TFDConnection.Create(nil);' + CRLF
      + '  C.Params.Database:= F;' + CRLF + '  C.Open;' + CRLF + '  Writeln(C.Connected);' + CRLF + 'end;' + CRLF), R_DS, 0);
    Check(Fx, IdDsFree, 'ds3.pas', U('', 'procedure P(C: TFDConnection);' + CRLF + 'var' + CRLF + '  VQuery: TFDQuery;'
      + CRLF + 'begin' + CRLF + '  VQuery:= TFDQuery.Create(nil);' + CRLF + '  try' + CRLF
      + '    VQuery.Connection:= C;' + CRLF + '    VQuery.Open(''SELECT 1'');' + CRLF + '  finally' + CRLF
      + '    VQuery.Free;' + CRLF + '  end;' + CRLF + 'end;' + CRLF), R_DS, 0);
    Check(Fx, IdDsTp, 'ds4.pas', U('', 'procedure P(C: TFDConnection);' + CRLF + 'var' + CRLF + '  VQuery: TFDQuery;'
      + CRLF + 'begin' + CRLF + '  VQuery:= TFDQuery.Create(nil);' + CRLF + '  VQuery.Connection:= C;' + CRLF
      + '  VQuery.Open(''SELECT 1'');' + CRLF + '  Writeln(VQuery.Fields[0].AsString);' + CRLF + 'end;' + CRLF), R_DS, 1);

    { duplicate-code }
    Check(Fx, IdDupGen, 'dup1.pas', U('', '{$REGION ''DB-RAD 1''}' + CRLF + CloneBodies + '{$ENDREGION}' + CRLF),
      R_DUP, 0);
    Check(Fx, IdDupTp, 'dup2.pas', U('', CloneBodies), R_DUP, 1);
    { unsafe-shellexecute }
    Check(Fx, IdShellNil, 'sh1.pas', U('', 'procedure P(D: TSaveDialog);' + CRLF + 'begin' + CRLF + '  if D.Execute then'
      + CRLF + '    ShellExecute(0, nil, PChar(D.FileName), nil, nil, 1);' + CRLF + 'end;' + CRLF), R_SHELL, 0);
    Check(Fx, IdShellTp, 'sh2.pas', U('', 'procedure P(const F, Args: string);' + CRLF + 'begin' + CRLF
      + '  ShellExecute(0, nil, PChar(F), PChar(Args), nil, 1);' + CRLF + 'end;' + CRLF), R_SHELL, 1);
  finally
    Fx.Free;
  end;

  { string-equality-comparison: the index (store) path, so the fixture is indexed first }
  var Fs: TC4Fx:= TC4Fx.Create('v250-fpfix251-str');
  try
    Fs.Put('se.pas', U('', 'function F1(const T: string): Boolean;' + CRLF + 'begin' + CRLF
      + '  Result:= T = ''exprParens'';' + CRLF + 'end;' + CRLF + 'function F2(const A: string): Boolean;' + CRLF
      + 'begin' + CRLF + '  Result:= (A = ''--no-reindex'') or (A = ''find_symbol'');' + CRLF + 'end;' + CRLF
      + 'function F3(const S: string): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= S = ''yes'';' + CRLF + 'end;'
      + CRLF + 'function F4(const S: string): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= S = ''Alex'';' + CRLF
      + 'end;' + CRLF));
    Fs.Index(Fs.Work, Fs.Db);
    var Out2: string:= TDLProcess.Run(TT3.Exe, ['lint', Fs.P('se.pas'), '--db', Fs.Db, '--enable', R_STR],
      Fs.Work).Both;
    var Lines: TArray<string>:= Out2.Split([#10]);
    var NNode, NFlag, NTp: Integer;
    NNode:= 0;
    NFlag:= 0;
    NTp:= 0;
    for var Ln: string in Lines do
    begin
      if Hits(Ln, R_STR) = 0 then Continue;
      if Ln.Contains('se.pas:6:') then Inc(NNode)
      else if Ln.Contains('se.pas:10:') then Inc(NFlag)
      else if Ln.Contains('se.pas:14:') or Ln.Contains('se.pas:18:') then Inc(NTp);
    end;
    FRec.Add(IdStrNode, NNode = 0, 'hits=' + IntToStr(NNode) + ' want=0');
    FRec.Add(IdStrFlag, NFlag = 0, 'hits=' + IntToStr(NFlag) + ' want=0');
    FRec.Add(IdStrTp, NTp = 2, 'hits=' + IntToStr(NTp) + ' want=2');
  finally
    Fs.Free;
  end;
end;

procedure TDLV250FpFix251Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250FpFix251Test.V250FpFix251Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250FpFix251Check', [IdCtorObj, IdDtorIntf, IdCtorTp, IdHookTp, IdCfLoop, IdCfExitTp, IdCfBrkTp,
    IdPathSql, IdPathTp, IdFloatPrim, IdFloatRng, IdFloatStmp, IdFloatTp, IdHapTest, IdHapTp, IdStatLog, IdStatTest,
    IdStatTp, IdDsResult, IdDsConn, IdDsFree, IdDsTp, IdDupGen, IdDupTp, IdStrNode, IdStrFlag, IdStrTp, IdShellNil, IdShellTp, IdFloatLim]);
  TDUnitX.RegisterTestFixture(TDLV250FpFix251Test);
end.
