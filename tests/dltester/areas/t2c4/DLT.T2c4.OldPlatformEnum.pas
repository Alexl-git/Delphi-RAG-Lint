unit DLT.T2c4.OldPlatformEnum;

/// <summary>`convert-apply --old-platform-db` maps enum members that today's platform enum lost (pcrSQLWait) and enums only
/// the old platform declares (gcoWait), by member name never by ordinal; explicit `#migrate` member lines win; the old index
/// never answers for a TARGET and is never written; a missing old-platform index is refused (exit 2); the capability is
/// advertised.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_old_platform_enum.ps1 (24 checks -> 24 tests, same expectations; the
/// fixture folder tests\autotest\fixtures\migrate_old_platform is copied to a scratch folder and indexed twice: the old
/// platform alone, and today's platform + the application). The runs happen once, in order, in the fixture set-up.
/// Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_old_platform_enum.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4OldPlatformEnumTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Copies, moves and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure OldPlatformEnumCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON;

/// <summary>Number of items that map pFrom to pTo (the To value must be present).</summary>
function Applied(const pItems: TArray<TJSONObject>; const pFrom, pTo: string): Integer;
begin
  Result:= 0;
  for var It: TJSONObject in pItems do
    if SameText(C4Str(It, 'path'), pFrom) and (It.FindValue('value') <> nil) and SameText(C4Str(It, 'value'), pTo) then
      Inc(Result);
end;

/// <summary>Timestamp and size of a file as one string; empty when the file does not exist.</summary>
function FileStamp(const pFile: string): string;
begin
  Result:= '';
  if TFile.Exists(pFile) then
    Result:= FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pFile)) + '/' + IntToStr(TFile.GetSize(pFile));
end;

/// <summary>Items rendered as path->value@line for a failure message.</summary>
function Show(const pItems: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var It: TJSONObject in pItems do
    Result:= Result + (if Result = '' then '' else ', ') + C4Str(It, 'path') + '->' + C4Str(It, 'value') + '@' + C4Str(It, 'line');
end;

/// <summary>Items rendered as line: text for a failure message.</summary>
function Texts(const pItems: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var It: TJSONObject in pItems do
    Result:= Result + (if Result = '' then '' else ' | ') + C4Str(It, 'line') + ': ' + C4Str(It, 'text');
end;

/// <summary>Number of items with line > 0 (pPositive) or line = 0 whose text matches a pattern.</summary>
function CountText(const pItems: TArray<TJSONObject>; pPositive: Boolean; const pPattern: string): Integer;
begin
  Result:= 0;
  for var It: TJSONObject in pItems do
    if ((C4Int(It, 'line') > 0) = pPositive) and C4Rx(C4Str(It, 'text'), pPattern) then
      Inc(Result);
end;

procedure TDLT2c4OldPlatformEnumTest.SetupFixture;  // dl:ok cyclomatic-complexity@0151 -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4oldplat');
  try
    Fx.CopyFixture('tests\autotest\fixtures\migrate_old_platform');
    var OldDb: string:= Fx.P('old.sqlite');
    var Db: string:= Fx.P('fx.sqlite');
    // two index roots: the old platform alone, and today's platform + the application
    TDirectory.Move(Fx.P('old'), Fx.P('oldplat'));
    Fx.Index(Fx.P('oldplat'), OldDb);
    TDirectory.CreateDirectory(Fx.P('project'));
    TDirectory.Move(Fx.P('cur'), Fx.P('project\cur'));
    TDirectory.Move(Fx.P('app'), Fx.P('project\app'));
    Fx.Index(Fx.P('project'), Db);
    var Unit_: string:= Fx.P('project\app\EnumUser.pas');
    var Orig: TBytes:= TFile.ReadAllBytes(Unit_);
    FRec.Add('V', TFile.Exists(OldDb) and TFile.Exists(Db));

    // ---- positive control: no flag
    var R: TC4Res:= Fx.Apply(Unit_, Fx.P('enum.rules'), ['--format', 'json']);
    var Ma: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-applied');
    var Mc: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-check');
    FRec.Add('C1', (R.Code = 0) and (R.J <> nil), R.Out);
    FRec.Add('C2', (Applied(Ma, 'pcrDefault', 'ncrDefault') = 1) and (Applied(Ma, 'pcrAdded', 'ncrAdded') = 1) and (Applied(Ma, 'pcrDefault', 'ncrNone') = 0), Show(Ma));
    var Gap: Integer:= 0;
    for var It: TJSONObject in Ma + Mc do
      if SameText(C4Str(It, 'path'), 'pcrSQLWait') or C4Rx(C4Str(It, 'text'), 'pcrSQLWait') then
        Inc(Gap);
    FRec.Add('C3', Gap = 0, Show(Ma));
    FRec.Add('C4', (CountText(Mc, False, 'TGoneCursor resolves in no supplied index') = 1) and (Applied(Ma, 'gcoWait', 'ngnWait') = 0), Texts(Mc));

    // ---- the flag: dry run
    var Stamp: string:= FileStamp(OldDb);
    R:= Fx.Apply(Unit_, Fx.P('enum.rules'), ['--old-platform-db', OldDb, '--format', 'json']);
    Ma:= C4Kinds(R.J, 'migrate-applied');
    Mc:= C4Kinds(R.J, 'migrate-check');
    FRec.Add('F1', (R.Code = 0) and (R.J <> nil), R.Out);
    FRec.Add('F2', Applied(Ma, 'pcrSQLWait', 'ncrSQLWait') = 1, Show(Ma));
    var NNone: Integer:= 0;
    for var It: TJSONObject in Ma do
      if SameText(C4Str(It, 'value'), 'ncrNone') then
        Inc(NNone);
    FRec.Add('F3', (Applied(Ma, 'pcrDefault', 'ncrDefault') = 1) and (Applied(Ma, 'pcrHourGlass', 'ncrHourGlass') = 1) and (NNone = 0), Show(Ma));
    FRec.Add('F4', Applied(Ma, 'pcrAdded', 'ncrAdded') = 1, Show(Ma));
    FRec.Add('F5', Applied(Ma, 'gcoWait', 'ngnWait') = 1, Show(Ma));
    var NOther: Integer:= 0;
    for var It: TJSONObject in Mc do
      if (C4Int(It, 'line') > 0) and C4Rx(C4Str(It, 'text'), 'pcrOther') and C4Rx(C4Str(It, 'text'), 'no counterpart') and
        C4Rx(C4Str(It, 'text'), '#migrate pcrOther -> <member>') then
        Inc(NOther);
    FRec.Add('F6', (NOther = 1) and (Applied(Ma, 'pcrOther', '') = 0), Texts(Mc));
    var NOnly: Integer:= 0;
    for var It: TJSONObject in Ma do
      if SameText(C4Str(It, 'value'), 'TOnlyInOld') then
        Inc(NOnly);
    FRec.Add('F7', (CountText(Mc, True, 'TStuckOld') >= 1) and (CountText(Mc, False, 'TOnlyInOld resolves in no supplied index') = 1) and (NOnly = 0), Texts(Mc));
    var NGone: Integer:= 0;
    for var It: TJSONObject in Mc do
      if C4Rx(C4Str(It, 'text'), 'TGoneCursor resolves in no supplied index') then
        Inc(NGone);
    FRec.Add('F8', NGone = 0, Texts(Mc));

    // ---- explicit member lines beat the name match
    R:= Fx.Apply(Unit_, Fx.P('explicit.rules'), ['--old-platform-db', OldDb, '--format', 'json']);
    Ma:= C4Kinds(R.J, 'migrate-applied');
    Mc:= C4Kinds(R.J, 'migrate-check');
    FRec.Add('E1', (Applied(Ma, 'pcrOther', 'ncrNone') = 1) and (Applied(Ma, 'pcrSQLWait', 'ncrHourGlass') = 1) and (Applied(Ma, 'pcrSQLWait', 'ncrSQLWait') = 0), Show(Ma));
    var NCp: Integer:= 0;
    for var It: TJSONObject in Mc do
      if C4Rx(C4Str(It, 'text'), 'no counterpart') then
        Inc(NCp);
    FRec.Add('E2', NCp = 0, Texts(Mc));

    // ---- the bytes
    R:= Fx.Apply(Unit_, Fx.P('enum.rules'), ['--old-platform-db', OldDb, '--apply', '--no-backup', '--no-reindex']);
    var T: string:= TFile.ReadAllText(Unit_, TEncoding.ASCII);
    FRec.Add('A1', R.Code = 0, R.Out);
    FRec.Add('A2', T.Contains('C:= ncrDefault;') and T.Contains('C:= ncrHourGlass;') and T.Contains('C:= ncrSQLWait;') and T.Contains('C:= ncrAdded;') and T.Contains('G:= ngnWait;'), T);
    FRec.Add('A3', T.Contains('C:= pcrOther;') and T.Contains('S: TStuckOld;'), T);
    FRec.Add('A4', T.Contains('{ pcrDefault stays in this comment }'), T);
    FRec.Add('A5', C4Rx(T, '\bCurPlat\b') and not C4Rx(T, '\bOldPlatDb\b'), T);
    FRec.Add('A6', FileStamp(OldDb) = Stamp);

    // ---- refusals and the gate
    TFile.WriteAllBytes(Unit_, Orig);
    R:= Fx.Apply(Unit_, Fx.P('enum.rules'), ['--old-platform-db', Fx.P('nosuch.sqlite'), '--apply', '--no-backup', '--no-reindex']);
    FRec.Add('R1', (R.Code = 2) and C4Rx(R.Out, '--old-platform-db'), R.Out);
    FRec.Add('R2', TFile.ReadAllText(Unit_, TEncoding.ASCII).Contains('C:= pcrSQLWait;'));
    R:= Fx.Run(['info', '--json', '--db', Db]);
    FRec.Add('G1', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.old_platform_enum_map'), Copy(R.Out, 1, 300));  // dl:ok large-magic-number@c869, magic-literal@c869 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4OldPlatformEnumTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4OldPlatformEnumTest.OldPlatformEnumCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('OldPlatformEnumCheck', ['V', 'C1', 'C2', 'C3', 'C4', 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'E1', 'E2',
    'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'R1', 'R2', 'G1']);
  TDUnitX.RegisterTestFixture(TDLT2c4OldPlatformEnumTest);

end.