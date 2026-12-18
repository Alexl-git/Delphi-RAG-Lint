unit DLT.T170f.HbLogin;

/// <summary>Twin of run_v168_HBLOGIN.ps1 (1.68 lane HB-LOGIN, competitor row G-67): a modal login form shown before Application.Run. Part L:
/// `happens-before --preset before-login --a call:uCfg.LoadConfig` over eight fixture programs that differ by one construct (YES / MAY / NO verdicts, B
/// sites, exit codes); part H: the handler-order heuristic of `check-init` / `happens-before` sees a pump inside a routine the prefix calls; part T: the help
/// names the preset.</summary>
/// <remarks>All checks of the runner, one test case each (the ids are the runner's messages, in its order). The runner's -BaseExe checks (BASE L1 / H1) run
/// only on request and are not part of a default run. Fixtures are copied from tests\fixtures\v168-hblogin into a scratch folder; every index is a scratch DB.
/// Category t170f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v168_HBLOGIN.ps1 twin.</summary>
  [TestFixture]
  [Category('t170f')]
  TDLT170fHbLoginTest = class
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
    procedure T1HbLoginCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170f.Common;

const
  CTimeoutMs = 600000;
  CBtnGo = 'hlMain.TMainForm.btnGoClick';
  CShowModalLine = 25;
  CDirectLine = 16;
  CUsageExit = 2;
  CIds: array of string = [
    'L1 LoadConfig; DoLogin -> ShowLogin -> ShowModal',
    'L1b the answer names the preset, B = app-modal:* with ONE site: the ShowModal in uLogin.TLoginBox.ShowLogin',
    'L2 DoLogin; LoadConfig (twin of L1, swapped): not YES',
    'L2b the why says the order solve saw A only after the pump',
    'L3 if .. then LoadConfig; DoLogin (twin of L1, conditional)',
    'L4 DoLogin calls LoadConfig before ShowLogin',
    'L5 LoadConfig; LoginForm.ShowModal in the program block',
    'L5b the B site is the ShowModal line of the program block',
    'L5c LoginForm.ShowModal; LoadConfig (twin of L5, swapped)',
    'L6 no modal login before Application.Run: nothing to judge',
    'L7 before-login without --a -> exit 2',
    'L8 before-login with --b -> exit 2',
    'L9 the event app-modal:<program> by name',
    'L10 app-modal: of a program the index does not hold -> exit 2',
    'L11 control: before-app-run on login-no is still YES (the presets ask different questions)',
    'H1 check-init: btnGoClick can run inside the login pump: MAY-BE-UNSET unordered-root',
    'H1b the why names ShowModal and the routine chain from the program block',
    'H2 positive control: DoLogin pumps nothing: SET relied-on-handler-order',
    'H3 happens-before write: -> read: across the login pump is not YES',
    'H4 positive control: the same without a pump is YES',
    'T1 --help names the preset before-login and the event app-modal:'];

function SiteText(pSites: TJSONArray): string;
begin
  Result:= '';
  if pSites <> nil then
    for var S: TJSONValue in pSites do
      Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(TD170f.Str(S, 'file')) + ':' + TD170f.Str(S, 'line');
end;

function SiteLine(pSites: TJSONArray; pIdx: Integer): Integer;
begin
  Result:= -1;
  if (pSites <> nil) and (pIdx < pSites.Count) then
    Result:= (pSites.Items[pIdx] as TJSONObject).GetValue<Integer>('line', -1);
end;

function SiteFile(pSites: TJSONArray; pIdx: Integer): string;
begin
  Result:= '';
  if (pSites <> nil) and (pIdx < pSites.Count) then
    Result:= ExtractFileName(TD170f.Str(pSites.Items[pIdx], 'file'));
end;

function BSites(const pAns: TD170fAns): TJSONArray;
begin
  Result:= nil;
  if (pAns.J is TJSONObject) and (TJSONObject(pAns.J).GetValue('b') is TJSONObject) then
    Result:= TJSONObject(TJSONObject(pAns.J).GetValue('b')).GetValue('sites') as TJSONArray;
end;

function VerdictOk(const pAns: TD170fAns; const pVerdict, pReason: string): Boolean;
begin
  var V: string:= (if pAns.J <> nil then TD170f.Str(pAns.J, 'verdict') else '(no JSON)');
  var WantRc: Integer:= (if pVerdict = 'YES' then 0 else 1);
  Result:= (V = pVerdict) and (pAns.Rc = WantRc);
  if pReason <> '' then
    Result:= Result and TD170f.ArrHas(pAns.J, 'reasons', pReason);
end;

procedure TDLT170fHbLoginTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1HbLoginCheck');
  var Work: string:= TDLWorkDir.New('hblog');
  var Keep: TD170fKeep:= TD170fKeep.Create;
  try
    var Exe: string:= TT3.Exe;
    var Ix: TFunc<string, string>:= function(pFolder: string): string
      begin
        var Fx: string:= TPath.Combine(Work, 'fx-' + pFolder);
        TD170f.CopyFiles(TDLPaths.Repo('tests\fixtures\v168-hblogin\' + pFolder), Fx);
        Result:= TPath.Combine(Work, 'hbl-' + pFolder + '.sqlite');
        TDLProcess.Run(Exe, ['index', Fx, '--db', Result], '', CTimeoutMs);
      end;
    var A: TD170fAns;
    // L: --preset before-login
    var L1Db: string:= Ix('login-yes');
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', L1Db, '--json'], Keep);
    FRec.Add(CIds[0], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    var Bs: TJSONArray:= BSites(A);
    var BEvent: string:= '';
    if (A.J is TJSONObject) and (TJSONObject(A.J).GetValue('b') is TJSONObject) then
      BEvent:= TD170f.Str(TJSONObject(A.J).GetValue('b'), 'event');
    var OneSite: Boolean:= (Bs <> nil) and (Bs.Count = 1);
    var Named: Boolean:= (A.J <> nil) and (TD170f.Str(A.J, 'preset') = 'before-login') and (BEvent = 'app-modal:*');
    FRec.Add(CIds[1], Named and OneSite and (SiteFile(Bs, 0) = 'uLogin.pas') and (SiteLine(Bs, 0) = CShowModalLine), 'sites=' + SiteText(Bs));
    var L2Db: string:= Ix('login-no');
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', L2Db, '--json'], Keep);
    FRec.Add(CIds[2], VerdictOk(A, 'MAY', 'a-in-other-routine'), 'rc=' + IntToStr(A.Rc));
    var WhyHits: Integer:= 0;
    var Judged: TJSONArray:= TD170f.Arr(A.J, 'judged');
    if Judged <> nil then
      for var J: TJSONValue in Judged do
        if TD170f.Str(J, 'why').Contains('program-order: a site of A runs only after this site') then
          Inc(WhyHits);
    FRec.Add(CIds[3], WhyHits = 1, 'judged hits=' + IntToStr(WhyHits));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', Ix('login-may'), '--json'], Keep);
    FRec.Add(CIds[4], VerdictOk(A, 'MAY', 'a-in-other-routine'), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', Ix('login-inside'), '--json'], Keep);
    FRec.Add(CIds[5], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', Ix('login-direct'), '--json'], Keep);
    FRec.Add(CIds[6], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    Bs:= BSites(A);
    FRec.Add(CIds[7], (Bs <> nil) and (Bs.Count = 1) and (SiteFile(Bs, 0) = 'LoginDirect.dpr') and (SiteLine(Bs, 0) = CDirectLine), 'sites=' + SiteText(Bs));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', Ix('login-direct-no'), '--json'], Keep);
    FRec.Add(CIds[8], VerdictOk(A, 'NO', 'b-first'), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--db', Ix('no-login'), '--json'], Keep);
    FRec.Add(CIds[9], VerdictOk(A, 'MAY', 'no-b-site'), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--db', L1Db], Keep);
    FRec.Add(CIds[10], (A.Rc = CUsageExit) and A.Err.Contains('--a'), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--b', 'extcall:Random', '--db', L1Db], Keep);
    FRec.Add(CIds[11], A.Rc = CUsageExit, 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--a', 'call:uCfg.LoadConfig', '--b', 'app-modal:LoginYes', '--db', L1Db, '--json'], Keep);
    FRec.Add(CIds[12], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--a', 'call:uCfg.LoadConfig', '--b', 'app-modal:NoSuchProgram', '--db', L1Db], Keep);
    FRec.Add(CIds[13], (A.Rc = CUsageExit) and A.Err.Contains('no program'), 'rc=' + IntToStr(A.Rc));
    A:= TD170f.Ask(['happens-before', '--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig', '--db', L2Db, '--json'], Keep);
    FRec.Add(CIds[14], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    // H: the handler-order heuristic
    var H1Db: string:= Ix('handlers-login');
    var Use: TJSONValue;
    var UseOf: TFunc<TD170fAns, TJSONValue>:= function(pAns: TD170fAns): TJSONValue
      begin
        Result:= nil;
        var UseList: TJSONArray:= TD170f.Arr(pAns.J, 'uses');
        if UseList <> nil then
          for var U: TJSONValue in UseList do
            if TD170f.Str(U, 'routine') = CBtnGo then
              Exit(U);
      end;
    A:= TD170f.Ask(['check-init', 'hlData.GCfg', '--db', H1Db, '--json'], Keep);
    Use:= UseOf(A);
    FRec.Add(CIds[15], (Use <> nil) and (TD170f.Str(Use, 'verdict') = 'MAY-BE-UNSET') and TD170f.ArrHas(Use, 'reasons', 'unordered-root'),
      'use=' + TD170f.Str(Use, 'verdict'));
    FRec.Add(CIds[16], (Use <> nil) and TRegEx.IsMatch(TD170f.Str(Use, 'why'), 'ShowModal.*hlLogin\.ShowLogin.*hlLogin\.DoLogin', [roSingleLine]),
      'why=' + TD170f.Str(Use, 'why'));
    var H2Db: string:= Ix('handlers-nologin');
    A:= TD170f.Ask(['check-init', 'hlData.GCfg', '--db', H2Db, '--json'], Keep);
    Use:= UseOf(A);
    FRec.Add(CIds[17], (Use <> nil) and (TD170f.Str(Use, 'verdict') = 'SET') and TD170f.ArrHas(Use, 'reasons', 'relied-on-handler-order'),
      'use=' + TD170f.Str(Use, 'verdict'));
    A:= TD170f.Ask(['happens-before', '--a', 'write:hlData.GCfg', '--b', 'read:hlData.GCfg', '--db', H1Db, '--json'], Keep);
    FRec.Add(CIds[18], (A.J <> nil) and (TD170f.Str(A.J, 'verdict') <> 'YES'), 'verdict=' + TD170f.Str(A.J, 'verdict'));
    A:= TD170f.Ask(['happens-before', '--a', 'write:hlData.GCfg', '--b', 'read:hlData.GCfg', '--db', H2Db, '--json'], Keep);
    FRec.Add(CIds[19], VerdictOk(A, 'YES', ''), 'rc=' + IntToStr(A.Rc));
    // T: help
    A:= TD170f.Ask(['happens-before', '--help'], Keep);
    FRec.Add(CIds[20], (A.Rc = 0) and A.Out.Contains('before-login') and A.Out.Contains('app-modal:'), 'rc=' + IntToStr(A.Rc));
  finally
    Keep.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170fHbLoginTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170fHbLoginTest.T1HbLoginCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HbLoginCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLT170fHbLoginTest);

end.