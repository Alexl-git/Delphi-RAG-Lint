unit DLT.T4e5.V1511ExtRefs;

/// <summary>Twin of run_v1511_EXT_refs.ps1: 1.51.1 lane EXT: the refs the extractor owes a rename (pointer base types, property-spec paths, generic constraints / headers, message directive, plus the 1.51.0 positive controls).</summary>
/// <remarks>20 runner checks -> 20 tests, 1:1 (one test per Check of the runner, ids in the runner's order). The fixtures tests\index\v1511-ext\*.pas are copied into scratch and indexed there (spawned engine, --library-db none); rows come from `sql --json --limit 0` mapped by column name; lines are located by text. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_EXT_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5V1511ExtRefsTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1511ExtRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4e5.Common;

const
  KEYS: array[0..19] of string = (
  'T1',
  'T2',
  'S1',
  'S2',
  'S3',
  'S4',
  'S5',
  'G1',
  'G2',
  'G3',
  'G4',
  'D1',
  'H1',
  'H2',
  'H3',
  'H4',
  'H5',
  'H6',
  'H7',
  'H8');
  CHECKS: array[0..19] of string = (
  'T1 pointer base type emits a bound type_use',
  'T2 forward and inline pointer base types emit bound type_use refs',
  'S1 dotted specifier roots are property-spec refs bound to the field',
  'S2 dotted specifier members are bound',
  'S3 a three-part specifier path binds every member',
  'S4 indexed specifier root is a bound property-spec ref',
  'S5 one ref per specifier token and kind',
  'G1 generic constraint emits a bound type_use',
  'G2 generic implementation header emits its class qualifier',
  'G3 generic owner of a nested type emits owner and argument',
  'G4 type parameters emit no ref where they are declared',
  'D1 message directive constant emits a bound read',
  'H1 a member of a call result is bound and names its receiver ref',
  'H2 inherited X is bound to the ancestor member',
  'H3 for-in writes the loop variable and reads the collection',
  'H4 bare specifiers are bound property-spec refs',
  'H5 record-constant field names are bound record-field refs',
  'H6 a member of a subscripted receiver is bound through the element type',
  'H7 B01 a hard-cast receiver gives the static type and the receiver ref',
  'H8 no parse error in any fixture');

type
  /// <summary>The refs of one indexed fixture folder, queried by file / line text / name / kind.</summary>
  TExtQ = class
  strict private
    FDir: string;
    FRows: TTwinRows;
  public
    constructor Create(const pDir: string; const pRows: TTwinRows);
    function Line(const pFile, pText: string): Integer;
    function Refs(const pFile, pLineText, pName: string; const pKind: string = ''): TArray<Integer>;
    function Bound(const pIdx: TArray<Integer>; pCount: Integer; const pTarget: string): Boolean;
    function Show(const pIdx: TArray<Integer>): string;
    function OnLines(const pFile: string; const pTexts: array of string; const pName: string): TArray<Integer>;
    function Dups(const pFile: string; const pTexts: array of string): Integer;
    function C(pRow: Integer; const pCol: string): string;
  end;

constructor TExtQ.Create(const pDir: string; const pRows: TTwinRows);
begin
  inherited Create;
  FDir:= pDir;
  FRows:= pRows;
end;

function TExtQ.C(pRow: Integer; const pCol: string): string;
begin
  Result:= FRows.Cell(pRow, pCol);
end;

function TExtQ.Line(const pFile, pText: string): Integer;
begin
  Result:= TT3.LineOfText(System.IOUtils.TFile.ReadAllText(System.IOUtils.TPath.Combine(FDir, pFile)), pText);
end;

function TExtQ.Refs(const pFile, pLineText, pName, pKind: string): TArray<Integer>;
begin
  Result:= nil;
  var Ln: string:= IntToStr(Line(pFile, pLineText));
  for var K: Integer:= 0 to FRows.Count - 1 do
    if EndsText('\' + pFile, C(K, 'path')) and (C(K, 'line') = Ln) and SameText(C(K, 'name'), pName) and ((pKind = '') or SameText(C(K, 'kind'), pKind)) then
      Result:= Result + [K];
end;

function TExtQ.Bound(const pIdx: TArray<Integer>; pCount: Integer; const pTarget: string): Boolean;
begin
  Result:= Length(pIdx) = pCount;
  for var K: Integer in pIdx do
    if not SameText(C(K, 'target'), pTarget) then
      Result:= False;
end;

function TExtQ.Show(const pIdx: TArray<Integer>): string;
begin
  Result:= '';
  for var K: Integer in pIdx do
    Result:= Result + (if Result = '' then '' else ' | ') + C(K, 'kind') + '@' + C(K, 'line') + ':' + C(K, 'col') + '->' + C(K, 'target');
end;

function TExtQ.OnLines(const pFile: string; const pTexts: array of string; const pName: string): TArray<Integer>;
begin
  Result:= nil;
  var Lns: TArray<string>:= nil;
  for var T: string in pTexts do
    Lns:= Lns + [IntToStr(Line(pFile, T))];
  for var K: Integer in FRows.Idx(['name', pName]) do
    if EndsText(pFile, C(K, 'path')) and TT5.Has(Lns, C(K, 'line')) then
      Result:= Result + [K];
end;

function TExtQ.Dups(const pFile: string; const pTexts: array of string): Integer;
begin
  Result:= 0;
  var Lns: TArray<string>:= nil;
  for var T: string in pTexts do
    Lns:= Lns + [IntToStr(Line(pFile, T))];
  var Seen: TArray<string>:= nil;
  var Dup: TArray<string>:= nil;
  for var K: Integer:= 0 to FRows.Count - 1 do
    if EndsText('\' + pFile, C(K, 'path')) and TT5.Has(Lns, C(K, 'line')) then
    begin
      var Key: string:= C(K, 'line') + ',' + C(K, 'col') + ',' + C(K, 'kind');
      if TT5.Has(Seen, Key) then
      begin
        if not TT5.Has(Dup, Key) then
          Dup:= Dup + [Key];
      end
      else
        Seen:= Seen + [Key];
    end;
  Result:= Length(Dup);
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5V1511ExtRefsTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5V1511ExtRefsTest.SetupFixture;  // dl:ok cyclomatic-complexity@0db5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5extrefs');
  try
    Fx.CopyFixture('tests\index\v1511-ext', 'fx');
    var Dir: string:= Fx.P('fx');
    var Db: string:= Fx.P('fx.sqlite');
    var Log: string:= TT5.Both(Fx, ['index', Dir, '--db', Db, '--library-db', 'none']);
    var Q: TExtQ:= TExtQ.Create(Dir, TT5.Sql(Fx, Db,
      'select f.path path, r.id id, r.start_line line, r.start_col col, r.kind kind, r.name_text name, ' +
      's.qualified_name target, r.receiver_text rcv, r.receiver_type_text rcvtype, ' +
      '(select receiver_ref_id from ref_receivers x where x.ref_id = r.id) rcvref, ' +
      '(select via from ref_types t where t.ref_id = r.id) via ' +
      'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id'));
    try
      var R, R1, R2, R3, M1, M2, C: TArray<Integer>;
      R:= Q.Refs('uExtShapes.pas', 'PExtBox = ^TExtBox;', 'TExtBox', 'type_use');
      Chk('T1', Q.Bound(R, 1, 'uExtShapes.TExtBox'), Q.Show(R));
      R1:= Q.Refs('uExtShapes.pas', 'PExtLate = ^TExtLate;', 'TExtLate', 'type_use');
      R2:= Q.Refs('uExtShapes.pas', 'Mark: ^TExtPoint;', 'TExtPoint', 'type_use');
      Chk('T2', Q.Bound(R1, 1, 'uExtShapes.TExtLate') and Q.Bound(R2, 1, 'uExtShapes.TExtPoint'), Q.Show(R1) + ' / ' + Q.Show(R2));
      R:= Q.Refs('uExtShapes.pas', 'property BoxTitle: string read FBox.Title write FBox.Title;', 'FBox');
      var NonSpec: Integer:= 0;
      for var K: Integer in R do
        if not SameText(Q.C(K, 'kind'), 'property-spec') then
          Inc(NonSpec);
      Chk('S1', Q.Bound(R, 2, 'uExtShapes.TExtHolder.FBox') and (NonSpec = 0), Q.Show(R));
      R:= Q.Refs('uExtShapes.pas', 'property BoxTitle: string read FBox.Title write FBox.Title;', 'Title');
      Chk('S2', Q.Bound(R, 2, 'uExtShapes.TExtBox.Title'), Q.Show(R));
      R1:= Q.Refs('uExtShapes.pas', 'property OriginX: Integer read FBox.Origin.PosX;', 'Origin');
      R2:= Q.Refs('uExtShapes.pas', 'property OriginX: Integer read FBox.Origin.PosX;', 'PosX');
      Chk('S3', Q.Bound(R1, 1, 'uExtShapes.TExtBox.Origin') and Q.Bound(R2, 1, 'uExtShapes.TExtPoint.PosX'), Q.Show(R1) + ' / ' + Q.Show(R2));
      R:= Q.Refs('uExtShapes.pas', 'property FirstTitle: string read FPair[0].Title;', 'FPair');
      Chk('S4', Q.Bound(R, 1, 'uExtShapes.TExtHolder.FPair') and (Length(R) = 1) and SameText(Q.C(R[0], 'kind'), 'property-spec'), Q.Show(R));
      Chk('S5', Q.Dups('uExtShapes.pas', ['property BoxTitle: string read FBox.Title write FBox.Title;', 'property OriginX: Integer read FBox.Origin.PosX;', 'property FirstTitle: string read FPair[0].Title;']) = 0);
      R:= Q.Refs('uExtDecls.pas', 'TExtBoxG<T: TExtItem> = class', 'TExtItem', 'type_use');
      Chk('G1', Q.Bound(R, 1, 'uExtDefs.TExtItem'), Q.Show(R));
      R1:= Q.Refs('uExtDecls.pas', 'function TExtBoxG<T>.GetAt(const pIdx: Integer): Integer;', 'TExtBoxG', 'type_use');
      R2:= Q.Refs('uExtDecls.pas', 'procedure TExtBoxG<T>.Fill<K>(const pKey: K);', 'TExtBoxG', 'type_use');
      R3:= Q.Refs('uExtDecls.pas', 'procedure TExtLeaf.OldRun;', 'TExtLeaf', 'type_use');
      Chk('G2', Q.Bound(R1, 1, 'uExtDecls.TExtBoxG') and Q.Bound(R2, 1, 'uExtDecls.TExtBoxG') and Q.Bound(R3, 1, 'uExtDecls.TExtLeaf'), Q.Show(R1) + ' / ' + Q.Show(R2) + ' / ' + Q.Show(R3));
      R1:= Q.Refs('uExtDecls.pas', 'lInner: TExtBoxG<TExtLeaf>.TInnerG;', 'TExtBoxG', 'type_use');
      R2:= Q.Refs('uExtDecls.pas', 'lInner: TExtBoxG<TExtLeaf>.TInnerG;', 'TExtLeaf', 'type_use');
      R3:= Q.Refs('uExtDecls.pas', 'lInner: TExtBoxG<TExtLeaf>.TInnerG;', 'TInnerG', 'type_use');
      Chk('G3', Q.Bound(R1, 1, 'uExtDecls.TExtBoxG') and Q.Bound(R2, 1, 'uExtDecls.TExtLeaf') and (Length(R3) = 1), Q.Show(R1) + ' / ' + Q.Show(R2) + ' / ' + Q.Show(R3));
      var Decl: TArray<string>:= ['TExtBoxG<T: TExtItem> = class', 'function TExtBoxG<T>.GetAt(const pIdx: Integer): Integer;', 'procedure Fill<K: TExtOther>(const pKey: K);', 'procedure TExtBoxG<T>.Fill<K>(const pKey: K);'];
      var Tp: TArray<Integer>:= Q.OnLines('uExtDecls.pas', Decl, 'T');
      var Kp: TArray<Integer>:= Q.OnLines('uExtDecls.pas', Decl, 'K');
      var KUse: Integer:= 0;
      for var K: Integer in Kp do
        if SameText(Q.C(K, 'kind'), 'type_use') then
          Inc(KUse);
      Chk('G4', (Length(Tp) = 0) and (KUse = 2) and (Length(Kp) = 2), Q.Show(Tp) + ' / ' + Q.Show(Kp));
      R:= Q.Refs('uExtDecls.pas', 'procedure WMProbe(var pMsg: TExtMsg); message WM_EXT_PROBE;', 'WM_EXT_PROBE', 'read');
      Chk('D1', Q.Bound(R, 1, 'uExtDecls.WM_EXT_PROBE'), Q.Show(R));
      R1:= Q.Refs('uExtProbe.pas', 'Result := MakeItem().Count;', 'Count');
      M1:= Q.Refs('uExtProbe.pas', 'Result := MakeItem().Count;', 'MakeItem');
      R2:= Q.Refs('uExtProbe.pas', 'Result := Result + MakeItem.Count;', 'Count');
      M2:= Q.Refs('uExtProbe.pas', 'Result := Result + MakeItem.Count;', 'MakeItem');
      Chk('H1', Q.Bound(R1, 1, 'uExtDefs.TExtItem.Count') and Q.Bound(R2, 1, 'uExtDefs.TExtItem.Count') and (Length(M1) = 1) and (Length(M2) = 1) and  // dl:ok boolean-expression-complexity@7233 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (Q.C(R1[0], 'rcvref') = Q.C(M1[0], 'id')) and (Q.C(R2[0], 'rcvref') = Q.C(M2[0], 'id')), Q.Show(R1) + ' / ' + Q.Show(R2));
      R1:= Q.Refs('uExtProbe.pas', '  inherited Run;', 'Run', 'call');
      R2:= Q.Refs('uExtProbe.pas', 'Result := inherited Calc(pA) + 1;', 'Calc', 'call');
      R3:= Q.Refs('uExtShapes.pas', 'inherited Count := 2;', 'Count', 'member-access');
      Chk('H2', Q.Bound(R1, 1, 'uExtDefs.TExtItem.Run') and Q.Bound(R2, 1, 'uExtDefs.TExtItem.Calc') and Q.Bound(R3, 1, 'uExtDefs.TExtItem.Count'), Q.Show(R1) + ' / ' + Q.Show(R2) + ' / ' + Q.Show(R3));
      R1:= Q.Refs('uExtProbe.pas', 'for lItem in FItems do', 'lItem', 'write');
      R2:= Q.Refs('uExtProbe.pas', 'for lItem in FItems do', 'FItems', 'read');
      Chk('H3', Q.Bound(R1, 1, 'uExtProbe.TExtChild.ProbeForIn.lItem') and Q.Bound(R2, 1, 'uExtProbe.TExtChild.FItems'), Q.Show(R1) + ' / ' + Q.Show(R2));
      R1:= Q.Refs('uExtProbe.pas', 'property Shown: Integer read GetShown;', 'GetShown', 'property-spec');
      R2:= Q.Refs('uExtProbe.pas', 'property Mirror: Integer read FCount2 write FCount2;', 'FCount2', 'property-spec');
      Chk('H4', Q.Bound(R1, 1, 'uExtProbe.TExtChild.GetShown') and Q.Bound(R2, 2, 'uExtProbe.TExtChild.FCount2'), Q.Show(R1) + ' / ' + Q.Show(R2));
      R1:= Q.Refs('uExtProbe.pas', 'cExtRec: TExtRec = (Alpha: 1; Beta: ''b'');', 'Alpha', 'record-field');
      R2:= Q.Refs('uExtShapes.pas', 'cExtBox: TExtBox = (Origin: (PosX: 1; PosY: 2); Title: ''t'');', 'PosX', 'record-field');
      Chk('H5', Q.Bound(R1, 1, 'uExtDefs.TExtRec.Alpha') and Q.Bound(R2, 1, 'uExtShapes.TExtPoint.PosX'), Q.Show(R1) + ' / ' + Q.Show(R2));
      R:= Q.Refs('uExtProbe.pas', 'Result := FItems[pIdx].Text;', 'Text');
      Chk('H6', Q.Bound(R, 1, 'uExtDefs.TExtItem.Text') and (Length(R) = 1) and (Q.C(R[0], 'rcvtype') = 'TExtItem'), Q.Show(R));
      R:= Q.Refs('uExtProbe.pas', 'Result := TExtOther(FObjs[pIdx]).Text;', 'Text');
      C:= Q.Refs('uExtProbe.pas', 'Result := TExtOther(FObjs[pIdx]).Text;', 'TExtOther');
      Chk('H7', Q.Bound(R, 1, 'uExtDefs.TExtOther.Text') and (Length(R) = 1) and (Length(C) = 1) and (Q.C(R[0], 'rcvtype') = 'TExtOther') and  // dl:ok boolean-expression-complexity@9a85 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (Q.C(R[0], 'rcvref') = Q.C(C[0], 'id')) and (Q.C(C[0], 'via') = 'cast'), Q.Show(R));
      var Diag: string:= '';
      for var L: string in Log.Replace(#13, '').Split([#10]) do
        if C4Rx(L, 'parse error|[1-9]\d* errors') then
          Diag:= Diag + L + ' | ';
      Chk('H8', Diag = '', Diag);
    finally
      Q.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5V1511ExtRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5V1511ExtRefsTest.T1V1511ExtRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1V1511ExtRefsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5V1511ExtRefsTest);

end.
