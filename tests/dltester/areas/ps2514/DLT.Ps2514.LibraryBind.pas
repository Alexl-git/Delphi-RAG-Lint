unit DLT.Ps2514.LibraryBind;

/// <summary>Twins of run_library_cast_receiver_bind.ps1 and run_library_generic_receiver_bind.ps1 (Wave 150 RS1): a hard-cast receiver (`TEdit(FControls[i]).Text`) and a generic-typed receiver (`FBinders: TList&lt;TBinder&gt;`) bind to the platform-library member, and a rename plan proves past the cast.</summary>
/// <remarks>Same fixtures, queries and verdicts as the runners: the fixture project is written to a scratch folder, indexed WITH the platform library (--library-db), and the refs table is read with the engine's `sql --json`. The cast twin has the runner's seven checks (V E1 E2 E3 P1 N0 N1), the generic twin the runner's five (V G4 G1 G1 receiver_type_text G2). The library is READ only: DL_PS2514_LIBRARY_DB names a COPY of library-Win64-D13.sqlite (default: the runner's own path); a missing library FAILS every check (the runner's FATAL, never a skip). The engine is TDLPaths.EngineExe. Category ps2514.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_cast_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2514')]
  TDLPs2514CastBindTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the fixture, indexes it twice (with and without the library) and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2514CastBindCheck(const pId: string);
  end;

  /// <summary>run_library_generic_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2514')]
  TDLPs2514GenericBindTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the fixture, indexes it with the library and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2514GenericBindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Ps2514.Common;

const
  ENV_LIB = 'DL_PS2514_LIBRARY_DB';
  DEFAULT_LIB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@9906 -- REVIEWED 2026-12-23 PS25-14: the runners' own default; DL_PS2514_LIBRARY_DB overrides it with a copy
  ID_V = 'V the fixture index was built';
  ID_E1 = 'E1  S := TEdit(FControls[i]).Text: Vcl.StdCtrls.TEdit.Text';
  ID_E2 = 'E2  case arm TEdit(FControls[i]).Text := S: Vcl.StdCtrls.TEdit.Text';
  ID_E3 = 'E3  TCheckBox(FArr[i]).Checked := True: Vcl.StdCtrls.TCheckBox.Checked';
  ID_P1 = 'P1  rename --plan uC.TMine.Text: proved, no receiver-untyped refusal';
  ID_N0 = 'N0  DB resolved without a library: E1-E3 carry no external target (negative control)';
  ID_N1 = 'N1  ... and rename --plan decides them by the cast type (RENAME B01), not by a binding';
  ID_G4 = 'G4  FDict.Add: System.Generics.Collections.TDictionary.Add (positive control)';
  ID_G1 = 'G1  FBinders.Add (field TList<TBinder>): System.Generics.Collections.TList.Add';
  ID_G1RT = 'G1  receiver_type_text stays the leaf TList';
  ID_G2 = 'G2  LBinders.Add (local TList<TBinder>): System.Generics.Collections.TList.Add';
  EXT_EDIT = 'Vcl.StdCtrls.TEdit.Text';
  EXT_CHECK = 'Vcl.StdCtrls.TCheckBox.Checked';
  EXT_LIST_ADD = 'System.Generics.Collections.TList.Add';
  EXT_DICT_ADD = 'System.Generics.Collections.TDictionary.Add';
  CAST_SRC =
    'unit uC;'#10#10'interface'#10#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10#10'type'#10 +
    '  TKind = (okS, okB);'#10#10'  TMine = class'#10'  public'#10'    Text: string;'#10'  end;'#10#10 +
    '  THost = class'#10'  public'#10'    FControls: TList;'#10'    FArr: array of TControl;'#10 +
    '    procedure Run(K: TKind; i: Integer);'#10'  end;'#10#10'implementation'#10#10 +
    'procedure THost.Run(K: TKind; i: Integer);'#10'var'#10'  S: string;'#10'begin'#10 +
    '  S := TEdit(FControls[i]).Text; // E1'#10'  case K of'#10 +
    '    okS: TEdit(FControls[i]).Text := S; // E2'#10 +
    '    okB: TCheckBox(FArr[i]).Checked := True; // E3'#10'  end;'#10'end;'#10#10'end.'#10;
  GENERIC_SRC =
    'unit uG;'#10#10'interface'#10#10'uses'#10'  System.Classes, System.Generics.Collections;'#10#10'type'#10 +
    '  TBinder = class'#10'  public'#10'    procedure Go;'#10'  end;'#10#10'  THost = class'#10'  public'#10 +
    '    FBinders: TList<TBinder>;'#10'    FDict: TDictionary<string, TBinder>;'#10'    procedure Run;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TBinder.Go;'#10'begin'#10'end;'#10#10'procedure THost.Run;'#10'var'#10 +
    '  LBinders: TList<TBinder>;'#10'begin'#10'  FBinders.Add(nil); // G1'#10'  LBinders.Add(nil); // G2'#10 +
    '  FDict.Add(''a'', nil); // G4'#10'end;'#10#10'end.'#10;
  CAST_UNBOUND = 3;
  RENAME_UNBOUND = '2 unbound ref\(s\) decided by the receiver''s static type';

/// <summary>The platform library the runners read.</summary>
/// <returns>DL_PS2514_LIBRARY_DB or the runners' default path.</returns>
function LibraryDb: string;
begin
  Result:= GetEnvironmentVariable(ENV_LIB);
  if Result = '' then
    Result:= DEFAULT_LIB;
end;

/// <summary>The line of the `// pMarker` comment in the fixture unit (the runner's LineOfMarker).</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pFile">Unit file name.</param>
/// <param name="pMarker">E1, G2 ...</param>
/// <returns>1-based line, -1 when absent.</returns>
function LineOfMarker(pFx: TC4Fx; const pFile, pMarker: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= pFx.Text(pFile).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].TrimRight.EndsWith('// ' + pMarker) then
      Exit(I + 1);
end;

/// <summary>The refs of kind pKinds named pName on the marker line: one string "kind|ext|rt" per row.</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pDb">Index DB.</param>
/// <param name="pFile">Unit file name.</param>
/// <param name="pMarker">Marker comment.</param>
/// <param name="pName">Ref name.</param>
/// <param name="pKinds">SQL list of ref kinds.</param>
/// <returns>The rows.</returns>
function RefRows(pFx: TC4Fx; const pDb, pFile, pMarker, pName, pKinds: string): TArray<TArray<string>>;
begin
  var Q: string:= 'SELECT r.kind, r.external_target AS ext, r.receiver_type_text AS rt FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind IN (' + pKinds + ') AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(LineOfMarker(pFx, pFile, pMarker)) +
    ' AND f.path LIKE ''%\' + pFile + '''';
  Result:= SqlRows(pFx, pDb, Q);
end;

/// <summary>Readable form of the rows for a check's detail.</summary>
/// <param name="pRows">Rows of RefRows.</param>
/// <returns>"rows=n [kind ext=.. rt=..] ...".</returns>
function Show(const pRows: TArray<TArray<string>>): string;
begin
  var Parts: TArray<string>:= ['rows=' + IntToStr(Length(pRows))];
  for var R: TArray<string> in pRows do
    Parts:= Parts + [Format('[%s ext=%s rt=%s]', [R[0], R[1], R[2]])];
  Result:= string.Join(' ', Parts);
end;

/// <summary>True when there is at least one row and every row has the given column value (the runner's AllExt / rt test).</summary>
/// <param name="pRows">Rows of RefRows.</param>
/// <param name="pCol">0 kind, 1 ext, 2 rt.</param>
/// <param name="pValue">Wanted value.</param>
/// <returns>True when all rows agree.</returns>
function AllCol(const pRows: TArray<TArray<string>>; pCol: Integer; const pValue: string): Boolean;
begin
  Result:= Length(pRows) >= 1;
  for var R: TArray<string> in pRows do
    if R[pCol] <> pValue then
      Result:= False;
end;

/// <summary>Writes the runner's App.dpr plus the unit and indexes the project with the library.</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pUnitFile">Unit file name.</param>
/// <param name="pUnitText">Unit source.</param>
/// <param name="pDb">Target DB.</param>
/// <param name="pLib">--library-db value.</param>
procedure BuildIndex(pFx: TC4Fx; const pUnitFile, pUnitText, pDb, pLib: string);
begin
  pFx.Put(pUnitFile, pUnitText);
  pFx.Put('App.dpr', 'program App;'#10#10'uses'#10'  ' + TPath.GetFileNameWithoutExtension(pUnitFile) + ' in ''' + pUnitFile + ''';'#10#10'begin'#10'end.'#10);
  Eng(pFx, ['index', '--project', pFx.P('App.dpr'), '--db', pDb, '--library-db', pLib]);
end;

/// <summary>The runner's rename --plan call on the cast fixture.</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pDb">Index DB.</param>
/// <param name="pLib">--library-db value.</param>
/// <returns>Exit code and output.</returns>
function RenamePlan(pFx: TC4Fx; const pDb, pLib: string): TDLProcResult;
begin
  Result:= Eng(pFx, ['rename', '--kind', 'symbol', '--name', 'uC.TMine.Text', '--to', 'Caption2', '--db', pDb, '--library-db', pLib, '--plan']);
end;

procedure TDLPs2514CastBindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2514cast');
  try
    var Lib: string:= LibraryDb;
    if not TFile.Exists(Lib) then
    begin
      for var Id: string in [ID_V, ID_E1, ID_E2, ID_E3, ID_P1, ID_N0, ID_N1] do
        FRec.Add(Id, False, 'FATAL: library not found: ' + Lib + ' (the runner exits 2; never a skip)');
      Exit;
    end;
    var Db: string:= Fx.P('App.sqlite');
    BuildIndex(Fx, 'uC.pas', CAST_SRC, Db, Lib);
    FRec.Add(ID_V, TFile.Exists(Db), Db);
    var Cases: TArray<TArray<string>>:= [[ID_E1, 'E1', 'Text', EXT_EDIT, 'TEdit'], [ID_E2, 'E2', 'Text', EXT_EDIT, 'TEdit'], [ID_E3, 'E3', 'Checked', EXT_CHECK, 'TCheckBox']];
    for var Case_: TArray<string> in Cases do
    begin
      var R: TArray<TArray<string>>:= RefRows(Fx, Db, 'uC.pas', Case_[1], Case_[2], '''member-access''');
      FRec.Add(Case_[0], (Length(R) = 1) and (R[0][1] = Case_[3]) and (R[0][2] = Case_[4]), Show(R));
    end;
    var P1: TDLProcResult:= RenamePlan(Fx, Db, Lib);
    FRec.Add(ID_P1, (P1.ExitCode = 0) and not TRegEx.IsMatch(P1.Both, 'receiver-untyped', [roIgnoreCase]) and TRegEx.IsMatch(P1.Both, 'undecided: 0', [roIgnoreCase]), 'exit=' + IntToStr(P1.ExitCode));
    // Negative control (the YADF mechanism): the same project indexed WITHOUT a library.
    var Db0: string:= Fx.P('NoLib.sqlite');
    Eng(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db0, '--library-db', 'none']);
    var N0: TArray<TArray<string>>:= SqlRows(Fx, Db0, 'SELECT r.name_text FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''member-access'' ' +
      'AND r.name_text IN (''Text'',''Checked'') AND r.external_target IS NULL AND f.path LIKE ''%\uC.pas''');
    var P0: TDLProcResult:= RenamePlan(Fx, Db0, Lib);
    FRec.Add(ID_N0, Length(N0) = CAST_UNBOUND, 'unbound=' + IntToStr(Length(N0)));
    FRec.Add(ID_N1, (P0.ExitCode = 0) and TRegEx.IsMatch(P0.Both, RENAME_UNBOUND, [roIgnoreCase]) and TRegEx.IsMatch(P0.Both, 'undecided: 0', [roIgnoreCase]), 'exit=' + IntToStr(P0.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2514CastBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2514CastBindTest.TPs2514CastBindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLPs2514GenericBindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2514gen');
  try
    var Lib: string:= LibraryDb;
    if not TFile.Exists(Lib) then
    begin
      for var Id: string in [ID_V, ID_G4, ID_G1, ID_G1RT, ID_G2] do
        FRec.Add(Id, False, 'FATAL: library not found: ' + Lib + ' (the runner exits 2; never a skip)');
      Exit;
    end;
    var Db: string:= Fx.P('App.sqlite');
    BuildIndex(Fx, 'uG.pas', GENERIC_SRC, Db, Lib);
    FRec.Add(ID_V, TFile.Exists(Db), Db);
    var R: TArray<TArray<string>>:= RefRows(Fx, Db, 'uG.pas', 'G4', 'Add', '''call'', ''member-access''');
    FRec.Add(ID_G4, AllCol(R, 1, EXT_DICT_ADD), Show(R));
    R:= RefRows(Fx, Db, 'uG.pas', 'G1', 'Add', '''call'', ''member-access''');
    FRec.Add(ID_G1, AllCol(R, 1, EXT_LIST_ADD), Show(R));
    FRec.Add(ID_G1RT, AllCol(R, 2, 'TList'), Show(R));
    R:= RefRows(Fx, Db, 'uG.pas', 'G2', 'Add', '''call'', ''member-access''');
    FRec.Add(ID_G2, AllCol(R, 1, EXT_LIST_ADD), Show(R));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2514GenericBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2514GenericBindTest.TPs2514GenericBindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2514CastBindCheck', [ID_V, ID_E1, ID_E2, ID_E3, ID_P1, ID_N0, ID_N1]);
  TC4Registry.Add('TPs2514GenericBindCheck', [ID_V, ID_G4, ID_G1, ID_G1RT, ID_G2]);
  TDUnitX.RegisterTestFixture(TDLPs2514CastBindTest);
  TDUnitX.RegisterTestFixture(TDLPs2514GenericBindTest);

end.
