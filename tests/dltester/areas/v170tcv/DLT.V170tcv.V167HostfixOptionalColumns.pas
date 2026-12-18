unit DLT.V170tcv.V167HostfixOptionalColumns;

/// <summary>Twin of run_v167_HOSTFIX_optional_columns.ps1 (1.67 HOSTFIX): the field-by-name-in-loop autofix hoisted FieldByName on CONDITIONAL columns out of their guarded reads, so an older DB raised "Field '&lt;x&gt;' not found" (exit 3). A copy of the fixture index that loses unit_uses.origin_path / include_line (the pre-N-06 shape) must still answer `query unit-usage --unit PhU` (FindUsersOfUnit) and `find-unit --name UProc --in PhA.pas` (GetUnitUsesForFile).</summary>
/// <remarks>Check for check with the runner (6 checks: index, two controls on the full index, the copy lost the columns, two verbs on the copy). The runner's DlSqlite DROP COLUMN is FireDAC SQLite on the scratch copy. The fixture tests\autotest\fixtures\v1511-INC2 is copied into the scratch folder; engine calls are TT3.Go on the hermetic engine copy, as the runner's Get-HermeticEngine. Category V170tcv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_HOSTFIX_optional_columns.ps1 twin.</summary>
  [TestFixture]
  [Category('V170tcv')]
  TDLV170tcvV167HostfixOptionalColumnsTest = class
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
    procedure T1HostfixOptionalColumnsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common;

const
  IdIndex = 'index exit 0';
  IdCtl1 = 'control: unit-usage on the full index lists PhA';
  IdCtl2 = 'control: find-unit on the full index answers';
  IdLost = 'the copy lost unit_uses.origin_path / include_line';
  IdUsers = 'FindUsersOfUnit: unit-usage on the copy answers (no Field not found)';
  IdUses = 'GetUnitUsesForFile: find-unit on the copy answers (no Field not found)';
  FixtureRel = 'tests\autotest\fixtures\v1511-INC2';

procedure DropOptionalColumns(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('DROP INDEX IF EXISTS idx_unit_uses_origin');
    C.ExecSQL('ALTER TABLE unit_uses DROP COLUMN origin_path');
    C.ExecSQL('ALTER TABLE unit_uses DROP COLUMN include_line');
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLV170tcvV167HostfixOptionalColumnsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170tcv-hostfix');
  try
    Fx.CopyFixture(FixtureRel, 'fx');
    var FxDir: string:= Fx.P('fx');
    var PhA: string:= TPath.Combine(FxDir, 'PhA.pas');
    var Db: string:= Fx.P('full.sqlite');
    var R: TDLProcResult:= TT3.Go(Fx, ['index', FxDir, '--db', Db], True);
    FRec.Add(IdIndex, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));

    R:= TT3.Go(Fx, ['query', 'unit-usage', '--unit', 'PhU', '--db', Db], True);
    FRec.Add(IdCtl1, (R.ExitCode = 0) and TRegEx.IsMatch(R.Both, 'PhA\.pas', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['find-unit', '--name', 'UProc', '--in', PhA, '--db', Db], True);
    FRec.Add(IdCtl2, (R.ExitCode = 0) and TRegEx.IsMatch(R.Both, 'PhU', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode));

    var Old: string:= Fx.P('no-origin-cols.sqlite');
    TFile.Copy(Db, Old);
    var Dropped: Boolean:= True;
    try
      DropOptionalColumns(Old);
    except
      on E: Exception do
      begin
        Dropped:= False;
        FRec.Add(IdLost, False, E.Message);
      end;
    end;
    if Dropped then
      FRec.Add(IdLost, True);

    R:= TT3.Go(Fx, ['query', 'unit-usage', '--unit', 'PhU', '--db', Old], True);
    FRec.Add(IdUsers, (R.ExitCode = 0) and not TRegEx.IsMatch(R.Both, 'not found', [roIgnoreCase]) and TRegEx.IsMatch(R.Both, 'PhA\.pas', [roIgnoreCase]),
      'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
    R:= TT3.Go(Fx, ['find-unit', '--name', 'UProc', '--in', PhA, '--db', Old], True);
    FRec.Add(IdUses, (R.ExitCode = 0) and not TRegEx.IsMatch(R.Both, 'not found', [roIgnoreCase]) and TRegEx.IsMatch(R.Both, 'PhU', [roIgnoreCase]),
      'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcvV167HostfixOptionalColumnsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcvV167HostfixOptionalColumnsTest.T1HostfixOptionalColumnsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HostfixOptionalColumnsCheck', [IdIndex, IdCtl1, IdCtl2, IdLost, IdUsers, IdUses]);
  TDUnitX.RegisterTestFixture(TDLV170tcvV167HostfixOptionalColumnsTest);

end.
