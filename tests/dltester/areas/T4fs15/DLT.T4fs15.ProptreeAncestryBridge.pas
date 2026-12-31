unit DLT.T4fs15.ProptreeAncestryBridge;

/// <summary>Twin of run_proptree_ancestry_bridge.ps1: the ancestry-bridge of an index run and of proptree. A bare inherited redeclaration (`property Align;`) behind
/// a TYPE ALIAS ancestor resolves to the real type (TAlign, never the FMX decoy TAlignLayout, never 'unknown'), the index run stores it on the
/// row, on the ancestor and descendant bare rows without overwriting an explicit type, and a query changes nothing: 2.16, proptree leaves the DB
/// file byte-identical with and without `--no-write-back` (with a positive control that the hash sees one changed type), and an ambiguous
/// ancestor name across the Vcl / FMX dotted-prefix frameworks resolves into each unit's OWN framework in both directions.</summary>
/// <remarks>Twin of run_proptree_ancestry_bridge.ps1. 26 checks with the runner's own conditions (compares case-insensitive as -eq / -like; the
/// "has property" and "Kind" else arms are one id each, true when the property is found). The seven fixture units are the runner's here-strings in
/// tests\dltester\areas\T4fs15\fixtures (ptb_*.fix). The pristine memo-clear UPDATE runs through the engine's sqlite3.dll on a scratch copy; the changed
/// row count is the matching row count read just before it. File hashes are SHA-256 of the scratch copies. Not thread-safe. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_ancestry_bridge.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ProptreeAncestryBridgeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check label of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ProptreeBridgeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common,
  DLT.TwinKit;

const
  ID_INDEX = 'index exits 0';
  ID_CLEARED = 'pristine copy: the prop-types memos were cleared (the probe has rows to write)';
  ID_HAS_ALIGN = 'CxKit.TcxButton has property ''Align''';
  ID_ALIGN_OK = 'Align type resolves to ''TAlign'' (bridged across the alias break)';
  ID_ALIGN_DECOY = 'Align is NOT the FMX decoy ''TAlignLayout'' (scope disambiguation)';
  ID_ALIGN_UNK = 'Align is NOT ''unknown''';
  ID_MEMO = 'queried TcxButton.Align memoized '': TAlign''';
  ID_INTER = 'intermediate TcxCustomButton.Align propagated';
  ID_DESC = 'descendant TcxSpeedButton.Align propagated';
  ID_SAFE = 'SAFETY: TcxTypedButton.Align NOT overwritten';
  ID_IDEM = 'idempotent: TcxSpeedButton.Align unchanged on re-query';
  ID_NWB_TYPE = '--no-write-back still resolves Align=TAlign';
  ID_NWB_HASH = '--no-write-back leaves the DB byte-identical (SHA-256 unchanged)';
  ID_FLAGLESS = '2.16: the same query WITHOUT the flag leaves the DB byte-identical, too';
  ID_CTL = 'POSITIVE CONTROL: the hash of a DB whose types were cleared differs (probe is not blind)';
  ID_PANEL_ROW = 'fixture sanity: TPanel''s ancestor row exists in type_ancestors';
  ID_PANEL_VCL = 'Vcl.ExtCtrls.TPanel''s ambiguous ''TCustomControl'' resolves into Vcl.WinControls, not FMX.WinControls (criteria 3+5)';
  ID_PANEL_NOFMX = 'Vcl.ExtCtrls.TPanel''s ambiguous ''TCustomControl'' NEVER resolves into the FMX decoy (criterion 5)';
  ID_LAYOUT_ROW = 'fixture sanity: TLayout''s ancestor row exists in type_ancestors';
  ID_LAYOUT_FMX = 'FMX.Layouts.TLayout''s ambiguous ''TCustomControl'' resolves into FMX.WinControls, not Vcl.WinControls (criterion 5, reverse direction)';
  ID_LAYOUT_NOVCL = 'FMX.Layouts.TLayout''s ambiguous ''TCustomControl'' NEVER resolves into the Vcl decoy (criterion 5, reverse direction)';
  ID_PANEL_CLASS = 'fixture sanity: Vcl.ExtCtrls.TPanel resolves as a class (root_type=''TPanel'')';
  ID_PANEL_NOTDECOY = 'Vcl.ExtCtrls.TPanel.Kind is NOT the FMX decoy type ''TFmxKind'' (criterion 5)';
  ID_PANEL_KIND = 'Vcl.ExtCtrls.TPanel.Kind resolves to VCL''s ''TWinKind'' (criterion 3: framework-prefix scope rule)';
  ID_LAYOUT_CLASS = 'fixture sanity: FMX.Layouts.TLayout resolves as a class (root_type=''TLayout'')';
  ID_LAYOUT_NOTDECOY = 'FMX.Layouts.TLayout.Kind is NOT the Vcl decoy type ''TWinKind'' (criterion 5, reverse direction)';
  ID_LAYOUT_KIND = 'FMX.Layouts.TLayout.Kind resolves to FMX''s ''TFmxKind'' (criterion 3, reverse direction)';
  FixtureUnits: array[0..6] of string = ('VclKit', 'FmxKit', 'CxKit', 'Vcl.WinControls', 'FMX.WinControls', 'Vcl.ExtCtrls', 'FMX.Layouts');

function FixText(const pUnit: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\T4fs15\fixtures\ptb_' + pUnit + '.fix'), TEncoding.ASCII);
end;

function Q(const pText: string): string;
begin
  Result:= pText.Replace('''', '''''');
end;

/// The runner's Get-Tree / Get-TreeArgs: proptree JSON of a class (nil for blank output; invalid JSON raises, as ConvertFrom-Json under Stop).
function Tree(pFx: TC4Fx; const pDb, pQName: string; const pExtra: array of string): TJSONObject;
begin
  var A: TArray<string>:= ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb];
  for var E: string in pExtra do
    A:= A + [E];
  var Raw: string:= TT3.Go(pFx, A).StdOut;
  Result:= nil;
  if Raw.Trim = '' then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
  if V is TJSONObject then Exit(TJSONObject(V));
  V.Free;
  raise EJSONException.Create('proptree JSON did not parse: ' + Raw);
end;

/// The first property object whose path is pPath (case-insensitive), or nil.
function Prop(pTree: TJSONObject; const pPath: string): TJSONObject;
begin
  Result:= nil;
  if pTree = nil then Exit;
  var Arr: TJSONValue:= pTree.GetValue('properties');
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
      if (E is TJSONObject) and SameText(E.GetValue<string>('path', ''), pPath) then Exit(TJSONObject(E));
end;

function PropType(pProp: TJSONObject): string;
begin
  Result:= if pProp = nil then '' else pProp.GetValue<string>('type', '');
end;

function Sig(const pDb, pClass: string): string;
begin
  Result:= TS8Sql.Scalar(pDb, 'SELECT signature FROM symbols WHERE name=''Align'' AND kind=''property'' AND parent_id IN (SELECT id FROM symbols WHERE name=''' +
    Q(pClass) + ''' AND kind=''class'')');
end;

/// The runner's Get-AncestorEdge: "kind|symbol id|path" of the first ancestor row, or NOROW.
function Edge(pFx: TC4Fx; const pDb, pClass, pAnc: string): string;
begin
  var Qry: string:= 'SELECT ta.ancestor_kind, ta.ancestor_symbol_id, f.path FROM type_ancestors ta ' +
    'JOIN symbols s ON s.id = ta.symbol_id AND s.kind=''class'' AND s.name=''' + Q(pClass) + ''' ' +
    'LEFT JOIN files f ON f.id = ta.ancestor_file_id ' +
    'WHERE ta.ancestor_name=''' + Q(pAnc) + ''' ORDER BY ta.ordinal LIMIT 1';
  var Rows: TTwinRows:= TTwinKit.Sql(pFx, pDb, Qry);
  if Rows.Count = 0 then Exit('NOROW');
  var Sid: string:= (if Rows.Rows[0][1] = '' then 'NULL' else Rows.Rows[0][1]);
  var P: string:= (if Rows.Rows[0][2] = '' then 'NULL' else Rows.Rows[0][2]);
  Result:= Rows.Rows[0][0] + '|' + Sid + '|' + P;
end;

function EndsWithCI(const pText, pSuffix: string): Boolean;
begin
  Result:= EndsText(pSuffix, pText);
end;

function Head(const pHash: string): string;
begin
  Result:= pHash.Substring(0, 16);  // dl:ok magic-literal@15d2 -- REVIEWED 2026-12-09 DTEST4F: the runner's own 16-char hash abbreviation in its detail text
end;

procedure TDLT4fs15ProptreeAncestryBridgeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-ptb');
  try
    var Work: string:= Fx.P('fixture');
    TDirectory.CreateDirectory(Work);
    for var U: string in FixtureUnits do
      TFile.WriteAllText(TPath.Combine(Work, U + '.pas'), FixText(U), TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('bridge.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Work, '--db', Db]);
    FRec.Add(ID_INDEX, Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);

    var Pristine: string:= TT4fDb.Guard(Fx.P('bridge_pristine.sqlite'));
    TFile.Copy(Db, Pristine, True);
    const ClearWhere = 'FROM symbols WHERE kind=''property'' AND COALESCE(prop_access,'''')='''' AND signature LIKE '':%''';
    var Cleared: Integer:= StrToIntDef(TS8Sql.Scalar(Pristine, 'SELECT count(*) ' + ClearWhere), 0);
    Assert.AreEqual(0, TS8Sql.Exec(Pristine, 'UPDATE symbols SET signature='''' WHERE kind=''property'' AND COALESCE(prop_access,'''')='''' AND signature LIKE '':%'''),
      'FATAL: the memo-clear UPDATE of the scratch copy failed');
    FRec.Add(ID_CLEARED, Cleared > 0, 'cleared=' + IntToStr(Cleared));

    // 1. read-only resolution
    var T1: TJSONObject:= Tree(Fx, Db, 'CxKit.TcxButton', []);
    try
      var Align: TJSONObject:= Prop(T1, 'Align');
      FRec.Add(ID_HAS_ALIGN, Align <> nil);
      if Align <> nil then
      begin
        FRec.Add(ID_ALIGN_OK, SameText(PropType(Align), 'TAlign'), 'type=' + PropType(Align));
        FRec.Add(ID_ALIGN_DECOY, not SameText(PropType(Align), 'TAlignLayout'), 'type=' + PropType(Align));
        FRec.Add(ID_ALIGN_UNK, not SameText(PropType(Align), 'unknown'), 'type=' + PropType(Align));
      end;
    finally
      T1.Free;
    end;

    // 2. the index run stored the types
    var Dbw: string:= TT4fDb.Guard(Fx.P('bridge_wb.sqlite'));
    TFile.Copy(Db, Dbw, True);
    Tree(Fx, Dbw, 'CxKit.TcxButton', []).Free;
    FRec.Add(ID_MEMO, SameText(Sig(Dbw, 'TcxButton'), ': TAlign'));
    FRec.Add(ID_INTER, SameText(Sig(Dbw, 'TcxCustomButton'), ': TAlign'));
    FRec.Add(ID_DESC, SameText(Sig(Dbw, 'TcxSpeedButton'), ': TAlign'));
    FRec.Add(ID_SAFE, SameText(Sig(Dbw, 'TcxTypedButton'), 'TMyAlign'));
    var SigBefore: string:= Sig(Dbw, 'TcxSpeedButton');
    Tree(Fx, Dbw, 'CxKit.TcxButton', []).Free;
    FRec.Add(ID_IDEM, SameText(Sig(Dbw, 'TcxSpeedButton'), SigBefore));

    // 2b. --no-write-back must not mutate the DB
    var Nwb: string:= TT4fDb.Guard(Fx.P('bridge_nowriteback.sqlite'));
    TFile.Copy(Pristine, Nwb, True);
    var HNwbBefore: string:= TTwinKit.HashOf(Nwb);
    var TreeRo: TJSONObject:= Tree(Fx, Nwb, 'CxKit.TcxButton', ['--no-write-back']);
    var HNwbAfter: string:= TTwinKit.HashOf(Nwb);
    try
      var AlignRo: TJSONObject:= Prop(TreeRo, 'Align');
      FRec.Add(ID_NWB_TYPE, (AlignRo <> nil) and SameText(PropType(AlignRo), 'TAlign'), 'type=' + PropType(AlignRo));
    finally
      TreeRo.Free;
    end;
    FRec.Add(ID_NWB_HASH, SameText(HNwbBefore, HNwbAfter), 'before=' + Head(HNwbBefore) + ' after=' + Head(HNwbAfter));
    var Ctl: string:= TT4fDb.Guard(Fx.P('bridge_writeback_control.sqlite'));
    TFile.Copy(Pristine, Ctl, True);
    var HCtlBefore: string:= TTwinKit.HashOf(Ctl);
    Tree(Fx, Ctl, 'CxKit.TcxButton', []).Free;
    var HCtlAfter: string:= TTwinKit.HashOf(Ctl);
    FRec.Add(ID_FLAGLESS, SameText(HCtlBefore, HCtlAfter), 'before=' + Head(HCtlBefore) + ' after=' + Head(HCtlAfter));
    FRec.Add(ID_CTL, not SameText(HCtlBefore, TTwinKit.HashOf(Db)), 'both=' + Head(HCtlBefore));

    // 3. ambiguous ancestor across frameworks
    var EdgeVcl: string:= Edge(Fx, Db, 'TPanel', 'TCustomControl');
    FRec.Add(ID_PANEL_ROW, EdgeVcl <> 'NOROW', 'edge=' + EdgeVcl);
    FRec.Add(ID_PANEL_VCL, EndsWithCI(EdgeVcl, 'Vcl.WinControls.pas'), 'edge=' + EdgeVcl);
    FRec.Add(ID_PANEL_NOFMX, not EndsWithCI(EdgeVcl, 'FMX.WinControls.pas'), 'edge=' + EdgeVcl);
    var EdgeFmx: string:= Edge(Fx, Db, 'TLayout', 'TCustomControl');
    FRec.Add(ID_LAYOUT_ROW, EdgeFmx <> 'NOROW', 'edge=' + EdgeFmx);
    FRec.Add(ID_LAYOUT_FMX, EndsWithCI(EdgeFmx, 'FMX.WinControls.pas'), 'edge=' + EdgeFmx);
    FRec.Add(ID_LAYOUT_NOVCL, not EndsWithCI(EdgeFmx, 'Vcl.WinControls.pas'), 'edge=' + EdgeFmx);

    var TreePanel: TJSONObject:= Tree(Fx, Db, 'Vcl.ExtCtrls.TPanel', []);
    try
      var RootP: string:= (if TreePanel = nil then '' else TreePanel.GetValue<string>('root_type', ''));
      FRec.Add(ID_PANEL_CLASS, SameText(RootP, 'TPanel'), 'root_type=' + RootP);
      var KindPanel: TJSONObject:= Prop(TreePanel, 'Kind');
      if KindPanel <> nil then
      begin
        FRec.Add(ID_PANEL_NOTDECOY, not SameText(PropType(KindPanel), 'TFmxKind'), 'type=' + PropType(KindPanel));
        FRec.Add(ID_PANEL_KIND, SameText(PropType(KindPanel), 'TWinKind'), 'type=' + PropType(KindPanel));
      end
      else
        FRec.Add(ID_PANEL_KIND, False, 'Kind is ABSENT from the tree');
    finally
      TreePanel.Free;
    end;
    var TreeLayout: TJSONObject:= Tree(Fx, Db, 'FMX.Layouts.TLayout', []);  // dl:ok duplicate-code@cd77 -- REVIEWED 2026-12-09 DTEST4F: ported check kept check-for-check identical to its runner; repeated phase asserts by design
    try
      var RootL: string:= (if TreeLayout = nil then '' else TreeLayout.GetValue<string>('root_type', ''));
      FRec.Add(ID_LAYOUT_CLASS, SameText(RootL, 'TLayout'), 'root_type=' + RootL);
      var KindLayout: TJSONObject:= Prop(TreeLayout, 'Kind');
      if KindLayout <> nil then
      begin
        FRec.Add(ID_LAYOUT_NOTDECOY, not SameText(PropType(KindLayout), 'TWinKind'), 'type=' + PropType(KindLayout));
        FRec.Add(ID_LAYOUT_KIND, SameText(PropType(KindLayout), 'TFmxKind'), 'type=' + PropType(KindLayout));
      end
      else
        FRec.Add(ID_LAYOUT_KIND, False, 'Kind is ABSENT from the tree');
    finally
      TreeLayout.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15ProptreeAncestryBridgeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ProptreeAncestryBridgeTest.T1S15ProptreeBridgeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ProptreeBridgeCheck', [ID_INDEX, ID_CLEARED, ID_HAS_ALIGN, ID_ALIGN_OK, ID_ALIGN_DECOY, ID_ALIGN_UNK, ID_MEMO, ID_INTER, ID_DESC, ID_SAFE,
    ID_IDEM, ID_NWB_TYPE, ID_NWB_HASH, ID_FLAGLESS, ID_CTL, ID_PANEL_ROW, ID_PANEL_VCL, ID_PANEL_NOFMX, ID_LAYOUT_ROW, ID_LAYOUT_FMX, ID_LAYOUT_NOVCL, ID_PANEL_CLASS,
    ID_PANEL_NOTDECOY, ID_PANEL_KIND, ID_LAYOUT_CLASS, ID_LAYOUT_NOTDECOY, ID_LAYOUT_KIND]);
  TDUnitX.RegisterTestFixture(TDLT4fs15ProptreeAncestryBridgeTest);

end.
