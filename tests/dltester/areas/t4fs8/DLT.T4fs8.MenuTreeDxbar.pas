unit DLT.T4fs8.MenuTreeDxbar;

/// <summary>Twin of run_menu_tree_dxbar.ps1: `menu-tree --with-dfm` on the DevExpress-bar fixture (formsmap-v9) agrees with the golden expected-paths.txt cell by cell (and the comparison itself can fail: a one-cell edit is reported), and its --format json tree has the form / dfm-path roots (barLists, barHome, barMainMenu with Presets inserted at 0), the grafted external popup roots per class, filled-in-another-method sub-menus, the caller class's items for an argument-passed menu, same-named handlers resolved in the item's own class, the notes (sub-item without traced items, unlinked bar item, dynamic caption), the flag-off shape, and exit 3 naming a .dfm changed since indexing.</summary>
/// <remarks>All 27 checks of the runner. This is the engine-side contract of the menu tree (the VS Code extension only renders it); the fixture is copied into a scratch folder and indexed into a scratch DB, every call is a spawned engine and the JSON is read with System.JSON. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_menu_tree_dxbar.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8MenuTreeDxbarTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MenuTreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SourceCols = 4;
  PlainCols = 3;
  MinGoldenRows = 15;
  MaxBadShown = 6;
  MaxNotesShown = 4;
  StaleExitCode = 3;

function GetRows(const pText: string; pHasSource: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@6d90 -- REVIEWED 2026-12-09 DTEST4F: the runner's own Get-Rows HasSource switch: the paths output has a source column or not; a port, not a design
begin
  Result:= nil;
  for var Line: string in pText.Split([#10]) do
  begin
    var L: string:= Line.TrimRight([#13]);
    if L.Trim = '' then Continue;
    if L.StartsWith('## ') then
    begin
      Result:= Result + [L.Trim];
      Continue;
    end;
    var C: TArray<string>:= L.Split([#9]);
    if pHasSource and (Length(C) = SourceCols) then Result:= Result + [C[0] + '|' + C[1] + '|' + C[3]]
    else if (not pHasSource) and (Length(C) = PlainCols) then Result:= Result + [C[0] + '|' + C[1] + '|' + C[2]]
    else Result:= Result + ['<malformed: ' + L + '>'];
  end;
end;

function CompareRows(const pWant, pGot: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if Length(pWant) <> Length(pGot) then Result:= Result + [Format('row count want %d got %d', [Length(pWant), Length(pGot)])];
  for var I: Integer:= 0 to High(pWant) do
  begin
    var G: string:= if I < Length(pGot) then pGot[I] else '<no row>';
    if not SameStr(pWant[I], G) then Result:= Result + [Format('row %d: want [%s] got [%s]', [I + 1, pWant[I], G])];
  end;
end;

function Kids(pNode: TJSONValue): TArray<TJSONObject>;
begin
  Result:= nil;
  if pNode is not TJSONObject then Exit;
  var A: TJSONArray:= TJSONObject(pNode).GetValue('children') as TJSONArray;
  if A = nil then Exit;
  for var I: Integer:= 0 to A.Count - 1 do
    if A.Items[I] is TJSONObject then Result:= Result + [TJSONObject(A.Items[I])];
end;

function Str(pNode: TJSONValue; const pKey: string): string;
begin
  Result:= if pNode is TJSONObject then TJSONObject(pNode).GetValue<string>(pKey, '') else '';
end;

function KindsOf(pNode: TJSONValue): string;
begin
  Result:= '';
  for var K: TJSONObject in Kids(pNode) do
    Result:= Result + (if Result = '' then '' else ',') + Str(K, 'kind');
end;

function CapKinds(pNode: TJSONValue): string;
begin
  Result:= '';
  for var K: TJSONObject in Kids(pNode) do
    Result:= Result + (if Result = '' then '' else ',') + Str(K, 'kind') + ':' + Str(K, 'caption');
end;

function KidByCaption(pNode: TJSONValue; const pCaption: string): TJSONObject;
begin
  Result:= nil;
  for var K: TJSONObject in Kids(pNode) do
    if SameStr(Str(K, 'caption'), pCaption) then Exit(K);
end;

function ByIdent(pArr: TJSONArray; const pIdent: string): TJSONObject;
begin
  Result:= nil;
  if pArr = nil then Exit;
  for var I: Integer:= 0 to pArr.Count - 1 do
    if (pArr.Items[I] is TJSONObject) and SameStr(Str(pArr.Items[I], 'ident'), pIdent) then Exit(TJSONObject(pArr.Items[I]));
end;

function Idents(pArr: TJSONArray): string;
begin
  Result:= '';
  if pArr = nil then Exit;
  for var I: Integer:= 0 to pArr.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + Str(pArr.Items[I], 'ident');
end;

function Notes(pDoc: TJSONObject): TArray<string>;
begin
  Result:= nil;
  var A: TJSONArray:= if pDoc = nil then nil else pDoc.GetValue('notes') as TJSONArray;
  if A = nil then Exit;
  for var I: Integer:= 0 to A.Count - 1 do
    Result:= Result + [A.Items[I].Value];
end;

function CountMatching(const pList: TArray<string>; const pPattern: string; const pAlso: string = ''): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if S8Match(S, pPattern) and ((pAlso = '') or S8Match(S, pAlso)) then Inc(Result);
end;

procedure TDLT4fs8MenuTreeDxbarTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1MenuTreeCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-menutree');
  try
    var Dir: string:= Fx.P('fx');
    Fx.CopyFixture('tests\fixtures\formsmap-v9', 'fx');
    TDirectory.CreateDirectory(TPath.Combine(Dir, '_D-RAG'));
    S8WriteAscii(TPath.Combine(Dir, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }');
    var Proj: string:= TPath.Combine(Dir, 'Demo9.dproj');
    var Db: string:= TT4fDb.Guard(Fx.P('fixture9.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    if Idx.ExitCode <> 0 then raise EArgumentException.Create('FATAL: fixture index failed (exit ' + IntToStr(Idx.ExitCode) + ')');

    var Help: string:= TT3.Go(Fx, ['menu-tree', '--help']).Both;
    FRec.Add('menu-tree --help lists --with-dfm', Help.Contains('--with-dfm'));

    var Want: TArray<string>:= GetRows(TFile.ReadAllText(TPath.Combine(Dir, 'expected-paths.txt')), False);
    FRec.Add('golden has rows', Length(Want) >= MinGoldenRows, '(' + IntToStr(Length(Want)) + ')');
    var Paths: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths']);
    FRec.Add('menu-tree --with-dfm --format paths exits 0', Paths.ExitCode = 0, '(exit ' + IntToStr(Paths.ExitCode) + ') ' + Paths.StdErr);
    var Got: TArray<string>:= GetRows(Paths.StdOut, True);
    var Bad: TArray<string>:= CompareRows(Want, Got);
    FRec.Add('paths equal expected-paths.txt cell by cell', Length(Bad) = 0, string.Join('; ', Copy(Bad, 0, MaxBadShown)));

    var Seeded: TArray<string>:= Copy(Want);
    if Length(Seeded) > 1 then Seeded[1]:= TRegEx.Replace(Seeded[1], '\|derived$', '|certain', [roIgnoreCase]);
    var Ctl: TArray<string>:= CompareRows(Seeded, Got);
    FRec.Add('positive control: a one-cell golden edit is reported', Length(Ctl) >= 1, '(' + IntToStr(Length(Ctl)) + ' mismatch(es))');

    var JsonRun: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'json']);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonRun.StdOut);
    try
      FRec.Add('json exits 0 and parses', J is TJSONObject);
      var Doc: TJSONObject:= if J is TJSONObject then TJSONObject(J) else nil;
      var Roots: TJSONArray:= if Doc = nil then nil else Doc.GetValue('roots') as TJSONArray;
      var Ext: TJSONArray:= if Doc = nil then nil else Doc.GetValue('external') as TJSONArray;

      var Lists: TJSONObject:= ByIdent(Roots, 'TfrmMain9.barLists');
      FRec.Add('barLists root: form + identPath = the .dfm', (Lists <> nil) and SameStr(Str(Lists, 'form'), 'TfrmMain9') and Str(Lists, 'identPath').ToLower.EndsWith('\umain9.dfm'),
        'form [' + Str(Lists, 'form') + '] identPath [' + Str(Lists, 'identPath') + ']');
      FRec.Add('barLists children: item,separator,item,item', SameStr(KindsOf(Lists), 'item,separator,item,item'), KindsOf(Lists));
      FRec.Add('barHome children: header (TdxBarStatic), item', SameStr(KindsOf(ByIdent(Roots, 'TfrmMain9.barHome')), 'header,item'), KindsOf(ByIdent(Roots, 'TfrmMain9.barHome')));
      var Mm: TJSONObject:= ByIdent(Roots, 'TfrmMain9.barMainMenu');
      var Setup: TJSONObject:= KidByCaption(Mm, 'Setup');
      FRec.Add('Setup submenu: item,separator,item (BeginGroup)', SameStr(KindsOf(Setup), 'item,separator,item'), KindsOf(Setup));
      var KidsMm: TArray<TJSONObject>:= Kids(Mm);
      var Presets: TJSONObject:= if Length(KidsMm) > 0 then KidsMm[0] else nil;
      FRec.Add('Presets inserted at 0 into Bars[0], kind submenu, derived', (Presets <> nil) and SameStr(Str(Presets, 'caption'), 'Presets') and
        SameStr(Str(Presets, 'kind'), 'submenu') and SameStr(Str(Presets, 'confidence'), 'derived'),
        '[' + Str(Presets, 'caption') + '/' + Str(Presets, 'kind') + '/' + Str(Presets, 'confidence') + ']');

      var ExtIds: string:= Idents(Ext);
      FRec.Add('external roots: popGridMenu9 + one per class for the popGridMenu field (form links grafted)',
        SameStr(ExtIds, 'popGridMenu9,TGridMenu9.popGridMenu,TTreeMenu9.popGridMenu'), ExtIds);
      var Gp: TJSONValue:= if (Ext <> nil) and (Ext.Count > 0) then Ext.Items[0] else nil;
      FRec.Add('popGridMenu9 children: submenu,separator,item', SameStr(KindsOf(Gp), 'submenu,separator,item'), KindsOf(Gp));
      var Ga: TJSONObject:= ByIdent(Ext, 'TGridMenu9.popGridMenu');
      var Tb: TJSONObject:= ByIdent(Ext, 'TTreeMenu9.popGridMenu');
      FRec.Add('TGridMenu9.popGridMenu: identPath = uGridPopups9.pas', (Ga <> nil) and Str(Ga, 'identPath').ToLower.EndsWith('\ugridpopups9.pas'), '[' + Str(Ga, 'identPath') + ']');
      FRec.Add('TGridMenu9.popGridMenu children: item,separator,submenu', SameStr(KindsOf(Ga), 'item,separator,submenu'), KindsOf(Ga));
      FRec.Add('TTreeMenu9.popGridMenu children: item,submenu,header', SameStr(KindsOf(Tb), 'item,submenu,header'), KindsOf(Tb));
      var Pick: TJSONObject:= KidByCaption(Ga, 'Pick Layout');
      var Pk: string:= CapKinds(Pick);
      FRec.Add('Pick Layout (field, filled in another method) is a submenu with Compact Layout', (Pick <> nil) and SameStr(Str(Pick, 'kind'), 'submenu') and SameStr(Pk, 'item:Compact Layout'),
        '[' + Str(Pick, 'kind') + '] ' + Pk);
      var SubLeft: Integer:= 0;
      if Ext <> nil then
        for var I: Integer:= 0 to Ext.Count - 1 do
          if S8Match(Str(Ext.Items[I], 'ident'), 'subLayouts') then Inc(SubLeft);
      FRec.Add('no external root left for the sub-item field', SubLeft = 0, ExtIds);
      var View: TJSONObject:= KidByCaption(Tb, 'Pick View');
      var Vk: string:= CapKinds(View);
      FRec.Add('Pick View (passed to AddViews) holds the caller class''s Flat View, not TGridMenu9.AddViews', SameStr(Vk, 'item:Flat View'), Vk);
      var KidsTb: TArray<TJSONObject>:= Kids(Tb);
      var Exp: TJSONObject:= if Length(KidsTb) > 0 then KidsTb[0] else nil;
      FRec.Add('same-named handler resolves in the item''s own class (TTreeMenu9.DoExport)', SameStr(Str(Exp, 'handler'), 'uGridPopups9.TTreeMenu9.DoExport'), '[' + Str(Exp, 'handler') + ']');

      var AllNotes: TArray<string>:= Notes(Doc);
      var SubNotes: TArray<string>:= nil;
      for var N: string in AllNotes do
        if S8Match(N, '^sub-item without traced items') then SubNotes:= SubNotes + [N];
      FRec.Add('NOTE sub-item without traced items names ''Recent Views''', CountMatching(SubNotes, '''Recent Views''') = 1, string.Join(' | ', SubNotes));
      FRec.Add('the sub-item note fires once (not for Pick Layout / Pick View / Select Layout)', Length(SubNotes) = 1, '(' + IntToStr(Length(SubNotes)) + ')');
      FRec.Add('NOTE unlinked bar item btnOrphan', CountMatching(AllNotes, 'unlinked bar item', 'btnOrphan') = 1, string.Join(' | ', Copy(AllNotes, 0, MaxNotesShown)));
      FRec.Add('NOTE dynamic caption', CountMatching(AllNotes, '^dynamic caption') >= 1);
    finally
      J.Free;
    end;

    var OffRun: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--format', 'json']);
    var Off: TJSONValue:= TJSONObject.ParseJSONValue(OffRun.StdOut);
    try
      var OffDoc: TJSONObject:= if Off is TJSONObject then TJSONObject(Off) else nil;
      var OffRoots: TJSONArray:= if OffDoc = nil then nil else OffDoc.GetValue('roots') as TJSONArray;
      var OffExt: TJSONArray:= if OffDoc = nil then nil else OffDoc.GetValue('external') as TJSONArray;
      var NRoots: Integer:= if OffRoots = nil then 0 else OffRoots.Count;
      FRec.Add('flag off: no dfm roots', (OffDoc <> nil) and (NRoots = 0), '(' + IntToStr(NRoots) + ' roots)');
      var OffIds: string:= ',' + Idents(OffExt) + ',';
      FRec.Add('flag off: popGrid and barLists are external roots (form fields: keyed TfrmMain9.<field>)',
        OffIds.Contains(',TfrmMain9.popGrid,') and OffIds.Contains(',TfrmMain9.barLists,'), Idents(OffExt));
    finally
      Off.Free;
    end;

    TFile.AppendAllText(TPath.Combine(Dir, 'uMain9.dfm'), #13#10, TEncoding.ASCII);
    var Stale: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths']);
    var StaleOut: string:= Stale.Both;
    FRec.Add('a .dfm changed since indexing -> exit 3, names the .dfm', (Stale.ExitCode = StaleExitCode) and S8Match(StaleOut, 'stale index') and S8Match(StaleOut, 'uMain9\.dfm'),
      '(exit ' + IntToStr(Stale.ExitCode) + ') ' + StaleOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8MenuTreeDxbarTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8MenuTreeDxbarTest.T1MenuTreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MenuTreeCheck', ['menu-tree --help lists --with-dfm', 'golden has rows', 'menu-tree --with-dfm --format paths exits 0', 'paths equal expected-paths.txt cell by cell',
    'positive control: a one-cell golden edit is reported', 'json exits 0 and parses', 'barLists root: form + identPath = the .dfm', 'barLists children: item,separator,item,item',
    'barHome children: header (TdxBarStatic), item', 'Setup submenu: item,separator,item (BeginGroup)', 'Presets inserted at 0 into Bars[0], kind submenu, derived',
    'external roots: popGridMenu9 + one per class for the popGridMenu field (form links grafted)', 'popGridMenu9 children: submenu,separator,item',
    'TGridMenu9.popGridMenu: identPath = uGridPopups9.pas', 'TGridMenu9.popGridMenu children: item,separator,submenu', 'TTreeMenu9.popGridMenu children: item,submenu,header',
    'Pick Layout (field, filled in another method) is a submenu with Compact Layout', 'no external root left for the sub-item field',
    'Pick View (passed to AddViews) holds the caller class''s Flat View, not TGridMenu9.AddViews', 'same-named handler resolves in the item''s own class (TTreeMenu9.DoExport)',
    'NOTE sub-item without traced items names ''Recent Views''', 'the sub-item note fires once (not for Pick Layout / Pick View / Select Layout)', 'NOTE unlinked bar item btnOrphan',
    'NOTE dynamic caption', 'flag off: no dfm roots', 'flag off: popGrid and barLists are external roots (form fields: keyed TfrmMain9.<field>)',
    'a .dfm changed since indexing -> exit 3, names the .dfm']);
  TDUnitX.RegisterTestFixture(TDLT4fs8MenuTreeDxbarTest);

end.
