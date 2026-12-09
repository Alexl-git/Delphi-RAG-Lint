unit DLT.T4fs15.PropAccessExtract;

/// <summary>Twin of run_prop_access_extract.ps1 (proptree assignability engine, Task 6): the parser records symbols.prop_access = ro / rw / wo from each property's read / write accessor clause (NULL for a bare redeclaration) and `proptree` derives is_writable = (prop_access is not 'ro') with a bare redeclaration inheriting the nearest class ancestor's clause. Fixture PropAccFix.pas: TAccBase (RO read, RW read+write, WO write), TAccSub (bare `property RO;`), TAccSubW (`property RO read FRO write FRO`). Stored values are read straight from the DB; is_writable comes from `proptree --qname ... --format json`.</summary>
/// <remarks>Twin of run_prop_access_extract.ps1, check for check (up to 18 checks, 1:1; the is_writable checks of a proptree whose JSON did not parse are not recorded, as the runner prints them only when the tree parsed). The runner's DlSqlite reads are FireDAC SQLite on a scratch DB; the engine is spawned (TDLProcess) from the scratch folder, proptree output parsed from stdout only (the runner does not merge stderr there). Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_prop_access_extract.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PropAccessExtractTest = class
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
    procedure T1S15PropAccessExtractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdIdx = 'index exits 0';
  IdBaseRo = 'TAccBase.RO prop_access == ''ro''';
  IdBaseRw = 'TAccBase.RW prop_access == ''rw''';
  IdBaseWo = 'TAccBase.WO prop_access == ''wo''';
  IdSubNull = 'TAccSub.RO (bare) prop_access IS NULL';
  IdSubWRw = 'TAccSubW.RO prop_access == ''rw''';
  IdBaseExit = 'TAccBase proptree exits 0';
  IdBaseJson = 'TAccBase proptree parses as JSON';
  IdBaseRoW = 'TAccBase.RO is_writable == false (read-only)';
  IdBaseRwW = 'TAccBase.RW is_writable == true (read-write)';
  IdBaseWoW = 'TAccBase.WO is_writable == true (write-only)';
  IdSubExit = 'TAccSub proptree exits 0';
  IdSubW = 'TAccSub.RO is_writable == false (INHERITED read-only)';
  IdSubWExit = 'TAccSubW proptree exits 0';
  IdSubWW = 'TAccSubW.RO is_writable == true (own rw)';
  FixText =
    'unit PropAccFix;'#10#10'interface'#10#10'type'#10'  TAccBase = class(TPersistent)'#10'  private'#10'    FRO: Integer;'#10'    FRW: Integer;'#10'    FWO: Integer;'#10'  published'#10 +
    '    property RO: Integer read FRO;'#10'    property RW: Integer read FRW write FRW;'#10'    property WO: Integer write FWO;'#10'  end;'#10#10 +
    '  TAccSub = class(TAccBase)'#10'  published'#10'    property RO;   // bare redeclaration -> inherits ancestor''s ''ro'''#10'  end;'#10#10 +
    '  TAccSubW = class(TAccBase)'#10'  published'#10'    property RO read FRO write FRO;   // re-states read + adds write -> ''rw'''#10'  end;'#10#10'implementation'#10#10'end.'#10;

type
  /// <summary>The runner's Get-Tree result: the parsed JSON (nil when it did not parse) and the exit code.</summary>
  TTreeRun = record
    Tree: TJSONValue;
    Exit: Integer;
    Raw: string;
  end;

{ The runner's "SELECT prop_access ..." read: MISSING / NULL / the text. }
function StoredAccess(pConn: TFDConnection; const pQName: string): string;
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.Open('SELECT prop_access FROM symbols WHERE qualified_name=''' + pQName + ''' AND kind=''property''');  // dl:ok sql-injection-concat@58a8, path-traversal@58a8 -- DTEST4F: pQName is a fixed fixture qualified name on a scratch DB, not user input; no path is built here; REVIEWED 2026-12-09 DTEST4F: pQName is a fixed fixture qualified name on a scratch DB, not user input; no path is built here
    if Q.IsEmpty then Result:= 'MISSING'
    else if Q.Fields[0].IsNull then Result:= 'NULL'
    else Result:= Q.Fields[0].AsString;
    Q.Close;
  finally
    Q.Free;
  end;
end;

function GetTree(const pEng, pWork, pDb, pQName: string): TTreeRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(pEng, ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb], pWork);
  Result.Exit:= R.ExitCode;
  Result.Raw:= R.StdOut;
  Result.Tree:= TJSONObject.ParseJSONValue(R.StdOut);
end;

{ The runner's IndexByPath: the .properties of the tree (of every element when the tree is an array), the last entry of a path wins. }
function IndexByPath(pTree: TJSONValue): TDictionary<string, TJSONObject>;
begin
  var Dict: TDictionary<string, TJSONObject>:= TDictionary<string, TJSONObject>.Create(TIStringComparer.Ordinal);
  Result:= Dict;
  var Collect: TProc<TJSONValue>:= procedure(pNode: TJSONValue)
    begin
      if pNode is not TJSONObject then Exit;
      var Props: TJSONValue:= TJSONObject(pNode).GetValue('properties');
      if Props is TJSONArray then
      begin
        for var E: TJSONValue in TJSONArray(Props) do
          if E is TJSONObject then
          begin
            var Pth: TJSONValue:= TJSONObject(E).GetValue('path');
            if Pth <> nil then Dict.AddOrSetValue(Pth.Value, TJSONObject(E));
          end;
      end
      else if Props is TJSONObject then
      begin
        var Pth: TJSONValue:= TJSONObject(Props).GetValue('path');
        if Pth <> nil then Dict.AddOrSetValue(Pth.Value, TJSONObject(Props));
      end;
    end;
  if pTree is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(pTree) do Collect(E);
  end
  else Collect(pTree);
end;

{ ($b[path].is_writable -eq <pWant>) for a JSON boolean; a missing path or field is $null, never equal. }
function WritableIs(pIdx: TDictionary<string, TJSONObject>; const pPath: string; pWant: Boolean): Boolean;
begin
  var O: TJSONObject:= nil;
  Result:= False;
  if pIdx.TryGetValue(pPath, O) and (O.GetValue('is_writable') is TJSONBool) then
    Result:= TJSONBool(O.GetValue('is_writable')).AsBoolean = pWant;
end;

function WritableText(pIdx: TDictionary<string, TJSONObject>; const pPath: string): string;
begin
  var O: TJSONObject:= nil;
  Result:= '';
  if pIdx.TryGetValue(pPath, O) and (O.GetValue('is_writable') <> nil) then Result:= O.GetValue('is_writable').ToJSON;
end;

procedure TDLT4fs15PropAccessExtractTest.SetupFixture;  // dl:ok too-many-exit-points@3b9d -- REVIEWED 2026-12-09 DTEST4F: guard-clause exits of the fixture setup, each a distinct fatal precondition
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-propacc');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    Fx.Put('fixture\PropAccFix.pas', FixText);
    var Db: string:= TT4fDb.Guard(Fx.P('propacc.sqlite'));
    var Idx: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fx.P('fixture'), '--db', Db], Work);
    FRec.Add(IdIdx, Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);

    var PA: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var C: TFDConnection:= TFDConnection.Create(nil);
    try
      C.DriverName:= 'SQLite';
      C.Params.Values['Database']:= Db;
      C.LoginPrompt:= False;
      C.Open;
      for var Q: string in ['PropAccFix.TAccBase.RO', 'PropAccFix.TAccBase.RW', 'PropAccFix.TAccBase.WO', 'PropAccFix.TAccSub.RO', 'PropAccFix.TAccSubW.RO'] do
        PA.Add(Q, StoredAccess(C, Q));
      C.Close;
    finally
      C.Free;
    end;
    try
      FRec.Add(IdBaseRo, SameText(PA['PropAccFix.TAccBase.RO'], 'ro'), 'got=' + PA['PropAccFix.TAccBase.RO']);
      FRec.Add(IdBaseRw, SameText(PA['PropAccFix.TAccBase.RW'], 'rw'), 'got=' + PA['PropAccFix.TAccBase.RW']);
      FRec.Add(IdBaseWo, SameText(PA['PropAccFix.TAccBase.WO'], 'wo'), 'got=' + PA['PropAccFix.TAccBase.WO']);
      FRec.Add(IdSubNull, SameText(PA['PropAccFix.TAccSub.RO'], 'NULL'), 'got=' + PA['PropAccFix.TAccSub.RO']);
      FRec.Add(IdSubWRw, SameText(PA['PropAccFix.TAccSubW.RO'], 'rw'), 'got=' + PA['PropAccFix.TAccSubW.RO']);
    finally
      PA.Free;
    end;

    var RB: TTreeRun:= GetTree(Eng, Work, Db, 'PropAccFix.TAccBase');
    try
      FRec.Add(IdBaseExit, RB.Exit = 0, 'exit=' + IntToStr(RB.Exit));
      FRec.Add(IdBaseJson, RB.Tree <> nil, 'raw=' + RB.Raw);
      if RB.Tree <> nil then
      begin
        var B: TDictionary<string, TJSONObject>:= IndexByPath(RB.Tree);
        try
          FRec.Add(IdBaseRoW, WritableIs(B, 'RO', False), 'got=' + WritableText(B, 'RO'));
          FRec.Add(IdBaseRwW, WritableIs(B, 'RW', True), 'got=' + WritableText(B, 'RW'));
          FRec.Add(IdBaseWoW, WritableIs(B, 'WO', True), 'got=' + WritableText(B, 'WO'));
        finally
          B.Free;
        end;
      end;
    finally
      RB.Tree.Free;
    end;

    var RS: TTreeRun:= GetTree(Eng, Work, Db, 'PropAccFix.TAccSub');
    try
      FRec.Add(IdSubExit, RS.Exit = 0, 'exit=' + IntToStr(RS.Exit));
      if RS.Tree <> nil then
      begin
        var S: TDictionary<string, TJSONObject>:= IndexByPath(RS.Tree);
        try
          FRec.Add(IdSubW, WritableIs(S, 'RO', False), 'got=' + WritableText(S, 'RO'));  // dl:ok duplicate-code@e3ca -- REVIEWED 2026-12-09 DTEST4F: ported check kept check-for-check identical to its runner; the fixture-row asserts repeat by design
        finally
          S.Free;
        end;
      end;
    finally
      RS.Tree.Free;
    end;

    var RW: TTreeRun:= GetTree(Eng, Work, Db, 'PropAccFix.TAccSubW');
    try
      FRec.Add(IdSubWExit, RW.Exit = 0, 'exit=' + IntToStr(RW.Exit));
      if RW.Tree <> nil then
      begin
        var W: TDictionary<string, TJSONObject>:= IndexByPath(RW.Tree);
        try
          FRec.Add(IdSubWW, WritableIs(W, 'RO', True), 'got=' + WritableText(W, 'RO'));
        finally
          W.Free;
        end;
      end;
    finally
      RW.Tree.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15PropAccessExtractTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PropAccessExtractTest.T1S15PropAccessExtractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15PropAccessExtractCheck', [IdIdx, IdBaseRo, IdBaseRw, IdBaseWo, IdSubNull, IdSubWRw, IdBaseExit, IdBaseJson, IdBaseRoW, IdBaseRwW, IdBaseWoW, IdSubExit, IdSubW, IdSubWExit, IdSubWW]);
  TDUnitX.RegisterTestFixture(TDLT4fs15PropAccessExtractTest);

end.
