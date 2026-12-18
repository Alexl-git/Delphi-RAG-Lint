unit DLT.T170a.LspC15ServerFixes;

/// <summary>Twin of run_lsp_c15_server_fixes_guard.ps1 (LSP backlog C15, two TLSPServer fixes). (a) IdentifierAtPosition parses through ParseDelphiUtf8
/// (the C9 preprocessed parse): textDocument/definition on `Twice(3)` AFTER an IFDEF alternative-body block (line 31) and, as positive control, on the
/// active `Twice(1)` (line 19) finds Twice (declared line 7, defined line 11); a static check on src\lsp\DRagLint.LSP.Server.pas pins that the body (plus
/// IdentTreeFor when it calls it) builds no TTSParser and copies no tail per read. (b) The --full-rules `lint` child gets the server's explicit --project and
/// --platform, only those and only when given: a stub child (FullRulesChildStub.cs, DRAGLINT_FULLRULES_CHILD_EXE) records its argv.</summary>
/// <remarks>All 19 checks of the runner, one test case each (the checks inside the runner's `if the stub ran` branches are recorded as failures when the
/// stub child did not run, where the runner prints its ran-check as the only failure). The stub is compiled with the .NET csc.exe as the runner does.
/// The scratch folder holds the fixture unit, its DB, the compiled stub and a project folder whose name has a space. Category t170a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lsp_c15_server_fixes_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170a')]
  TDLT170aLspC15ServerFixesTest = class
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
    procedure T1C15Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  FixtureLines: array[0..33] of string = ('unit uC15;', '', 'interface', '', 'function CurDir: string;', 'procedure Other(X: TObject);',
    'function Twice(AValue: Integer): Integer;', '', 'implementation', '', 'function Twice(AValue: Integer): Integer;', 'begin', '  Result := AValue * 2;',
    'end;', '', 'function CurDir: string;', '{$IFDEF MSWINDOWS}', 'begin', '  Twice(1);', 'end;', '{$ENDIF}', '{$IFDEF POSIX}', 'begin', '  Twice(2);',
    'end;', '{$ENDIF}', '', 'procedure Other(X: TObject);', 'begin', '  X.Free;', '  Twice(3);', 'end;', '', 'end.');
  DefLineA = 7;
  DefLineB = 11;
  ActiveCallLine0 = 18;
  AfterIfdefLine0 = 30;
  CallCol = 4;

function InL(const pLines: TArray<Integer>; pValue: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pValue then
      Exit(True);
end;

// 1-based start lines of every Location of a definition result, sorted and distinct
function DefLines(pResult: TJSONValue): TArray<Integer>;
begin
  Result:= nil;
  if pResult is TJSONArray then
    for var E: TJSONValue in TJSONArray(pResult) do
    begin
      var S: TJSONValue:= E.FindValue('range.start.line');
      if S <> nil then
      begin
        var L: Integer:= StrToIntDef(S.Value, -1) + 1;
        if not InL(Result, L) then
          Result:= Result + [L];
      end;
    end
  else if pResult is TJSONObject then
  begin
    var S: TJSONValue:= pResult.FindValue('range.start.line');
    if S <> nil then
      Result:= [StrToIntDef(S.Value, -1) + 1];
  end;
end;

function Joined(const pLines: TArray<Integer>): string;
begin
  var P: TArray<string>:= nil;
  for var L: Integer in pLines do
    P:= P + [IntToStr(L)];
  Result:= '[' + string.Join(',', P) + ']';
end;

function ArgAfter(const pArgv: TArray<string>; const pFlag: string): string;
begin
  Result:= '<none>';
  for var I: Integer:= 0 to High(pArgv) - 1 do
    if pArgv[I] = pFlag then
      Exit(pArgv[I + 1]);
end;

function HasArg(const pArgv: TArray<string>; const pArg: string): Boolean;
begin
  Result:= False;
  for var A: string in pArgv do
    if A = pArg then
      Exit(True);
end;

procedure TDLT170aLspC15ServerFixesTest.SetupFixture;
var
  Work, Exe, Db, StubExe, FileU, Uri, StubDir: string;
  Ran: Boolean;

  // the argv the --full-rules lint child recorded (one argument per line), empty array + Ran=False when the stub never ran
  function ChildArgv(const pTag: string; const pExtra: array of string): TArray<string>;
  begin
    var ArgvF: string:= TPath.Combine(StubDir, pTag + '.argv');
    SetEnvironmentVariable('DRAGLINT_FULLRULES_CHILD_EXE', PChar(StubExe));
    SetEnvironmentVariable('STUB_MODE', 'badjson');
    SetEnvironmentVariable('STUB_ARGV_FILE', PChar(ArgvF));
    try
      var Ex: TArray<string>:= ['--full-rules'];
      for var A: string in pExtra do
        Ex:= Ex + [A];
      var Res: TT4fRpcResult:= TT4fRpc.LspSession(Exe, Work, Db,
        [TT4fLspReq.Note('textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')], Ex, 180000);  // dl:ok large-magic-number@4048, magic-literal@4048 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
      Res.Free;
    finally
      SetEnvironmentVariable('DRAGLINT_FULLRULES_CHILD_EXE', nil);
      SetEnvironmentVariable('STUB_MODE', nil);
      SetEnvironmentVariable('STUB_ARGV_FILE', nil);
    end;
    Ran:= TFile.Exists(ArgvF);
    Result:= nil;
    if Ran then
      Result:= TFile.ReadAllLines(ArgvF);
  end;

begin
  FRec:= TS8Rec.Create('T1C15Check');
  Work:= TDLWorkDir.New('lspc15');
  try
    Exe:= TT3.Exe;
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    FileU:= TPath.Combine(Src, 'uC15.pas');
    TFile.WriteAllText(FileU, string.Join(#13#10, FixtureLines) + #13#10, TEncoding.ASCII);
    Db:= TT4fDb.Guard(TPath.Combine(Work, 'c15.sqlite'));
    TDLProcess.Run(Exe, ['index', Src, '--db', Db], Work, 600000);  // dl:ok large-magic-number@b20b, magic-literal@b20b -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
    Assert.IsTrue(TFile.Exists(Db), 'fixture not indexed');
    Uri:= 'file:///' + FileU.Replace('\', '/');

    // (a) definition after an IFDEF alternative-body block
    var Td: string:= '{"uri":' + TT4fRpc.JStr(Uri) + '}';
    var Res: TT4fRpcResult:= TT4fRpc.LspSession(Exe, Work, Db,
      [TT4fLspReq.Req('textDocument/definition', '{"textDocument":' + Td + ',"position":{"line":' + IntToStr(ActiveCallLine0) + ',"character":' + IntToStr(CallCol) + '}}'),
       TT4fLspReq.Req('textDocument/definition', '{"textDocument":' + Td + ',"position":{"line":' + IntToStr(AfterIfdefLine0) + ',"character":' + IntToStr(CallCol) + '}}')],
      [], 180000);  // dl:ok large-magic-number@8ae5, magic-literal@8ae5 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
    try
      var D19: TArray<Integer>:= DefLines(Res.ResultOf(11));  // dl:ok magic-literal@49cc -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
      var D31: TArray<Integer>:= DefLines(Res.ResultOf(12));  // dl:ok magic-literal@49bf -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
      FRec.Add('definition of Twice on the active call (line 19) finds line 7 or 11 -- POSITIVE CONTROL',
        InL(D19, DefLineA) or InL(D19, DefLineB), 'lines=' + Joined(D19));
      FRec.Add('definition of Twice on the call AFTER the IFDEF block (line 31) finds line 7 or 11',
        InL(D31, DefLineA) or InL(D31, DefLineB), 'lines=' + Joined(D31));
    finally
      Res.Free;
    end;

    var Srv: string:= TFile.ReadAllText(TDLPaths.Repo('src\lsp\DRagLint.LSP.Server.pas'));
    var Mi: TMatch:= TRegEx.Match(Srv, 'function TLSPServer\.IdentifierAtPosition\(.*?\r?\nend; // function', [roSingleLine]);
    FRec.Add('static: the IdentifierAtPosition body was found', Mi.Success);
    // 151 CF moved the parse into IdentTreeFor (one cached tree per file version); the pinned properties hold for the body PLUS that helper when the body calls it.
    var Mt: TMatch:= TRegEx.Match(Srv, 'function TLSPServer\.IdentTreeFor\(.*?\r?\nend; // function', [roSingleLine]);
    var IdentParse: string:= Mi.Value;
    if TRegEx.IsMatch(Mi.Value, 'IdentTreeFor\(', [roIgnoreCase]) then
      IdentParse:= Mi.Value + Mt.Value;
    FRec.Add('static: IdentifierAtPosition parses through ParseDelphiUtf8 (directly or via IdentTreeFor)', TRegEx.IsMatch(IdentParse, 'ParseDelphiUtf8\(', [roIgnoreCase]));
    FRec.Add('static: IdentifierAtPosition builds no TTSParser of its own', not TRegEx.IsMatch(IdentParse, 'TTSParser', [roIgnoreCase]));
    FRec.Add('static: IdentifierAtPosition has no tail-copy read callback', not TRegEx.IsMatch(IdentParse, 'Remaining', [roIgnoreCase]));

    // (b) --full-rules child argv
    var Csc: string:= '';
    for var Fw: string in ['Framework64', 'Framework'] do
      if (Csc = '') and TFile.Exists(TPath.Combine(GetEnvironmentVariable('WINDIR'), 'Microsoft.NET\' + Fw + '\v4.0.30319\csc.exe')) then
        Csc:= TPath.Combine(GetEnvironmentVariable('WINDIR'), 'Microsoft.NET\' + Fw + '\v4.0.30319\csc.exe');
    StubDir:= TPath.Combine(Work, 'stub');
    TDirectory.CreateDirectory(StubDir);
    StubExe:= TPath.Combine(StubDir, 'FullRulesChildStub.exe');
    if Csc <> '' then
      TDLProcess.Run(Csc, ['/nologo', '/out:' + StubExe, TDLPaths.Repo('tests\autotest\fixtures\lsp\FullRulesChildStub.cs')], Work, 600000);  // dl:ok large-magic-number@5621, magic-literal@5621 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
    FRec.Add('SANITY: the stub child compiled', TFile.Exists(StubExe), 'csc=' + Csc);
    var ProjDir: string:= TPath.Combine(Work, 'my proj');
    TDirectory.CreateDirectory(ProjDir);
    var Proj: string:= TPath.Combine(ProjDir, 'App.dproj');
    TFile.WriteAllText(Proj, '<?xml version="1.0" encoding="utf-8"?>'#13#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'</Project>'#13#10, TEncoding.ASCII);

    var None: TArray<string>:= ChildArgv('none', []);
    FRec.Add('none: the stub child ran -- POSITIVE CONTROL', Ran);
    FRec.Add('none: argv carries lint, the file, --json and the server --db -- POSITIVE CONTROL',
      Ran and HasArg(None, 'lint') and HasArg(None, FileU) and HasArg(None, '--json') and (ArgAfter(None, '--db') = Db), string.Join(' | ', None));
    FRec.Add('none: no --project forwarded', Ran and not HasArg(None, '--project'));
    FRec.Add('none: no --platform forwarded', Ran and not HasArg(None, '--platform'));
    var Both: TArray<string>:= ChildArgv('both', ['--project', Proj, '--platform', 'win32']);
    FRec.Add('both: the stub child ran', Ran);
    FRec.Add('both: --project forwarded as ONE argument (path with a space)', Ran and (ArgAfter(Both, '--project') = Proj), string.Join(' | ', Both));
    FRec.Add('both: --platform win32 forwarded', Ran and (ArgAfter(Both, '--platform') = 'win32'));
    FRec.Add('both: the base argv is intact', Ran and HasArg(Both, 'lint') and HasArg(Both, '--json') and (ArgAfter(Both, '--db') = Db));
    var PlatOnly: TArray<string>:= ChildArgv('plat', ['--platform', 'win32']);
    FRec.Add('platform only: --platform forwarded', Ran and (ArgAfter(PlatOnly, '--platform') = 'win32'), string.Join(' | ', PlatOnly));
    FRec.Add('platform only: no --project invented', Ran and not HasArg(PlatOnly, '--project'));
    var ProjOnly: TArray<string>:= ChildArgv('proj', ['--project', Proj]);
    FRec.Add('project only: --project forwarded', Ran and (ArgAfter(ProjOnly, '--project') = Proj), string.Join(' | ', ProjOnly));
    FRec.Add('project only: no --platform invented', Ran and not HasArg(ProjOnly, '--platform'));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170aLspC15ServerFixesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aLspC15ServerFixesTest.T1C15Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1C15Check', ['definition of Twice on the active call (line 19) finds line 7 or 11 -- POSITIVE CONTROL',
    'definition of Twice on the call AFTER the IFDEF block (line 31) finds line 7 or 11', 'static: the IdentifierAtPosition body was found',
    'static: IdentifierAtPosition parses through ParseDelphiUtf8 (directly or via IdentTreeFor)', 'static: IdentifierAtPosition builds no TTSParser of its own',
    'static: IdentifierAtPosition has no tail-copy read callback', 'SANITY: the stub child compiled', 'none: the stub child ran -- POSITIVE CONTROL',
    'none: argv carries lint, the file, --json and the server --db -- POSITIVE CONTROL', 'none: no --project forwarded', 'none: no --platform forwarded',
    'both: the stub child ran', 'both: --project forwarded as ONE argument (path with a space)', 'both: --platform win32 forwarded', 'both: the base argv is intact',
    'platform only: --platform forwarded', 'platform only: no --project invented', 'project only: --project forwarded', 'project only: no --platform invented']);
  TDUnitX.RegisterTestFixture(TDLT170aLspC15ServerFixesTest);

end.
