unit DLT.T5as4.BareCallOwnUses;

/// <summary>Twin of run_bare_call_own_uses.ps1: a bare call binds on the file's OWN uses (+ System) before the program-wide uses of the .dpr (EurekaLog-style units that redeclare IntToStr, UpperCase, FreeAndNil), with the tie, fallback and library-type controls.</summary>
/// <remarks>A fixture library (System, System.SysUtils, ELeaks, Lib.Box) is indexed alone, then the app (App.dpr + uOwn, uBoth, uFall, uTyped) as a project with --library-db pointing at it; the twin reads refs.external_target through `sql --json`. 10 runner checks -> 10 tests, 1:1 (ids c01..c10: V library index, V app index, V sites read, A1 x3, A2, A3, A4, A5). Every engine call is spawned (resolve and library state are per process). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_bare_call_own_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4BareCallOwnUsesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, builds both indexes and reads the call sites once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('V library index built', 'c01')]
    [TestCase('V app index built', 'c02')]
    [TestCase('V the sites were read (>= 6)', 'c03')]
    [TestCase('A1 uOwn IntToStr -> System.SysUtils.IntToStr although the .dpr uses ELeaks', 'c04')]
    [TestCase('A1 uOwn UpperCase -> System.SysUtils.UpperCase', 'c05')]
    [TestCase('A1 uOwn FreeAndNil -> System.SysUtils.FreeAndNil', 'c06')]
    [TestCase('A2 uBoth IntToStr -> ELeaks.IntToStr (two visible units, the last listed wins)', 'c07')]
    [TestCase('A3 CONTROL uFall LeakOnly still binds ELeaks.LeakOnly (fallback)', 'c08')]
    [TestCase('A4 CONTROL uOwn Format -> System.SysUtils.Format', 'c09')]
    [TestCase('A5 uTyped B.Go -> Lib.Box.TBox.Go (library type tie, own uses)', 'c10')]
    [TestCase('A6 CONTROL uOwn NoSuchRoutine169 (declared nowhere) stays unbound', 'c11')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Json,
  DLT.WorkDir,
  DLT.T5as4.Common;

/// <summary>Site: the external_target of the first bare call of pName in the file pFile (no extension); '' when absent; pFound tells absent from empty.</summary>
function Site(const pRes: TDLSqlResult; const pFile, pName: string; out pFound: Boolean): string;
begin
  Result:= '';
  pFound:= False;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(pRes.Cell(I, 'path')), pFile) and SameText(pRes.Cell(I, 'name_text'), pName) then
    begin
      pFound:= True;
      Exit(pRes.Cell(I, 'ext'));
    end;
end;

procedure TDLT5as4BareCallOwnUsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5bareown');
  var Lib: string:= TPath.Combine(Work, 'lib');
  var App: string:= TPath.Combine(Work, 'app');
  TDirectory.CreateDirectory(Lib);
  TDirectory.CreateDirectory(App);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Lib, 'System.pas'), '''
      unit System;
      interface
      type
        TObject = class
        public
          procedure Free;
        end;
      implementation
      procedure TObject.Free; begin end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Lib, 'System.SysUtils.pas'), '''
      unit System.SysUtils;
      interface
      function IntToStr(Value: Integer): string; overload;
      function IntToStr(Value: Int64): string; overload;
      function UpperCase(const S: string): string;
      procedure FreeAndNil(var Obj);
      function Format(const F: string; const Args: array of const): string;
      implementation
      function IntToStr(Value: Integer): string; begin Result:= ''; end;
      function IntToStr(Value: Int64): string; begin Result:= ''; end;
      function UpperCase(const S: string): string; begin Result:= S; end;
      procedure FreeAndNil(var Obj); begin end;
      function Format(const F: string; const Args: array of const): string; begin Result:= F; end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Lib, 'ELeaks.pas'), '''
      unit ELeaks;
      interface
      function IntToStr(Value: Integer): string;
      function UpperCase(const S: string): string;
      procedure FreeAndNil(var Obj);
      procedure LeakOnly;
      type
        TBox = class
        public
          procedure Go;
        end;
      implementation
      procedure TBox.Go; begin end;
      function IntToStr(Value: Integer): string; begin Result:= ''; end;
      function UpperCase(const S: string): string; begin Result:= S; end;
      procedure FreeAndNil(var Obj); begin end;
      procedure LeakOnly; begin end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Lib, 'Lib.Box.pas'), '''
      unit Lib.Box;
      interface
      type
        TBox = class
        public
          procedure Go;
        end;
      implementation
      procedure TBox.Go; begin end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'uTyped.pas'), '''
      unit uTyped;
      interface
      uses Lib.Box;
      procedure GoTyped;
      implementation
      procedure GoTyped;
      var
        B: TBox;
      begin
        B.Go;
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'uOwn.pas'), '''
      unit uOwn;
      interface
      uses System.SysUtils;
      procedure GoOwn;
      implementation
      procedure GoOwn;
      var
        O: TObject;
        S: string;
      begin
        S:= IntToStr(1);
        S:= UpperCase(S);
        S:= Format(S, [1]);
        FreeAndNil(O);
        NoSuchRoutine169(S);
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'uBoth.pas'), '''
      unit uBoth;
      interface
      uses System.SysUtils, ELeaks;
      procedure GoBoth;
      implementation
      procedure GoBoth;
      var
        S: string;
      begin
        S:= IntToStr(2);
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'uFall.pas'), '''
      unit uFall;
      interface
      procedure GoFall;
      implementation
      procedure GoFall;
      begin
        LeakOnly;
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'App.dpr'), '''
      program App;
      uses
        ELeaks,
        uOwn in 'uOwn.pas',
        uBoth in 'uBoth.pas',
        uFall in 'uFall.pas',
        uTyped in 'uTyped.pas';
      begin
      end.
      ''');
  var LibDb: string:= TPath.Combine(Work, 'lib.sqlite');
  var AppDb: string:= TPath.Combine(Work, 'app.sqlite');
  TT4.Spawn(['index', Lib, '--db', LibDb], Work);
  FRec.Add('c01', TFile.Exists(LibDb), LibDb);
  TT4.Spawn(['index', '--project', TPath.Combine(App, 'App.dpr'), '--db', AppDb, '--library-db', LibDb], Work);
  FRec.Add('c02', TFile.Exists(AppDb), AppDb);
  var Rows: TDLSqlResult:= TT4.Sql(AppDb, Work, 'SELECT f.path AS path, r.name_text AS name_text, coalesce(r.external_target,'''') AS ext ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' AND coalesce(r.receiver_text,'''') = ''''');
  FRec.Add('c03', Rows.RowCount >= 6, 'rows ' + IntToStr(Rows.RowCount));  // dl:ok magic-literal@6672 -- REVIEWED 2026-12-07 DTEST5A runner row-count threshold mirrored 1:1
  var Typed: TDLSqlResult:= TT4.Sql(AppDb, Work, 'SELECT coalesce(r.external_target,'''') AS ext FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND r.receiver_text = ''B'' AND r.name_text = ''Go''');
  var ExtT: string:= '';
  if Typed.RowCount > 0 then
    ExtT:= Typed.Cell(0, 'ext');
  var Found: Boolean;
  var Ext: string;
  var OwnNames: TArray<string>:= ['IntToStr', 'UpperCase', 'FreeAndNil'];
  for var I: Integer:= 0 to High(OwnNames) do
  begin
    Ext:= Site(Rows, 'uOwn', OwnNames[I], Found);
    FRec.Add(Format('c%.2d', [4 + I]), Found and (Ext = 'System.SysUtils.' + OwnNames[I]), 'got ''' + Ext + '''');  // dl:ok magic-literal@1593 -- REVIEWED 2026-12-07 DTEST5A test-id offset and count
  end;
  Ext:= Site(Rows, 'uBoth', 'IntToStr', Found);
  // Delphi scope: last unit in uses wins (X10/X11 ruling, EXT169-RES-B 150-RB2-c)
  FRec.Add('c07', Found and (Ext = 'ELeaks.IntToStr'), 'got ''' + Ext + '''');
  Ext:= Site(Rows, 'uFall', 'LeakOnly', Found);
  FRec.Add('c08', Found and (Ext = 'ELeaks.LeakOnly'), 'got ''' + Ext + '''');
  Ext:= Site(Rows, 'uOwn', 'Format', Found);
  FRec.Add('c09', Found and (Ext = 'System.SysUtils.Format'), 'got ''' + Ext + '''');
  FRec.Add('c10', ExtT = 'Lib.Box.TBox.Go', 'got ''' + ExtT + '''');
  Ext:= Site(Rows, 'uOwn', 'NoSuchRoutine169', Found);
  FRec.Add('c11', Found and (Ext = ''), 'got ''' + Ext + '''');
end;

procedure TDLT5as4BareCallOwnUsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4BareCallOwnUsesTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4BareCallOwnUsesTest);

end.
