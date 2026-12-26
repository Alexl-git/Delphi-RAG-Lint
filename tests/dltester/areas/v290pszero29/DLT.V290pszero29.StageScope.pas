unit DLT.V290pszero29.StageScope;

/// <summary>build\stage-engine.ps1 splats $StandDownScope into the engine's stand-down verb. The one assignment line of the real
/// script always names the target folder (--exe-dir), plus --db with a database; a splatted scalar string would reach the
/// engine character by character.</summary>
/// <remarks>Twin of tests\autotest\run_stage_engine_scope_guard.ps1: 5 checks = 5 tests, the same labels. The line is read from
/// the script and evaluated by PowerShell, because splatting is what is tested; two controls evaluate the two retired
/// forms. Category v290pszero29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_engine_scope_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29StageScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Evaluates the real line and the two retired forms once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29StageScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V290pszero29.Common;

const
  PWSH = 'pwsh.exe';
  ID_ONE = 'one assignment line';
  ID_DEFAULT = 'default scope is the target folder';
  ID_DB = 'with a db the scope is the target folder and --db <file>';
  ID_SPLAT = 'POSITIVE CONTROL: retired form splats char by char';
  ID_UNSCOPED = 'POSITIVE CONTROL: the retired unscoped default is caught';
  TARGET_DIR = 'C:\some folder\bin';
  DB_NAME = 'X.sqlite';
  OLD_SPLAT = '$StandDownScope = if ($StandDownDb) { @(''--db'', $StandDownDb) } else { @(''--all'') }';
  OLD_UNSCOPED = '$StandDownScope = @(if ($StandDownDb) { ''--db''; $StandDownDb } else { @() })';
  SCOPE_ARGS = 2;
  SCOPE_DB_ARGS = 4;

{ The question: what a command gets from @StandDownScope after pLine. }
function SplatCall(const pLine, pDb: string): string;
begin
  Result:= '$StandDownDb = ' + TPsSubject.Quote(pDb) + '; $Target = ' + TPsSubject.Quote(TARGET_DIR + '\engine.exe') + '; ' + pLine +
    '; & { $args } @StandDownScope';
end;

function IsScoped(const pAnswer: TPsAnswer): Boolean;
begin
  Result:= (Length(pAnswer.Values) >= SCOPE_ARGS) and SameText(pAnswer.Item(0), '--exe-dir') and SameText(pAnswer.Item(1), TARGET_DIR);
end;

procedure TDLPz29StageScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('pz29scope');
  try
    var Found: TArray<string>:= nil;
    for var L: string in TFile.ReadAllLines(TDLPaths.Repo('build\stage-engine.ps1')) do
      if TPsSubject.Match(L, '^\$StandDownScope\s*=') then
        Found:= Found + [L];
    FRec.Add(ID_ONE, Length(Found) = 1, 'found ' + IntToStr(Length(Found)));
    var Line: string:= if Found = nil then 'throw ''no assignment line''' else Found[0];
    var A: TArray<TPsAnswer>:= TPsSubject.Ask(PWSH, Work, '', [SplatCall(Line, ''), SplatCall(Line, DB_NAME), SplatCall(OLD_SPLAT, ''), SplatCall(OLD_UNSCOPED, '')]);
    FRec.Add(ID_DEFAULT, (Length(A[0].Values) = SCOPE_ARGS) and IsScoped(A[0]), A[0].Text);
    FRec.Add(ID_DB, (Length(A[1].Values) = SCOPE_DB_ARGS) and IsScoped(A[1]) and SameText(A[1].Item(SCOPE_ARGS), '--db') and
      SameText(A[1].Item(SCOPE_ARGS + 1), DB_NAME), A[1].Text);
    FRec.Add(ID_SPLAT, Length(A[2].Values) > 1, A[2].Text);
    FRec.Add(ID_UNSCOPED, (A[3].Error = '') and not IsScoped(A[3]), A[3].Text);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPz29StageScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29StageScopeTest.Pz29StageScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29StageScopeCheck', [ID_ONE, ID_DEFAULT, ID_DB, ID_SPLAT, ID_UNSCOPED]);
  TDUnitX.RegisterTestFixture(TDLPz29StageScopeTest);

end.
