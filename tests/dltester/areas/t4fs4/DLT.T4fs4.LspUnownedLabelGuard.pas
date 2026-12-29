unit DLT.T4fs4.LspUnownedLabelGuard;

/// <summary>Twin of run_lsp_unowned_label_guard.ps1: publishDiagnostics for a file NO open store owns carries source "drag-lint (unowned)", so
/// the reader can see the findings are not backed by a project index (e.g. another team's worktree copy). CASE A the owned file (indexed in
/// --db) keeps source "drag-lint" (positive control); CASE B a copy of the unit outside any index is labelled "drag-lint (unowned)"; PC both
/// publish at least one with-statement finding (a guard that sees no diagnostics passes vacuously).</summary>
/// <remarks>5 tests, 1:1 with the runner's Check lines. Two scripted `lsp --db owned.sqlite` sessions with didOpen, shutdown id 99 and exit.
/// Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_unowned_label_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspUnownedLabelGuardTest = class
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
    procedure T1LspUnownedLabelGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_SETUP = 'SETUP: owned index built';
  ID_A1 = 'PC: owned file publishes a with-statement finding';
  ID_A2 = 'A: every source is exactly "drag-lint"';
  ID_B1 = 'PC: unowned file publishes a with-statement finding';
  ID_B2 = 'B: every source is "drag-lint (unowned)"';
  SRC = '''
    unit uUnowned;

    interface

    procedure A(X: TObject);

    implementation

    procedure A(X: TObject);
    begin
      with X do
        Free;
    end;

    end.
    ''';

/// <summary>The runners' Get-Sources: the `source` of every with-statement diagnostic of the LAST publish; empty when none was published.</summary>
function GetSources(pFx: TC4Fx; const pDb, pFile: string): TArray<string>;
begin
  Result:= nil;
  var R: TT4fRpcResult:= TS4.Lsp(pFx, ['--db', TT4fDb.Guard(pDb)], TS4.Hdr + TS4.Open(TS4.Uri(pFile), TFile.ReadAllText(pFile)) + TS4.Tail(99));  // dl:ok large-magic-number@8d36, magic-literal@8d36 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  try
    for var D: TJSONObject in TS4.LastDiags(R, '') do
    try
      if D.GetValue<string>('code', '') = 'with-statement' then
        Result:= Result + [D.GetValue<string>('source', '')];
    finally
      D.Free;
    end;
  finally
    R.Free;
  end;
end;

/// <summary>True when every source equals pWant and there is at least one.</summary>
function AllEqual(const pSources: TArray<string>; const pWant: string): Boolean;
begin
  Result:= Length(pSources) >= 1;
  for var S: string in pSources do
    if S <> pWant then
      Result:= False;
end;

procedure TDLT4fs4LspUnownedLabelGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4ul');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('owned\uUnowned.pas', SRC);
    Fx.Put('loose\uUnowned.pas', SRC);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    var Db: string:= Fx.P('owned.sqlite');
    TS2.Index(Fx, Fx.P('owned'), Db);
    FRec.Add(ID_SETUP, TFile.Exists(Db));
    var A: TArray<string>:= GetSources(Fx, Db, Fx.P('owned\uUnowned.pas'));
    FRec.Add(ID_A1, Length(A) >= 1, 'sources=[' + string.Join(',', A) + ']');
    FRec.Add(ID_A2, AllEqual(A, 'drag-lint'));
    var B: TArray<string>:= GetSources(Fx, Db, Fx.P('loose\uUnowned.pas'));
    FRec.Add(ID_B1, Length(B) >= 1, 'sources=[' + string.Join(',', B) + ']');
    FRec.Add(ID_B2, AllEqual(B, 'drag-lint (unowned)'));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspUnownedLabelGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspUnownedLabelGuardTest.T1LspUnownedLabelGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspUnownedLabelGuardCheck', [ID_SETUP, ID_A1, ID_A2, ID_B1, ID_B2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspUnownedLabelGuardTest);

end.