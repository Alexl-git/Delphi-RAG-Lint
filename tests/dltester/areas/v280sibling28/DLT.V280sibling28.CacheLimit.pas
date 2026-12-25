unit DLT.V280sibling28.CacheLimit;

/// <summary>2.8 SIBLING28: the folder of the rule cache keeps the 500 newest entries, none older than 30 days. A new entry
/// starts the sweep, at most one per 10 minutes and one at a time; it says nothing and touches only files with the exact
/// names the engine writes. An entry that serves a lint counts as new again.</summary>
/// <remarks>DRAGLINT_RULE_CACHE_DIR points at a scratch folder and is restored. Category v280sibling28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One cache folder filled by hand, then used by index and lint runs.</summary>
  [TestFixture]
  [Category('v280sibling28')]
  TDLTV280sibling28CacheLimitTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Fills the folder and runs the engine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280sibling28CacheCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils;

const
  CACHE_VAR   = 'DRAGLINT_RULE_CACHE_DIR';
  LOCK_FILE   = 'rules-sweep.lock';
  KEEP        = 500;
  FILLED      = 600;
  OLD_ENTRIES = 5;
  OLD_DAYS    = 40;
  HOUR_AGO    = 60; { minutes }
  UNIT_TEXT   = 'unit uOne;'#10'interface'#10'var'#10'  GOne: Integer;'#10'implementation'#10'end.'#10;
  { one letter, one digit or one ending away from an entry }
  FOREIGN: array[0..8] of string = ('rules-0123456789abcde.json', 'rules-0123456789abcdef0.json', 'rules-0123456789abcdeg.json',
    'rules-0123456789ABCDEF.json', 'rules-0123456789abcdef.json.bak', 'rules-0123456789abcdef.json.tmp-x', 'my-rules-0123456789abcdef.json',
    'context-defaults.json', 'copies-0123456789abcdef01234567.seed');
  OLD_TMP     = 'rules-0123456789abcdef.json.tmp-77';
  NEW_TMP     = 'rules-0123456789abcdef.json.tmp-78';
  IDS: array[0..9] of string = ('indexed', 'limit_kept', 'newest_kept_oldest_gone', 'old_temp_gone', 'foreign_names_kept', 'says_nothing',
    'no_second_sweep_at_once', 'locked_folder_is_left', 'next_sweep_runs', 'used_entry_is_new_again');

function EntryCount(const ADir: string): Integer;
begin
  Result:= 0;
  var Entry: TRegEx:= TRegEx.Create('^rules-[0-9a-f]{16}\.json$');
  for var Path: string in TDirectory.GetFiles(ADir) do
    if Entry.IsMatch(ExtractFileName(Path)) then Inc(Result);
end;

procedure Fill(const ADir: string);
begin
  TDirectory.CreateDirectory(ADir);
  var Put: TProc<string, TDateTime>:= procedure(pName: string; pTime: TDateTime)
    begin
      TFile.WriteAllText(TPath.Combine(ADir, pName), '{}');
      TFile.SetLastWriteTime(TPath.Combine(ADir, pName), pTime);
    end;
  for var I: Integer:= 1 to FILLED do Put(Format('rules-%.16x.json', [I]).ToLower, IncMinute(Now, -I));
  for var I: Integer:= 1 to OLD_ENTRIES do Put(Format('rules-f%.15x.json', [I]).ToLower, IncDay(Now, -OLD_DAYS));
  for var Name: string in FOREIGN do Put(Name, IncDay(Now, -OLD_DAYS));
  Put(OLD_TMP, IncDay(Now, -2));
  Put(NEW_TMP, Now);
end;

procedure Run(ARec: TC4Rec; AFx: TC4Fx; const ADir: string);
begin
  AFx.Put('src\uOne.pas', UNIT_TEXT);
  AFx.Put('src\One.dpr', 'program One;'#10'uses'#10'  uOne in ''uOne.pas'';'#10'begin'#10'end.'#10);
  Fill(ADir);
  var Index: TFunc<string, TC4Res>:= function(pDb: string): TC4Res
    begin
      Result:= AFx.Run(['index', '--project', AFx.P('src\One.dpr'), '--db', AFx.P(pDb), '--library-db', 'none']);
    end;
  var LockPath: string:= TPath.Combine(ADir, LOCK_FILE);

  var R: TC4Res:= Index('one.sqlite');
  ARec.Add('indexed', (R.Code = 0) and ContainsText(R.Out, 'rule-cache: warmed'), R.Out);
  ARec.Add('limit_kept', EntryCount(ADir) = KEEP, IntToStr(EntryCount(ADir)));
  ARec.Add('newest_kept_oldest_gone', TFile.Exists(TPath.Combine(ADir, 'rules-0000000000000001.json')) and
    not TFile.Exists(TPath.Combine(ADir, Format('rules-%.16x.json', [FILLED]).ToLower)) and
    not TFile.Exists(TPath.Combine(ADir, 'rules-f000000000000001.json')), 'wrong entries');
  ARec.Add('old_temp_gone', not TFile.Exists(TPath.Combine(ADir, OLD_TMP)) and TFile.Exists(TPath.Combine(ADir, NEW_TMP)), 'temp files');
  var Lost: TArray<string>:= [];
  for var Name: string in FOREIGN do
    if not TFile.Exists(TPath.Combine(ADir, Name)) then Lost:= Lost + [Name];
  ARec.Add('foreign_names_kept', Length(Lost) = 0, string.Join(' ', Lost));
  ARec.Add('says_nothing', not ContainsText(R.Out, 'sweep') and not ContainsText(R.Out, 'deleted'), R.Out);

  Index('two.sqlite');
  ARec.Add('no_second_sweep_at_once', EntryCount(ADir) = KEEP + 1, IntToStr(EntryCount(ADir)));
  if TFile.Exists(LockPath) then TFile.SetLastWriteTime(LockPath, IncMinute(Now, -HOUR_AGO));
  var Lock: TFileStream:= TFileStream.Create(LockPath, (if TFile.Exists(LockPath) then fmOpenReadWrite else fmCreate) or fmShareExclusive);
  try
    R:= Index('three.sqlite');
    ARec.Add('locked_folder_is_left', (R.Code = 0) and (EntryCount(ADir) = KEEP + 2), IntToStr(EntryCount(ADir)) + ' ' + R.Out);
  finally
    Lock.Free;
  end;
  TFile.SetLastWriteTime(LockPath, IncMinute(Now, -HOUR_AGO));
  Index('four.sqlite');
  ARec.Add('next_sweep_runs', EntryCount(ADir) = KEEP, IntToStr(EntryCount(ADir)));

  { the entries the engine wrote are the ones that are larger than the filler }
  var Written: TArray<string>:= nil;
  for var Path: string in TDirectory.GetFiles(ADir, 'rules-*.json') do
    if TFile.GetSize(Path) > Length('{}') then
    begin
      Written:= Written + [Path];
      TFile.SetLastWriteTime(Path, IncDay(Now, -2));
    end;
  AFx.Run(['lint', AFx.P('src\uOne.pas'), '--db', AFx.P('one.sqlite'), '--library-db', 'none']);
  var Fresh: Integer:= 0;
  for var Path: string in Written do
    if TFile.GetLastWriteTime(Path) > IncDay(Now, -1) then Inc(Fresh);
  ARec.Add('used_entry_is_new_again', (Length(Written) = 4) and (Fresh = 1), Format('%d of %d', [Fresh, Length(Written)]));
end;

procedure TDLTV280sibling28CacheLimitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280sibling28cache');
  var Old: string:= GetEnvironmentVariable(CACHE_VAR);
  try
    SetEnvironmentVariable(CACHE_VAR, PChar(Fx.P('cache')));
    Run(FRec, Fx, Fx.P('cache'));
  finally
    SetEnvironmentVariable(CACHE_VAR, if Old = '' then nil else PChar(Old));
    Fx.Free;
  end;
end;

procedure TDLTV280sibling28CacheLimitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280sibling28CacheLimitTest.V280sibling28CacheCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280sibling28CacheCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV280sibling28CacheLimitTest);

end.
