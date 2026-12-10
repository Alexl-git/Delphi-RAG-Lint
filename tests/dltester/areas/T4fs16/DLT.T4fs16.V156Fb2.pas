unit DLT.T4fs16.V156Fb2;

/// <summary>Twin of run_v156_FB2.ps1 (1.56 lane FB-2): happens-before phase 3 -- check-init reads the index's indirect-call edges (indirect_edges), the stored must-write facts (symbol_facts.must_writes) and keeps its argument events on a numeric target (data_flows.val_class). tests\fixtures\v156-fb2 (three units) is indexed into a scratch DB and `check-init --json` asked. V = the facts the cases stand on, I = indirect edges (I1 / I4 / I6 SET relying on edges, I7 SET without, twins I2 / I3 / I5 MAY-BE-UNSET), F = must-write facts under --max-routines 2, A = numeric by-ref argument events, D = the same on a copy that also holds dsfield / except rows, BASE = the optional base-engine RED.</summary>
/// <remarks>Twin of run_v156_FB2.ps1, check for check (the runner's labels; the I1 / I4 / I6 loop is three ids per label). The D arm writes the two rows into the DB copy with FireDAC (the runner's DlSqlite). The BASE arm needs a second engine: the runner's -BaseExe is the environment variable DLTESTER_BASE_EXE here; without it the five BASE ids are the runner's skipped arm (Assert.Pass SKIP). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FB2.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V156Fb2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V156Fb2S16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4f.Common,
  DLT.T4fs16.H2Common;

const
  BaseEnv = 'DLTESTER_BASE_EXE';
  ReliedOn = 'relied-on-indirect-edges';
  NoAnswer = '(no answer)';
  IdIndex = 'index of the fixture exits 0';
  IdV1 = 'V1 indirect_edges holds the edges of UseCfg1 / UseCfg4 / Tick';
  IdV2 = 'V2 no edge for the two-line binding of UseCfg5 (the I5 twin stands on it)';
  IdV3 = 'V3 must_writes of TFbBig.Init is FList';
  IdV4 = 'V4 must_writes of TFbBig.InitMaybe is empty (conditional write)';
  IdV5 = 'V5 data_flows holds a VALUE arg row for GTotal (val_class <> empty)';
  IdI7 = 'I7 a use proven inside its own routine relies on no edge: SET without relied-on-indirect-edges';
  IdI2 = 'I2 twin (callback runs before the write): MAY-BE-UNSET';
  IdI2b = 'I2 judged through the slot call, not as an escaped root';
  IdI3 = 'I3 twin (slot copied away): MAY-BE-UNSET + escaped-routine';
  IdI3b = 'I3 the answer says why the edge was not enough';
  IdI5 = 'I5 twin (no edge for the binding): MAY-BE-UNSET + escaped-routine';
  IdI5b = 'I5 the answer says why (no indirect-call edge)';
  IdF1 = 'F1 FList with --max-routines 2: SET';
  IdF1b = 'F1 one flow graph only: the constructor (Init is proven by its fact, no other method has a writer)';
  IdF2 = 'F2 twin FCount (conditional writer): MAY-BE-UNSET + ctor-misses-field';
  IdF2b = 'F2 not a budget answer';
  IdA1 = 'A1 the writers of GTotal are the var arguments of the two Fill calls';
  IdA2 = 'A2 the uses are `Seen := GTotal` and `Show(GTotal)`';
  IdA3 = 'A3 GTotal is SET';
  IdD0 = 'D0 two rows (src_kind dsfield / except, source named GTotal, val_class empty) written into the copy';
  IdD1 = 'D1 a dsfield / except source named like the target is no argument event: writers unchanged';
  IdD2 = 'D2 uses unchanged';
  IdBaseF = 'BASE FList with --max-routines 2 is a budget answer without the lane';
  IdBaseG = 'BASE GTotal events differ without the lane (a value row read as an argument row)';
  BaseTargets: array[0..2] of string = ('uFb2Ind.GCfg1', 'uFb2Ind.GCfg4', 'uFb2Ind.GCfg6');
  LoopIds: array[0..2] of string = ('I1', 'I4', 'I6');
  LoopWhat: array[0..2] of string = ('callback argument called after the write', 'unit-level procedural variable', 'event property over a field');
  LoopTarget: array[0..2] of string = ('uFb2Ind.GCfg1', 'uFb2Ind.GCfg4', 'uFb2Ind.GCfg6');
  MaxRoutines = 2;
  SqlLimit = '1000';

type
  TUse = record
    Verdict: string;
    Reasons: TArray<string>;
    Why: string;
  end;

  TArgShape = record
    Verdict: string;
    Writers: string;
    UseList: string;
  end;

function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then Exit(True);
end;

function Member(pO: TJSONValue; const pKey: string): TJSONValue;
begin
  Result:= (if pO is TJSONObject then TJSONObject(pO).GetValue(pKey) else nil);
end;

function Text(pO: TJSONValue; const pKey: string): string;
begin
  var V: TJSONValue:= Member(pO, pKey);
  Result:= (if (V = nil) or (V is TJSONNull) then '' else V.Value);
end;

function Items(pO: TJSONValue; const pKey: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= Member(pO, pKey);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do Result:= Result + [E]
  else if (V <> nil) and not (V is TJSONNull) then Result:= [V];  // dl:ok is-not-operator@0ffe -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner -not (... -is ...) condition; same truth table
end;

{ The runner's truthiness of a JSON member: true / non-zero / non-empty. }
function Truthy(pO: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= Member(pO, pKey);
  if (V = nil) or (V is TJSONNull) then Exit(False);
  if V is TJSONBool then Exit(TJSONBool(V).AsBoolean);
  Result:= (V.Value <> '') and (V.Value <> '0');
end;

function Strs(const pItems: TArray<TJSONValue>): TArray<string>;
begin
  Result:= nil;
  for var E: TJSONValue in pItems do
    if not (E is TJSONNull) and (E.Value <> '') then Result:= Result + [E.Value];  // dl:ok is-not-operator@6cfe -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner -not (... -is ...) condition; same truth table
end;

function Uniq(const pList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList do
    if not Has(Result, S) then Result:= Result + [S];
end;

{ The runner's Lane-Answer: check-init --json parsed as ONE document; nil when no stdout or not JSON. }
function Answer(const pWork, pExe, pDb, pTarget: string; const pMore: TArray<string>): TJSONValue;
begin
  var Args: TArray<string>:= ['check-init', pTarget, '--db', TT4fDb.Guard(pDb), '--json'];
  Args:= Args + pMore;
  var R: TDLProcResult:= TH2.Eng(pWork, Args, pExe);
  Result:= nil;
  if R.StdOut.Trim <> '' then Result:= TJSONObject.ParseJSONValue(R.StdOut);
end;

{ The runner's Use-Of: verdict + reasons + why of the one judged use. }
function UseOf(pAnswer: TJSONValue): TUse;
begin
  Result.Reasons:= nil;
  Result.Why:= '';
  if pAnswer = nil then
  begin
    Result.Verdict:= NoAnswer;
    Exit;
  end;
  var UseList: TArray<TJSONValue>:= Items(pAnswer, 'uses');
  var U: TJSONValue:= (if Length(UseList) > 0 then UseList[0] else nil);
  Result.Verdict:= Text(pAnswer, 'verdict');
  if U <> nil then Result.Reasons:= Strs(Items(U, 'reasons'));
  Result.Reasons:= Uniq(Result.Reasons + Strs(Items(pAnswer, 'reasons')));
  if U <> nil then Result.Why:= Text(U, 'why');
end;

function Show(const pUse: TUse): string;
begin
  Result:= 'verdict=' + pUse.Verdict + ' reasons=[' + string.Join(',', pUse.Reasons) + ']';
end;

function ArgShape(const pWork, pExe, pDb: string): TArgShape;
begin
  var A: TJSONValue:= Answer(pWork, pExe, pDb, 'uFb2Arg.GTotal', nil);
  try
    Result.Verdict:= (if A <> nil then Text(A, 'verdict') else NoAnswer);
    Result.Writers:= '';
    Result.UseList:= '';
    if A = nil then Exit;
    for var W: TJSONValue in Items(A, 'writers') do
      Result.Writers:= Result.Writers + (if Result.Writers = '' then '' else ',') + Text(W, 'line') + ':' + Text(W, 'how');
    for var U: TJSONValue in Items(A, 'uses') do
      Result.UseList:= Result.UseList + (if Result.UseList = '' then '' else ',') + Text(U, 'line');
  finally
    A.Free;
  end;
end;

{ Lines of pFile matching pPattern (Select-String, case-insensitive), 1-based. }
function LinesMatching(const pFile, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var All: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(All) do
    if TRegEx.IsMatch(All[I], pPattern, [roIgnoreCase]) then Result:= Result + [I + 1];
end;

function Nth(const pList: TArray<Integer>; pIndex: Integer): string;
begin
  Result:= (if pIndex < Length(pList) then IntToStr(pList[pIndex]) else '');  // dl:ok index-possibly-out-of-range@d274 -- REVIEWED 2026-12-09 DTEST4F: upper bound guarded by the if on the same line; callers pass non-negative loop indices
end;

function FirstLine(const pList: TArray<Integer>): string;
begin
  Result:= Nth(pList, 0);
end;

procedure TDLT4fs16V156Fb2Test.SetupFixture;  // dl:ok cyclomatic-complexity@a06a -- REVIEWED 2026-12-09 DTEST4F: one routine per runner check block, check for check; splitting would separate arms the runner keeps together
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-fb2');
  try
    var Work: string:= Fx.Work;
    Fx.CopyFixture('tests\fixtures\v156-fb2', 'fx-lane');
    var Db: string:= TT4fDb.Guard(Fx.P('fb2-lane.sqlite'));
    var Ix: TDLProcResult:= TH2.Eng(Work, ['index', Fx.P('fx-lane'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'rc=' + IntToStr(Ix.ExitCode));

    // V: the facts the cases stand on
    var Edges: TTwinRows:= TH2.Rows(Work, Db, 'SELECT t.name AS target, e.kind FROM indirect_edges e JOIN symbols t ON t.id = e.target_symbol_id WHERE e.ref_id IS NOT NULL ORDER BY t.name', SqlLimit);
    var EdgeNames: TArray<string>:= nil;
    for var I: Integer:= 0 to Edges.Count - 1 do EdgeNames:= EdgeNames + [Edges.Cell(I, 'target')];
    FRec.Add(IdV1, Has(EdgeNames, 'UseCfg1') and Has(EdgeNames, 'UseCfg4') and Has(EdgeNames, 'Tick'), 'targets=' + string.Join(',', EdgeNames));
    FRec.Add(IdV2, not Has(EdgeNames, 'UseCfg5'));
    var Mw: TTwinRows:= TH2.Rows(Work, Db, 'SELECT s.name, f.must_writes FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.qualified_name LIKE ''uFb2Fields.TFbBig.Init%'' ORDER BY s.name', SqlLimit);
    var MwInit: TArray<Integer>:= nil;
    var MwMaybe: TArray<Integer>:= nil;
    for var I: Integer:= 0 to Mw.Count - 1 do
    begin
      if SameText(Mw.Cell(I, 'name'), 'Init') then MwInit:= MwInit + [I];
      if SameText(Mw.Cell(I, 'name'), 'InitMaybe') then MwMaybe:= MwMaybe + [I];
    end;
    FRec.Add(IdV3, (Length(MwInit) = 1) and SameText(Mw.Cell(MwInit[0], 'must_writes'), 'FList'), 'rows=' + IntToStr(Length(MwInit)));
    FRec.Add(IdV4, (Length(MwMaybe) = 1) and (Mw.Cell(MwMaybe[0], 'must_writes') = ''));
    var Vr: TTwinRows:= TH2.Rows(Work, Db, 'SELECT d.val_class, d.dst_line FROM data_flows d WHERE d.dst_kind = ''arg'' AND d.src_name = ''GTotal'' ORDER BY d.dst_line, d.val_class', SqlLimit);
    var VrNonEmpty: Integer:= 0;
    for var I: Integer:= 0 to Vr.Count - 1 do
      if Vr.Cell(I, 'val_class') <> '' then Inc(VrNonEmpty);
    FRec.Add(IdV5, VrNonEmpty >= 1, 'rows=' + IntToStr(Vr.Count));

    // I: indirect edges
    for var K: Integer:= 0 to High(LoopIds) do
    begin
      var A: TJSONValue:= Answer(Work, '', Db, LoopTarget[K], nil);
      try
        var U: TUse:= UseOf(A);
        FRec.Add(LoopIds[K] + ' ' + LoopWhat[K] + ': SET', SameText(U.Verdict, 'SET'), Show(U));
        FRec.Add(LoopIds[K] + ' the SET names what it relied on (' + ReliedOn + ')', Has(U.Reasons, ReliedOn) and TRegEx.IsMatch(U.Why, 'runs only through', [roIgnoreCase]), 'why=' + U.Why);
      finally
        A.Free;
      end;
    end;
    var A7: TJSONValue:= Answer(Work, '', Db, 'uFb2Ind.GCfg7', nil);
    try
      var U7: TUse:= UseOf(A7);
      FRec.Add(IdI7, SameText(U7.Verdict, 'SET') and not Has(U7.Reasons, ReliedOn), Show(U7));
    finally
      A7.Free;
    end;
    var A2: TJSONValue:= Answer(Work, '', Db, 'uFb2Ind.GCfg2', nil);
    try
      var U2: TUse:= UseOf(A2);
      FRec.Add(IdI2, SameText(U2.Verdict, 'MAY-BE-UNSET'), Show(U2));
      FRec.Add(IdI2b, not Has(U2.Reasons, 'escaped-routine'), Show(U2));
    finally
      A2.Free;
    end;
    var A3: TJSONValue:= Answer(Work, '', Db, 'uFb2Ind.GCfg3', nil);
    try
      var U3: TUse:= UseOf(A3);
      FRec.Add(IdI3, SameText(U3.Verdict, 'MAY-BE-UNSET') and Has(U3.Reasons, 'escaped-routine'), Show(U3));
      FRec.Add(IdI3b, TRegEx.IsMatch(U3.Why, 'read as a value', [roIgnoreCase]), 'why=' + U3.Why);
    finally
      A3.Free;
    end;
    var A5: TJSONValue:= Answer(Work, '', Db, 'uFb2Ind.GCfg5', nil);
    try
      var U5: TUse:= UseOf(A5);
      FRec.Add(IdI5, SameText(U5.Verdict, 'MAY-BE-UNSET') and Has(U5.Reasons, 'escaped-routine'), Show(U5));
      FRec.Add(IdI5b, TRegEx.IsMatch(U5.Why, 'no indirect-call edge', [roIgnoreCase]), 'why=' + U5.Why);
    finally
      A5.Free;
    end;

    // F: must-write facts
    var Budget: TArray<string>:= ['--max-routines', IntToStr(MaxRoutines)];
    var F1: TJSONValue:= Answer(Work, '', Db, 'uFb2Fields.TFbBig.FList', Budget);
    try
      var F1v: string:= (if F1 <> nil then Text(F1, 'verdict') else NoAnswer);
      FRec.Add(IdF1, SameText(F1v, 'SET'), 'verdict=' + F1v);
      FRec.Add(IdF1b, (F1 <> nil) and not Truthy(Member(F1, 'budget'), 'exhausted') and (Text(Member(F1, 'budget'), 'routines') = '1'), 'routines=' + Text(Member(F1, 'budget'), 'routines'));
    finally
      F1.Free;
    end;
    var F2: TJSONValue:= Answer(Work, '', Db, 'uFb2Fields.TFbBig.FCount', Budget);
    try
      var F2v: string:= (if F2 <> nil then Text(F2, 'verdict') else NoAnswer);
      var F2r: TArray<string>:= nil;
      if F2 <> nil then
      begin
        F2r:= Strs(Items(F2, 'reasons'));
        for var U: TJSONValue in Items(F2, 'uses') do F2r:= F2r + Strs(Items(U, 'reasons'));
        F2r:= Uniq(F2r);
      end;
      FRec.Add(IdF2, SameText(F2v, 'MAY-BE-UNSET') and Has(F2r, 'ctor-misses-field'), 'verdict=' + F2v + ' reasons=[' + string.Join(',', F2r) + ']');
      FRec.Add(IdF2b, (F2 <> nil) and not Truthy(Member(F2, 'budget'), 'exhausted') and not Has(F2r, 'budget'), 'routines=' + Text(Member(F2, 'budget'), 'routines'));
    finally
      F2.Free;
    end;

    // A: numeric by-ref argument
    var ArgSrc: string:= TPath.Combine(Fx.P('fx-lane'), 'uFb2Arg.pas');
    var Fill: TArray<Integer>:= LinesMatching(ArgSrc, '^\s*Fill\(GTotal\);');
    var Seen: string:= FirstLine(LinesMatching(ArgSrc, '^\s*Seen := GTotal;'));
    var ShowLn: string:= FirstLine(LinesMatching(ArgSrc, '^\s*Show\(GTotal\);'));
    var WantW: string:= Nth(Fill, 0) + ':var-arg,' + Nth(Fill, 1) + ':var-arg';
    var WantU: string:= Seen + ',' + ShowLn;
    var As_: TArgShape:= ArgShape(Work, '', Db);
    FRec.Add(IdA1, (Length(Fill) = 2) and (As_.Writers = WantW), 'writers=' + As_.Writers + ' expected=' + WantW);
    FRec.Add(IdA2, As_.UseList = WantU, 'uses=' + As_.UseList + ' expected=' + WantU);
    FRec.Add(IdA3, SameText(As_.Verdict, 'SET'), 'verdict=' + As_.Verdict);

    // D: 1.56 source kinds that are no read of the target (rows written into a COPY of the index)
    var DsDb: string:= TT4fDb.Guard(Fx.P('fb2-ds.sqlite'));
    TH2.CopyDb(Db, DsDb);
    var DfCols: TArray<string>:= TH2.TableCols(DsDb, 'data_flows');
    var Added: Integer:= 0;
    const Pick = 'SELECT rowid FROM data_flows WHERE dst_kind = ''arg'' AND src_name = ''GTotal'' AND val_class <> '''' LIMIT 1';
    if TH2.Scalar(DsDb, Pick) <> '' then
      for var Kind: string in ['dsfield', 'except'] do
      begin
        var Sel: string:= '';
        for var C: string in DfCols do
        begin
          var Part: string:= C;
          if SameText(C, 'val_class') then Part:= ''''''
          else if SameText(C, 'src_kind') then Part:= '''' + Kind + ''''
          else if SameText(C, 'src_index') then Part:= 'src_index + 100 + ' + IntToStr(Added);
          Sel:= Sel + (if Sel = '' then '' else ', ') + Part;
        end;
        var Ch: Integer:= TH2.Exec(DsDb, 'INSERT INTO data_flows(' + string.Join(', ', DfCols) + ') SELECT ' + Sel + ' FROM data_flows WHERE rowid = (' + Pick + ')');
        if Ch > 0 then Added:= Added + Ch;
      end;
    FRec.Add(IdD0, IntToStr(Added) = '2', 'wrote ''' + IntToStr(Added) + ''' rows');
    var Ds: TArgShape:= ArgShape(Work, '', DsDb);
    FRec.Add(IdD1, Ds.Writers = WantW, 'writers=' + Ds.Writers + ' expected=' + WantW);
    FRec.Add(IdD2, Ds.UseList = WantU, 'uses=' + Ds.UseList + ' expected=' + WantU);

    // BASE: the lane's RED, on request (the runner's -BaseExe)
    var BaseExe: string:= GetEnvironmentVariable(BaseEnv);
    if BaseExe <> '' then
    begin
      Fx.CopyFixture('tests\fixtures\v156-fb2', 'fx-base');
      var BaseDb: string:= TT4fDb.Guard(Fx.P('fb2-base.sqlite'));
      TH2.Eng(Work, ['index', Fx.P('fx-base'), '--db', BaseDb], BaseExe);
      for var T: string in BaseTargets do
      begin
        var BA: TJSONValue:= Answer(Work, BaseExe, BaseDb, T, nil);
        try
          var BU: TUse:= UseOf(BA);
          FRec.Add('BASE ' + T + ' is not SET without the lane', not SameText(BU.Verdict, 'SET'), Show(BU));
        finally
          BA.Free;
        end;
      end;
      var BF: TJSONValue:= Answer(Work, BaseExe, BaseDb, 'uFb2Fields.TFbBig.FList', Budget);
      try
        FRec.Add(IdBaseF, (BF <> nil) and not SameText(Text(BF, 'verdict'), 'SET'), 'verdict=' + Text(BF, 'verdict'));
      finally
        BF.Free;
      end;
      var BS: TArgShape:= ArgShape(Work, BaseExe, BaseDb);
      FRec.Add(IdBaseG, (BS.Writers <> WantW) or (BS.UseList <> WantU), 'writers=' + BS.Writers + ' uses=' + BS.UseList);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V156Fb2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V156Fb2Test.T1V156Fb2S16Check(const pId: string);
begin
  if pId.StartsWith('BASE ') and (GetEnvironmentVariable(BaseEnv) = '') then
  begin
    Assert.Pass('SKIP BASE: the runner''s -BaseExe arm; set ' + BaseEnv + ' to a base engine');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [IdIndex, IdV1, IdV2, IdV3, IdV4, IdV5];
  for var K: Integer:= 0 to High(LoopIds) do
    Result:= Result + [LoopIds[K] + ' ' + LoopWhat[K] + ': SET', LoopIds[K] + ' the SET names what it relied on (' + ReliedOn + ')'];
  Result:= Result + [IdI7, IdI2, IdI2b, IdI3, IdI3b, IdI5, IdI5b, IdF1, IdF1b, IdF2, IdF2b, IdA1, IdA2, IdA3, IdD0, IdD1, IdD2];
  for var T: string in BaseTargets do Result:= Result + ['BASE ' + T + ' is not SET without the lane'];
  Result:= Result + [IdBaseF, IdBaseG];
end;

initialization
  TC4Registry.Add('T1V156Fb2S16Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16V156Fb2Test);

end.
