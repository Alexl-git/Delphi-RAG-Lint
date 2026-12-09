unit DLT.T4fs8.MenuDriftApp;

/// <summary>Twin of run_menu_drift_app.ps1: `menu-drift --format json` on the app-menu fixture (formsmap-v9, DFM-driven): the baseline and the default registry location (&lt;project&gt;\_D-RAG\menu-registry without --registry) are clean (exit 0, 0/0/0), an unseeded registry is clean, a deleted entry is exactly one unregistered path with an app-menu skeleton, a caption change is one missing with "renamed?", a parent change is one moved, a dynamic caption is only a note, an item linked three times reports exactly the missing link, and entries of another form leave all 12 live leaves unregistered and 12 missing.</summary>
/// <remarks>All 10 checks of the runner. The fixture is copied into a scratch folder (the runner does the same) and indexed into a scratch DB; registry edits are made with System.JSON on a per-case copy of the fixture's menu-registry. Every call is a spawned engine process. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_menu_drift_app.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8MenuDriftAppTest = class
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
    procedure T1MenuDriftAppCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LiveLeaves = 12;

type
  TDrift = record
    Exit_: Integer;
    Doc: TJSONObject;
    M, U, V, N: Integer;
    Line: string;
    procedure Free;
    function Paths(const pKey, pField: string): TArray<string>;
    function Joined(const pKey, pField: string): string;
  end;

procedure TDrift.Free;
begin
  FreeAndNil(Doc);
end;

function TDrift.Paths(const pKey, pField: string): TArray<string>;
begin
  Result:= nil;
  var A: TJSONArray:= if Doc = nil then nil else Doc.GetValue(pKey) as TJSONArray;
  if A = nil then Exit;
  for var I: Integer:= 0 to A.Count - 1 do
    if A.Items[I] is TJSONObject then Result:= Result + [TJSONObject(A.Items[I]).GetValue<string>(pField, '')]
    else if (pField = '') and (A.Items[I] is TJSONString) then Result:= Result + [A.Items[I].Value];
end;

function TDrift.Joined(const pKey, pField: string): string;
begin
  Result:= string.Join('', Paths(pKey, pField));
end;

function Contains(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then Exit(True);  // case-sensitive like -ccontains
end;

procedure SetPath(const pReg, pId, pPath: string);
begin
  var F: string:= TPath.Combine(pReg, 'entries\' + pId + '.json');
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F));
  try
    var Surf: TJSONObject:= (TJSONObject(J).GetValue('surfaces') as TJSONArray).Items[0] as TJSONObject;
    var Old: TJSONPair:= Surf.RemovePair('path');
    Old.Free;
    Surf.AddPair('path', pPath);
    S8WriteAscii(F, J.ToJSON);
  finally
    J.Free;
  end;
end;

procedure TDLT4fs8MenuDriftAppTest.SetupFixture;  // dl:ok cyclomatic-complexity@3a65 -- REVIEWED 2026-12-09 DTEST4F: one linear script mirroring the runner's ten checks and their per-case registry edits; splitting it would scatter the check order the runner pins
begin
  FRec:= TS8Rec.Create('T1MenuDriftAppCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-menudriftapp');
  try
    var Dir: string:= Fx.P('fx');
    Fx.CopyFixture('tests\fixtures\formsmap-v9', 'fx');
    TDirectory.CreateDirectory(TPath.Combine(Dir, '_D-RAG'));
    S8WriteAscii(TPath.Combine(Dir, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }');
    var Proj: string:= TPath.Combine(Dir, 'Demo9.dproj');
    var Db: string:= TT4fDb.Guard(Fx.P('fixture9.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    if Idx.ExitCode <> 0 then raise EArgumentException.Create('FATAL: fixture index failed (exit ' + IntToStr(Idx.ExitCode) + ')');

    var Drift: TFunc<string, TProc<string>, Boolean, TDrift>:=
      function(pTag: string; pEdit: TProc<string>; pDefault: Boolean): TDrift
      begin
        var Reg: string:= if pDefault then TPath.Combine(Dir, '_D-RAG\menu-registry') else Fx.P('reg-' + pTag);
        if TDirectory.Exists(Reg) then TDirectory.Delete(Reg, True);
        TDirectory.Copy(TPath.Combine(Dir, 'menu-registry'), Reg);
        if Assigned(pEdit) then pEdit(Reg);
        var A: TArray<string>:= ['menu-drift', '--project', Proj, '--db', Db];
        if not pDefault then A:= A + ['--registry', Reg];
        var R: TDLProcResult:= TT3.Go(Fx, A + ['--format', 'json']);
        Result.Exit_:= R.ExitCode;
        var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
        Result.Doc:= nil;
        if V is TJSONObject then Result.Doc:= TJSONObject(V) else V.Free;
        if pDefault then TDirectory.Delete(Reg, True);
        var S: TJSONObject:= if Result.Doc = nil then nil else Result.Doc.GetValue('summary') as TJSONObject;
        Result.M:= if S = nil then -1 else S.GetValue<Integer>('missing', -1);
        Result.U:= if S = nil then -1 else S.GetValue<Integer>('unregistered', -1);
        Result.V:= if S = nil then -1 else S.GetValue<Integer>('moved', -1);
        Result.N:= if S = nil then -1 else S.GetValue<Integer>('notes', -1);
        Result.Line:= Format('exit=%d missing=%d unregistered=%d moved=%d notes=%d', [Result.Exit_, Result.M, Result.U, Result.V, Result.N]);
      end;

    var B: TDrift:= Drift('base', nil, False);
    FRec.Add('baseline (app-menu implies --with-dfm): exit 0, 0/0/0', (B.Exit_ = 0) and (B.M = 0) and (B.U = 0) and (B.V = 0), B.Line);
    B.Free;
    var D: TDrift:= Drift('default', nil, True);
    FRec.Add('registry found at <project>\_D-RAG\menu-registry without --registry', (D.Exit_ = 0) and (D.M = 0) and (D.U = 0), D.Line);
    D.Free;

    var U: TDrift:= Drift('unseeded', procedure(pReg: string)
      begin
        for var F: string in TDirectory.GetFiles(TPath.Combine(pReg, 'entries')) do
          TFile.Delete(F);
      end, False);
    FRec.Add('unseeded registry: exit 0, 0/0/0', (U.Exit_ = 0) and (U.M = 0) and (U.U = 0) and (U.V = 0), U.Line);
    U.Free;

    var C: TDrift:= Drift('delete', procedure(pReg: string)
      begin
        TFile.Delete(TPath.Combine(pReg, 'entries\users.json'));
      end, False);
    FRec.Add('entry deleted: exit 1, unregistered=1 (Main menu > Setup > Users)',
      (C.Exit_ = 1) and (C.U = 1) and (C.M = 0) and Contains(C.Paths('unregistered', 'path'), 'Main menu > Setup > Users'), C.Line + ' ' + string.Join(' | ', C.Paths('unregistered', 'path')));
    var Sk: string:= C.Joined('unregistered', 'skeleton');
    FRec.Add('skeleton is an app-menu surface with the form', Sk.Contains('"type": "app-menu"') and Sk.Contains('"form": "TfrmMain9"'), Sk);
    C.Free;

    C:= Drift('rename', procedure(pReg: string)
      begin
        SetPath(pReg, 'customers-ribbon', 'Ribbon: Lists > Lists Bar > Customer Listing');
      end, False);
    var Hint: string:= C.Joined('missing', 'hint');
    FRec.Add('caption change: exit 1, missing=1 with renamed?', (C.Exit_ = 1) and (C.M = 1) and (C.U = 0) and S8Match(Hint, 'renamed\?'), C.Line + ' ' + Hint);
    C.Free;

    C:= Drift('move', procedure(pReg: string)
      begin
        SetPath(pReg, 'home', 'Main menu > Setup > Home Page');
      end, False);
    FRec.Add('moved: exit 1, moved=1, nothing else', (C.Exit_ = 1) and (C.V = 1) and (C.M = 0) and (C.U = 0), C.Line);
    C.Free;

    C:= Drift('dynamic', procedure(pReg: string)
      begin
        S8WriteAscii(TPath.Combine(pReg, 'entries\preset-one.json'),
          '{ "id": "preset-one", "surfaces": [ { "type": "app-menu", "form": "TfrmMain9", "path": "Main menu > Presets > Preset One" } ] }');
      end, False);
    var Dn: Integer:= 0;
    var Notes: TJSONArray:= if C.Doc = nil then nil else C.Doc.GetValue('notes') as TJSONArray;
    if Notes <> nil then
      for var I: Integer:= 0 to Notes.Count - 1 do
        if S8Match(Notes.Items[I].Value, '^dynamic caption') then Inc(Dn);
    FRec.Add('dynamic: exit 0, missing=0, dynamic-caption note', (C.Exit_ = 0) and (C.M = 0) and (Dn >= 1), C.Line + ' dynamic notes=' + IntToStr(Dn));
    C.Free;

    C:= Drift('twice', procedure(pReg: string)
      begin
        TFile.Delete(TPath.Combine(pReg, 'entries\customers-qat.json'));
      end, False);
    FRec.Add('item linked 3x, QAT link unregistered: exactly that path', (C.U = 1) and Contains(C.Paths('unregistered', 'path'), 'Toolbar ''Quick Access Toolbar'' > Customer List'),
      C.Line + ' ' + string.Join(' | ', C.Paths('unregistered', 'path')));
    C.Free;

    C:= Drift('otherform', procedure(pReg: string)
      begin
        for var F: string in TDirectory.GetFiles(TPath.Combine(pReg, 'entries')) do
          TFile.WriteAllText(F, TFile.ReadAllText(F).Replace('TfrmMain9', 'TfrmOther'));
      end, False);
    FRec.Add('surfaces of another form: all 12 live leaves unregistered, 12 missing', (C.U = LiveLeaves) and (C.M = LiveLeaves), C.Line);
    C.Free;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8MenuDriftAppTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8MenuDriftAppTest.T1MenuDriftAppCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MenuDriftAppCheck', ['baseline (app-menu implies --with-dfm): exit 0, 0/0/0', 'registry found at <project>\_D-RAG\menu-registry without --registry',
    'unseeded registry: exit 0, 0/0/0', 'entry deleted: exit 1, unregistered=1 (Main menu > Setup > Users)', 'skeleton is an app-menu surface with the form',
    'caption change: exit 1, missing=1 with renamed?', 'moved: exit 1, moved=1, nothing else', 'dynamic: exit 0, missing=0, dynamic-caption note',
    'item linked 3x, QAT link unregistered: exactly that path', 'surfaces of another form: all 12 live leaves unregistered, 12 missing']);
  TDUnitX.RegisterTestFixture(TDLT4fs8MenuDriftAppTest);

end.
