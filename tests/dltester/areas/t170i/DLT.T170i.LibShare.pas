unit DLT.T170i.LibShare;

/// <summary>Twin of run_v168_LIBSHARE.ps1 (1.68 LIBSHARE): a library index whose file carries the ReadOnly attribute is read without one write. Six verbs
/// (index --project, lint, lint-all, query, find-unit, context) each run with the fixture library as --library-db (or a second --db); after EACH verb
/// no -wal / -shm / -journal sits beside the library, its length and mtime are unchanged and it is still ReadOnly; index names the library as attached,
/// query and find-unit answer from it; four positive controls show the probes can fail (a planted -wal, a touched copy, and query / find-unit without
/// the library do not answer from it).</summary>
/// <remarks>All 39 checks of the runner's default (fixture-library) mode, one test case each (the ids are the runner's messages). The runner's -Library
/// option (run against an existing shared library) is an ad-hoc mode and is not twinned. Only a scratch folder is written; the ReadOnly attribute is
/// cleared before it is dropped. Category t170i.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v168_LIBSHARE.ps1 twin.</summary>
  [TestFixture]
  [Category('t170i')]
  TDLT170iLibShareTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LibShareCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170i.Common;

const
  CBad = 'readonly database|read-only database|unable to open|disk I/O|database is locked|library-db skipped|failed to open library';
  CUnitFound = 'place=library|"LibTypes" is already in the uses clause';
  CSym = 'TLibCls';
  CV1 = 0;
  CV4 = 3;
  CV5 = 4;

function SideFiles(const pPath: string): string;
begin
  Result:= '';
  for var S: string in ['-wal', '-shm', '-journal'] do
    if TFile.Exists(pPath + S) then
      Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(pPath + S);
end;

function Stamp(const pPath: string): string;
begin
  var A: WIN32_FILE_ATTRIBUTE_DATA;
  Result:= '';
  if GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @A) then
    Result:= Format('%d|%d|%d', [A.nFileSizeLow, A.ftLastWriteTime.dwHighDateTime, A.ftLastWriteTime.dwLowDateTime]);
end;

function IsRo(const pPath: string): Boolean;
begin
  Result:= TFileAttribute.faReadOnly in TFile.GetAttributes(pPath);
end;

procedure SetRo(const pPath: string; pOn: Boolean);
begin
  TFile.SetAttributes(pPath, (if pOn then [TFileAttribute.faReadOnly] else [TFileAttribute.faNormal]));
end;

procedure TDLT170iLibShareTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1LibShareCheck');
  var Work: string:= TDLWorkDir.New('libshare');
  var Lib: string:= TPath.Combine(Work, 'lib\library-Win64.sqlite');
  try
    var Exe: string:= TT3.Exe;
    var Rc: string:= TPath.Combine(Work, 'rc');
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\refactor\redcastlib'), '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(Rc, F.Substring(TDLPaths.Repo('tests\fixtures\refactor\redcastlib').Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
    TDirectory.CreateDirectory(ExtractFileDir(Lib));
    var R: TDLProcResult:= TI17.Eng(Exe, ['index', TPath.Combine(Rc, 'lib'), '--db', Lib, '--library-db', 'none'], Work);
    FRec.Add('SANITY: fixture library indexed', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    SetRo(Lib, True);
    var Pre: string:= SideFiles(Lib);
    FRec.Add('SANITY: no side file beside the library before the run', Pre = '', Pre);
    var Stamp0: string:= Stamp(Lib);
    var Db: string:= TPath.Combine(Work, 'p.sqlite');
    var Unit_: string:= TPath.Combine(Rc, 'RcLibUse.pas');
    var Ids: TArray<string>:= ['V1 index --project', 'V2 lint', 'V3 lint-all', 'V4 query', 'V5 find-unit', 'V6 context'];
    var Oks: TArray<string>:= ['0', '0,1', '0,1', '0', '0', '0'];
    var Argvs: TArray<TArray<string>>:= [
      ['index', '--project', TPath.Combine(Rc, 'RcLib.dproj'), '--db', Db, '--library-db', Lib],
      ['lint', Unit_, '--db', Db, '--library-db', Lib],
      ['lint-all', '--db', Db, '--library-db', Lib, '--output', TPath.Combine(Work, 'lint-all.txt')],
      ['query', '--name', CSym, '--exact', '--db', Db, '--db', Lib],
      ['find-unit', '--name', CSym, '--in', Unit_, '--db', Db, '--db', Lib],
      ['context', '--task', 'modify RcLibUse.VarArg', '--db', Db, '--library-db', Lib, '--format', 'md']];
    for var I: Integer:= 0 to High(Ids) do
    begin
      var Id: string:= Ids[I];
      R:= TI17.Eng(Exe, Argvs[I], Work);
      var Txt: string:= R.Both;
      var OkList: TArray<string>:= Oks[I].Split([',']);
      var ExitOk: Boolean:= False;
      for var S: string in OkList do
        if StrToInt(S) = R.ExitCode then
          ExitOk:= True;
      FRec.Add(Id + ': exit in (' + Oks[I] + ')', ExitOk, 'exit=' + IntToStr(R.ExitCode));
      var Hit: string:= '';
      if S8Match(Txt, CBad) then
        Hit:= 'matched';
      FRec.Add(Id + ': no open/write error', Hit = '', Hit);
      var Side: string:= SideFiles(Lib);
      FRec.Add(Id + ': no -wal / -shm / -journal beside the library', Side = '', Side);
      FRec.Add(Id + ': library length + mtime unchanged', Stamp(Lib) = Stamp0, Stamp(Lib));
      FRec.Add(Id + ': library still ReadOnly', IsRo(Lib));
      case I of
        CV1: FRec.Add('V1: the library is attached', Txt.Contains('+ library-db ' + Lib));
        CV4: FRec.Add('V4: ' + CSym + ' answered from the library', S8Match(Txt, CSym + '\b.*place=library'));
        CV5: FRec.Add('V5: the declaring unit comes from the library', S8Match(Txt, CUnitFound), Txt.Trim);
      end;
    end;
    // Positive controls: the probes above can fail.
    var Ctl: string:= TPath.Combine(Work, 'ctl\copy.sqlite');
    TDirectory.CreateDirectory(ExtractFileDir(Ctl));
    TFile.Copy(Lib, Ctl);
    SetRo(Ctl, False);
    TFile.WriteAllBytes(Ctl + '-wal', []);
    var P1: string:= SideFiles(Ctl);
    FRec.Add('P1 positive control: a planted -wal is seen by the side-file probe', P1.Contains('copy.sqlite-wal'), P1);
    var C0: string:= Stamp(Ctl);
    TFile.SetLastWriteTime(Ctl, Now);
    FRec.Add('P2 positive control: a touched copy is seen by the mtime probe', Stamp(Ctl) <> C0);
    R:= TI17.Eng(Exe, ['query', '--name', CSym, '--exact', '--db', Db], Work);
    FRec.Add('P3 positive control: without the library ' + CSym + ' is not answered place=library', not S8Match(R.Both, CSym + '\b.*place=library'));
    R:= TI17.Eng(Exe, ['find-unit', '--name', CSym, '--in', Unit_, '--db', Db], Work);
    FRec.Add('P4 positive control: without the library find-unit does not resolve it', not S8Match(R.Both, CUnitFound), R.Both.Trim);
  finally
    if TFile.Exists(Lib) then
      SetRo(Lib, False);
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170iLibShareTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170iLibShareTest.T1LibShareCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['SANITY: fixture library indexed', 'SANITY: no side file beside the library before the run'];
  var Verbs: TArray<string>:= ['V1 index --project', 'V2 lint', 'V3 lint-all', 'V4 query', 'V5 find-unit', 'V6 context'];
  var Oks: TArray<string>:= ['0', '0,1', '0,1', '0', '0', '0'];
  for var I: Integer:= 0 to High(Verbs) do
  begin
    Ids:= Ids + [Verbs[I] + ': exit in (' + Oks[I] + ')', Verbs[I] + ': no open/write error', Verbs[I] + ': no -wal / -shm / -journal beside the library',
      Verbs[I] + ': library length + mtime unchanged', Verbs[I] + ': library still ReadOnly'];
    case I of
      CV1: Ids:= Ids + ['V1: the library is attached'];
      CV4: Ids:= Ids + ['V4: ' + CSym + ' answered from the library'];
      CV5: Ids:= Ids + ['V5: the declaring unit comes from the library'];
    end;
  end;
  Ids:= Ids + ['P1 positive control: a planted -wal is seen by the side-file probe', 'P2 positive control: a touched copy is seen by the mtime probe',
    'P3 positive control: without the library ' + CSym + ' is not answered place=library', 'P4 positive control: without the library find-unit does not resolve it'];
  TC4Registry.Add('T1LibShareCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170iLibShareTest);

end.
