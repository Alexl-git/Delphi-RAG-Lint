unit DLT.T4bs1.V153Autodoc;

/// <summary>Twin of run_v153_AUTODOC.ps1 (docs\INBOX-orm3-server-153.md, round 1 autodoc findings): BANNER (a line of four or more slashes is not a /// doc line: `document --apply` keeps every one, never writes slashes into a summary, still carries a genuine summary beside one, pass 2 is a no-op), NOTE (a multi-line /// note keeps its line breaks in the summary, a one-line note stays one line), FIXER (deleting an unused private member keeps the banner above it), COMMENT (unused-global: a name only a comment holds is still unused; one named in code, a directive or a string is not), RESCAN (an attribute above a heading is not a tampered file; the doc verbs' in-process rescan of a tampered file re-parses that file only and keeps the project's build fingerprint) and DI (a type two containers register the same way renders one `Registered as:` entry).</summary>
/// <remarks>Same 31 checks as the runner, one test per Check line, labels verbatim. The fixtures are the runner's here-strings verbatim (fixtures\autodoc\*.txt; @BAR@ is the 70-slash banner, @U@ the unit name of the two DI config units). The engine is SPAWNED per call (TDLProcess, as the runner runs the exe) because the RESCAN checks read the build fingerprint a process leaves in the DB. The same-size edit puts the file's last-write FILETIME back with SetFileTime (100 ns, no TDateTime rounding). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_AUTODOC.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1V153AutodocTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FLastOut: string;
    function Spawn(const pArgs: array of string): string;
    procedure Quiet(const pArgs: array of string);
    function Fp(const pDb: string): string;
    procedure RunBanner;
    procedure RunFixer;
    procedure RunComment;
    procedure RunRescan;
    procedure RunDi;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V153AutodocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

const
  BAR_LEN = 70;
  SPAWN_TIMEOUT_MS = 180000;

function Bar: string;
begin
  Result:= StringOfChar('/', BAR_LEN);
end;

function FixText(const pName: string): string;
begin
  Result:= TT4.Fix('autodoc\' + pName).Replace('@BAR@', Bar);
end;

function LinesOfFile(const pPath: string): TArray<string>;
begin
  Result:= TFile.ReadAllLines(pPath, TEncoding.ASCII);
end;

function JoinLf(const pLines: TArray<string>): string;
begin
  Result:= string.Join(#10, pLines);
end;

function StartsFourSlash(const pLine: string): Boolean;
begin
  Result:= pLine.TrimLeft.StartsWith('////');
end;

function FilterLines(const pLines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
  begin
    if StartsFourSlash(L) then
    begin
      Result:= Result + [L];
    end;
  end;
end;

function MTimeOf(const pPath: string): TFileTime;
begin
  var H: THandle:= CreateFile(PChar(pPath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Win32Check(H <> INVALID_HANDLE_VALUE);
  try
    Win32Check(GetFileTime(H, nil, nil, @Result));
  finally
    CloseHandle(H);
  end;
end;

procedure SetMTime(const pPath: string; pTime: TFileTime);
begin
  var H: THandle:= CreateFile(PChar(pPath), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Win32Check(H <> INVALID_HANDLE_VALUE);
  try
    Win32Check(SetFileTime(H, nil, nil, @pTime));
  finally
    CloseHandle(H);
  end;
end;

procedure EditKeepingTime(const pPath, pFrom, pTo: string);
begin
  var T: TFileTime:= MTimeOf(pPath);
  TFile.WriteAllText(pPath, TFile.ReadAllText(pPath, TEncoding.ASCII).Replace(pFrom, pTo), TEncoding.ASCII);
  SetMTime(pPath, T);
end;

function TDLT4bs1V153AutodocTest.Spawn(const pArgs: array of string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work, SPAWN_TIMEOUT_MS);
  Result:= R.Both.Replace(#13#10, #10).TrimRight([#10]);
end;

procedure TDLT4bs1V153AutodocTest.Quiet(const pArgs: array of string);
begin
  FLastOut:= Spawn(pArgs);
end;

function TDLT4bs1V153AutodocTest.Fp(const pDb: string): string;
begin
  var Keep: TArray<string>:= nil;
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', pDb, '--query', 'select value from schema_meta where key=''indexer_fingerprint'''], FFx.Work, SPAWN_TIMEOUT_MS);
  for var L: string in R.StdOut.Replace(#13#10, #10).Split([#10]) do
  begin
    if L.StartsWith('v=') then
    begin
      Keep:= Keep + [L];
    end;
  end;
  Result:= string.Join('', Keep);
end;

procedure TDLT4bs1V153AutodocTest.RunBanner;
begin
  var Ban: string:= FFx.P('uBanner.pas');
  var Db: string:= FFx.P('ban.sqlite');
  FFx.Put('uBanner.pas', FixText('uBanner.pas.txt'));
  var BarsBefore: TArray<string>:= FilterLines(LinesOfFile(Ban));
  Quiet(['index', Ban, '--db', Db]);
  var O: string:= Spawn(['document', '--unit', Ban, '--apply', '--no-backup', '--db', Db]);
  FRec.Add('BANNER control: the apply wrote docs', TT4.Rx(O, 'documented, \d+ edit'), O);
  var After: TArray<string>:= LinesOfFile(Ban);
  var Txt: string:= JoinLf(After);
  var BarsAfter: TArray<string>:= FilterLines(After);
  FRec.Add('BANNER every four-slash line survives, in order', SameStr(JoinLf(BarsBefore), JoinLf(BarsAfter)),
    Format('before=%d after=%d', [Length(BarsBefore), Length(BarsAfter)]));
  FRec.Add('BANNER no slashes harvested into a summary', not TT4.Rx(Txt, '<summary>\s*/'), Txt);
  FRec.Add('BANNER TArr got its facts block', TT4.Rx(Txt, '(?s)type\n  /// <remarks>.{0,200}Used by: uBanner\.Bare.{0,200}TArr = array'), Txt);
  FRec.Add('BANNER a genuine summary between banners is kept once, with facts',
    (TRegEx.Matches(Txt, 'Genuine summary\.').Count = 1) and TT4.Rx(Txt, '(?s)<summary>Genuine summary\.</summary>\n/// <remarks>'), Txt);
  FRec.Add('BANNER a genuine summary is still carried (positive control)', TT4.Rx(Txt, '<summary>Plain summary\.</summary>\n/// <remarks>'), Txt);
  FRec.Add('NOTE a multi-line note keeps its lines',
    TT4.Rx(Txt, '/// <summary>Sets the mode\.\n/// To use:\n/// 1\. Open the options\n/// 2\. Pick two themes\n///\n/// Then restart\.</summary>\n'), Txt);
  FRec.Add('NOTE a one-line note stays one line', TT4.Rx(Txt, '/// <summary>One line note\.</summary>\n'), Txt);
  Quiet(['index', Ban, '--db', Db]);
  var O2: string:= Spawn(['document', '--unit', Ban, '--db', Db]);
  FRec.Add('BANNER/NOTE pass 2 is a no-op', TT4.Rx(O2, 'nothing to document'), O2);
end;

procedure TDLT4bs1V153AutodocTest.RunFixer;
begin
  var Fix: string:= FFx.P('uFix.pas');
  var Db: string:= FFx.P('fix.sqlite');
  FFx.Put('uFix.pas', FixText('uFix.pas.txt'));
  Quiet(['index', Fix, '--db', Db]);
  var Fo: string:= Spawn(['lint-all', '--db', Db, '--rule', 'unused-private-member', '--fix', '--apply', '--no-compile-gate', '--library-db', 'none']);
  var Ft: string:= JoinLf(LinesOfFile(Fix));
  FRec.Add('FIXER control: the member and its doc were deleted', not TT4.Rx(Ft, 'Dead'), Fo + ' || ' + Ft);
  FRec.Add('FIXER the banner above it stays', Ft.Contains(Bar), Ft);
end;

procedure TDLT4bs1V153AutodocTest.RunComment;
begin
  var Src: string:= FFx.P('glob');
  var Db: string:= FFx.P('glob.sqlite');
  FFx.Put('glob\uGlob.pas', FixText('uGlob.pas.txt'));
  { since 2.18 the rule judges the implementation part only (the constants stand in the interface part) and keeps a list of numbers
    whole (so their values do not follow one another) }
  FFx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
  Quiet(['index', Src, '--db', Db]);
  var G: string:= Spawn(['lint-all', '--db', Db, '--rule', 'unused-global', '--quiet']);
  for var N: string in ['CDocOnly', 'CBraceOnly'] do
  begin
    FRec.Add('COMMENT ' + N + ' (comments only) is reported', TT4.Rx(G, 'const ' + N + ' \('), G);
  end;
  for var N: string in ['CDirective', 'CInString', 'CBound', 'CAfterUrl'] do
  begin
    FRec.Add('COMMENT ' + N + ' (code, directive or string) stays silent', not TT4.Rx(G, 'const ' + N + ' \('), G);
  end;
end;

procedure TDLT4bs1V153AutodocTest.RunRescan;
begin
  var Prj: string:= FFx.P('prj');
  TDirectory.CreateDirectory(Prj + '\_D-RAG');
  var Pdb: string:= Prj + '\_D-RAG\P.sqlite';
  var Dproj: string:= Prj + '\P.dproj';
  FFx.Put('prj\P.dpr', FixText('P.dpr.txt'));
  FFx.Put('prj\P.dproj', FixText('P.dproj.txt'));
  FFx.Put('prj\uSvcA.pas', FixText('uSvcA.pas.txt'));
  FFx.Put('prj\uSvcB.pas', FixText('uSvcB.pas.txt'));
  var Ix: string:= Spawn(['index', '--project', Dproj, '--db', Pdb]);
  var Fp0: string:= Fp(Pdb);
  FRec.Add('RESCAN control: the project index carries its own build (win64, cfg)', TT4.Rx(Fp0, 'plat=win64;cfg=debug;defs='), Fp0 + ' || ' + Ix);
  var D1: string:= Spawn(['document', '--unit', Prj + '\uSvcA.pas', '--db', Pdb]);
  FRec.Add('RESCAN an attribute line above a heading is not tampering (no WARN)', not TT4.Rx(D1, 'look unchanged by timestamp'), D1);
  FRec.Add('RESCAN control: the dry run still proposes docs', TT4.Rx(D1, 'insert after line'), D1);
  FRec.Add('RESCAN a dry run leaves the fingerprint of the project index alone', SameStr(Fp(Pdb), Fp0), Fp(Pdb));
  for var U: string in ['uSvcB', 'uSvcA'] do
  begin
    Quiet(['document', '--unit', Prj + '\' + U + '.pas', '--apply', '--no-backup', '--db', Pdb]);
  end;
  Quiet(['index', '--project', Dproj, '--db', Pdb]);
  for var U: string in ['uSvcB', 'uSvcA'] do
  begin
    var O2: string:= Spawn(['document', '--unit', Prj + '\' + U + '.pas', '--db', Pdb]);
    FRec.Add('RESCAN pass 2 of ' + U + ' is a no-op after a reindex', TT4.Rx(O2, 'nothing to document'), O2);
  end;
  var Sa: string:= Prj + '\uSvcA.pas';
  EditKeepingTime(Sa, 'ESvcOne', 'ESvcTwo');
  var D2: string:= Spawn(['document', '--project', Dproj, '--db', Pdb]);
  FRec.Add('RESCAN a genuine tamper still WARNs (control)', TT4.Rx(D2, 'look unchanged by timestamp') and TT4.Rx(D2, 'uSvcA'), D2);
  FRec.Add('RESCAN document --project re-parses the tampered file only',
    TT4.Rx(D2, 'uSvcA\.pas -> \d+ symbols') and not TT4.Rx(D2, 'uSvcB\.pas -> \d+ symbols'), D2);
  FRec.Add('RESCAN the rescan keeps the build fingerprint (--project)', SameStr(Fp(Pdb), Fp0), Fp(Pdb));
  EditKeepingTime(Sa, 'ESvcTwo', 'ESvcSix');
  var D3: string:= Spawn(['document', '--unit', Sa, '--db', Pdb]);
  FRec.Add('RESCAN control: --unit on a genuine tamper WARNs', TT4.Rx(D3, 'look unchanged by timestamp'), D3);
  FRec.Add('RESCAN the rescan keeps the build fingerprint (--unit)', SameStr(Fp(Pdb), Fp0), Fp(Pdb));
end;

procedure TDLT4bs1V153AutodocTest.RunDi;
begin
  var Di: string:= FFx.P('di');
  var Db: string:= FFx.P('di.sqlite');
  FFx.Put('di\uSvc.pas', FixText('uSvc.pas.txt'));
  for var U: string in ['uCfgA', 'uCfgB'] do
  begin
    FFx.Put('di\' + U + '.pas', FixText('uCfg.pas.txt').Replace('@U@', U));
  end;
  Quiet(['index', Di, '--db', Db]);
  var Dout: string:= Spawn(['document', '--unit', Di + '\uSvc.pas', '--db', Db]);
  var Reg: TArray<string>:= nil;
  var RxHead: TRegEx:= TRegEx.Create('.*Registered as: ', [roIgnoreCase]);
  var RxTail: TRegEx:= TRegEx.Create('</para>.*', [roIgnoreCase]);
  for var L: string in Dout.Split([#10]) do
  begin
    if TT4.Rx(L, 'Registered as:') then
    begin
      Reg:= Reg + [RxTail.Replace(RxHead.Replace(L, ''), '')];
    end;
  end;
  var Joined: string:= string.Join(' | ', Reg);
  var One: Boolean:= False;
  var Repeated: Integer:= 0;
  var Both: Integer:= 0;
  var RxHeads: TRegEx:= TRegEx.Create('\b\w+ \(\w+\)');
  var RxSvc: TRegEx:= TRegEx.Create('ISvc \(transient\)', [roIgnoreCase]);
  for var E: string in Reg do
  begin
    // the 2.x entry reads `Name (kind) in <units>`; a registration made twice alike is ONE entry, so no `Name (kind)` head recurs in a line
    var Heads: TStringList:= TStringList.Create;
    try
      Heads.CaseSensitive:= False;
      Heads.Sorted:= True;
      Heads.Duplicates:= dupIgnore;
      var Total: Integer:= 0;
      for var M: TMatch in RxHeads.Matches(E) do
      begin
        Heads.Add(M.Value);
        Inc(Total);
      end;
      if Heads.Count <> Total then
      begin
        Inc(Repeated);
      end;
      if (RxSvc.Matches(E).Count = 1) and TT4.Rx(E, 'ISvc \(transient\) in uCfgA, uCfgB') then
      begin
        One:= True;
      end;
    finally
      Heads.Free;
    end;
    if TT4.Rx(E, 'ISvc') and TT4.Rx(E, 'IOther') then
    begin
      Inc(Both);
    end;
  end;  FRec.Add('DI one entry for a type registered twice alike', One, Joined);
  FRec.Add('DI no entry is repeated', Repeated = 0, Joined);
  FRec.Add('DI two DIFFERENT registrations both stay (control)', Both > 0, Joined);
end;

procedure TDLT4bs1V153AutodocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t4bs1v153autodoc');
  RunBanner;
  RunFixer;
  RunComment;
  RunRescan;
  RunDi;
end;

procedure TDLT4bs1V153AutodocTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT4bs1V153AutodocTest.T1V153AutodocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V153AutodocCheck', ['BANNER control: the apply wrote docs', 'BANNER every four-slash line survives, in order',
    'BANNER no slashes harvested into a summary', 'BANNER TArr got its facts block',
    'BANNER a genuine summary between banners is kept once, with facts', 'BANNER a genuine summary is still carried (positive control)',
    'NOTE a multi-line note keeps its lines', 'NOTE a one-line note stays one line', 'BANNER/NOTE pass 2 is a no-op',
    'FIXER control: the member and its doc were deleted', 'FIXER the banner above it stays',
    'COMMENT CDocOnly (comments only) is reported', 'COMMENT CBraceOnly (comments only) is reported',
    'COMMENT CDirective (code, directive or string) stays silent', 'COMMENT CInString (code, directive or string) stays silent',
    'COMMENT CBound (code, directive or string) stays silent', 'COMMENT CAfterUrl (code, directive or string) stays silent',
    'RESCAN control: the project index carries its own build (win64, cfg)',
    'RESCAN an attribute line above a heading is not tampering (no WARN)', 'RESCAN control: the dry run still proposes docs',
    'RESCAN a dry run leaves the fingerprint of the project index alone',
    'RESCAN pass 2 of uSvcB is a no-op after a reindex', 'RESCAN pass 2 of uSvcA is a no-op after a reindex',
    'RESCAN a genuine tamper still WARNs (control)', 'RESCAN document --project re-parses the tampered file only',
    'RESCAN the rescan keeps the build fingerprint (--project)', 'RESCAN control: --unit on a genuine tamper WARNs',
    'RESCAN the rescan keeps the build fingerprint (--unit)',
    'DI one entry for a type registered twice alike', 'DI no entry is repeated', 'DI two DIFFERENT registrations both stay (control)']);
  TDUnitX.RegisterTestFixture(TDLT4bs1V153AutodocTest);

end.
