unit DLT.T210c18.V152Renres;

/// <summary>Twin of run_v152_RENRES.ps1: rename residue. A: a routine-local rename's --col before a non-ASCII character (the index counts UTF-8 bytes, an editor counts characters): column 25 is ambiguous and refused, 28 is b's byte column, the ASCII line is the positive control, 22 is a's character column. L: a form component named as an item of a `Prop = ( ... )` list is an edit, not a [dfm-name-unbound] refusal (frdemo fixture), with two positive controls. T: a gated rename keeps talking while msbuild is silent and idle (the IDE kills a child after 60 s of no output and no CPU): the pre-build step sleeps 15 s, no silence on stdout + stderr longer than 12 s.</summary>
/// <remarks>The T checks drive the engine as a background child (TDLAsyncProcess) holding one TT4eDcc slot and sample its two streams every 50 ms; a gap is the time between two samples that differ. Without rsvars.bat the T checks pass with a SKIP detail (the runner printed SKIP). 14 checks -> 14 tests. Category t210c18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_RENRES.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c18')]
  TDLT210c18V152RenresTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152RenresCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.Diagnostics,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  FX_DFMREN = 'tests\autotest\fixtures\v151-DFMREN';
  SLOW_SECONDS = 15;
  POLL_MS = 50;
  MS_PER_SECOND = 1000;
  FILE_PREFIX_LEN = 6;
  MAX_SILENT_SECONDS = 12;
  NAMES: array[0..13] of string = (
    'a1 --col 25: refused [column-ambiguous]; not proved',
    'a1b no edit planned',
    'a2 --col 28 (b as bytes, Integer as characters): b planned at L8:C26 L14:C25 L16:C21',
    'a2b a is not planned',
    'a3 control, ASCII line: b planned in declaration, header and body',
    'a4 a character column whose byte reading names nothing: a planned',
    'l1 FrMain.dfm:24 list item: no [dfm-name-unbound]',
    'l1b FrMain.dfm:24 list item is an edit',
    'l2 FrKid.dfm one-line list item is an edit, not refused',
    'l3 control: the frame''s own list item is neither edited nor refused',
    'l4 control: FrMain.dfm:26 `FrmMain.BtnGo` item still refuses [dfm-name-unbound]',
    't1 the gated rename applied: exit 0',
    't2 both builds outlasted the 10 s progress line (the control: the sleep happened)',
    't3 no silence longer than 12 s (the plugin kills after 60 s of no output and no CPU)');

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

function Crlf(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

/// <summary>The plan's edits as file:line:col (a `File: path` line heads each file's `  L&lt;n&gt;:C&lt;n&gt;  old -> new` lines).</summary>
function PlanEdits(const pOut: string): TArray<string>;
begin
  Result:= [];
  var Rx: TRegEx:= TRegEx.Create('^\s+L(\d+):C(\d+)\s');
  var Cur: string:= '';
  for var L: string in TT4e9.Lines(pOut) do
  begin
    if L.StartsWith('File: ') then
      Cur:= TPath.GetFileName(L.Substring(FILE_PREFIX_LEN).Trim)
    else
    begin
      var M: TMatch:= Rx.Match(L);
      if M.Success then
        Result:= Result + [Cur + ':' + M.Groups[1].Value + ':' + M.Groups[2].Value];
    end;
  end;
end;

function HasEdit(const pEdits: TArray<string>; const pKey: string): Boolean;
begin
  Result:= False;
  for var E: string in pEdits do
    if E = pKey then
      Exit(True);
end;

function AnyEditIn(const pEdits: TArray<string>; const pFilePrefix: string): Boolean;
begin
  Result:= False;
  for var E: string in pEdits do
    if E.StartsWith(pFilePrefix) then
      Exit(True);
end;

/// <summary>The line number (1-based) of the first line equal to pText; 0 when none.</summary>
function LineEq(const pPath, pText: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I] = pText then
      Result:= I + 1;
end;

procedure TDLT210c18V152RenresTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t210c18renres');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail.Substring(0, Min(600, Length(pDetail))));  // dl:ok magic-literal@5094, large-magic-number@5094 -- REVIEWED 2026-12-20 CONV18: test expectation value (count, size, limit or code page) of the checked runner scenario
          Inc(Idx);
        end;
      // ---- A: bytes vs chars
      var Uml: string:= #$C4#$D6#$DC;
      var Src: string:= Crlf(['unit uNa;', '', 'interface', '', 'type', '  TA = class', '  public',
        '    function Go({' + Uml + '} a, b: Integer): Integer;', '    function Hi(a, b: Integer): Integer;', '  end;', '', 'implementation', '',
        'function TA.Go({' + Uml + '} a, b: Integer): Integer;', 'begin', '  Result:= a * 10 + b;', 'end;', '',
        'function TA.Hi(a, b: Integer): Integer;', 'begin', '  Result:= a - b;', 'end;', '', 'end.']);
      var Nf: string:= Fx.P('uNa.pas');
      TFile.WriteAllText(Nf, Src, TUTF8Encoding.Create(False));
      var Plan: TFunc<Integer, Integer, string, TC4Res>:= function(pLine, pCol: Integer; pTo: string): TC4Res
        begin
          Result:= Fx.Run(['rename', '--kind', 'param', '--in', Nf, '--line', pLine.ToString, '--col', pCol.ToString, '--to', pTo, '--plan']);
        end;
      var R: TC4Res:= Plan(14, 25, 'bb');  // dl:ok large-magic-number@88f5 -- REVIEWED 2026-12-21 INT21: line and column of the fixture copied 1:1 from the runner check this test twins
      Ck(C4Rx(R.Out, 'uNa\.pas:14:25: refused \[column-ambiguous\]') and C4Rx(R.Out, 'not proved'), Format('exit %d %s', [R.Code, R.Out]));
      Ck(not C4Rx(R.Out, '(?m)^\s+L\d+:C\d+\s'), R.Out);
      R:= Plan(14, 28, 'bb');  // dl:ok large-magic-number@9abb -- REVIEWED 2026-12-21 INT21: line and column of the fixture copied 1:1 from the runner check this test twins
      Ck((R.Code = 0) and C4Rx(R.Out, 'L8:C26\s+b -> bb') and C4Rx(R.Out, 'L14:C25\s+b -> bb') and C4Rx(R.Out, 'L16:C21\s+b -> bb'),
        Format('exit %d %s', [R.Code, R.Out]));
      Ck(not C4Rx(R.Out, '\ba -> bb'), R.Out);
      R:= Plan(19, 19, 'bb');  // dl:ok large-magic-number@137d -- REVIEWED 2026-12-21 INT21: line and column of the fixture copied 1:1 from the runner check this test twins
      Ck((R.Code = 0) and C4Rx(R.Out, 'L9:C20\s+b -> bb') and C4Rx(R.Out, 'L19:C19\s+b -> bb') and C4Rx(R.Out, 'L21:C16\s+b -> bb') and
        not C4Rx(R.Out, '\ba -> bb'), Format('exit %d %s', [R.Code, R.Out]));
      R:= Plan(14, 22, 'aa');  // dl:ok large-magic-number@80a6 -- REVIEWED 2026-12-21 INT21: line and column of the fixture copied 1:1 from the runner check this test twins
      Ck((R.Code = 0) and C4Rx(R.Out, 'L14:C22\s+a -> aa') and C4Rx(R.Out, 'L16:C12\s+a -> aa') and not C4Rx(R.Out, '\bb -> aa'),
        Format('exit %d %s', [R.Code, R.Out]));
      // ---- L: list items in a form
      Fx.CopyFixture(FX_DFMREN + '\frdemo', 'frdemo');
      var D: string:= Fx.P('frdemo');
      var M: string:= TPath.Combine(D, 'FrMain.dfm');
      TFile.WriteAllText(M, TFile.ReadAllText(M).Replace('    FocusControl = BtnGo'#13#10,
        '    FocusControl = BtnGo'#13#10'    Partners = ('#13#10'      Lbl'#13#10'      BtnGo)'#13#10'    Owners = ('#13#10'      FrmMain.BtnGo)'#13#10),
        TEncoding.ASCII);
      var K: string:= TPath.Combine(D, 'FrKid.dfm');
      TFile.WriteAllText(K, TFile.ReadAllText(K).Replace('    Caption = ''Kid'''#13#10, '    Caption = ''Kid'''#13#10'    Partners = (BtnGo Lbl)'#13#10),
        TEncoding.ASCII);
      var Fr: string:= TPath.Combine(D, 'FrFrame.dfm');
      var Ft: string:= TFile.ReadAllText(Fr);
      Ft:= Ft.Substring(0, Ft.LastIndexOf('end')) + '  Partners = ('#13#10'    BtnGo)'#13#10'end'#13#10;
      TFile.WriteAllText(Fr, Ft, TEncoding.ASCII);
      var Db: string:= TPath.Combine(D, 'p.sqlite');
      var Lib: string:= Fx.P('lib.sqlite');
      Fx.Run(['index', TDLPaths.Repo(FX_DFMREN + '\vclstub'), '--db', Lib, '--library-db', 'none']);
      Fx.IndexProj(TPath.Combine(D, 'FrDemo.dproj'), Db, ['--library-db', 'none']);
      R:= Fx.Run(['rename', '--kind', 'symbol', '--name', 'FrMain.TFrmMain.BtnGo', '--to', 'BtnRun', '--db', Db, '--library-db', Lib, '--plan']);
      var Item: Integer:= LineEq(M, '      BtnGo)');
      var Own: Integer:= LineEq(M, '      FrmMain.BtnGo)');
      var Ed: TArray<string>:= PlanEdits(R.Out);
      Ck(not C4Rx(R.Out, 'FrMain\.dfm:' + Item.ToString + ':\d+: refused \[dfm-name-unbound\]'), R.Out);
      Ck(HasEdit(Ed, 'FrMain.dfm:' + Item.ToString + ':7'), string.Join(' ', Ed));
      Ck(HasEdit(Ed, 'FrKid.dfm:5:17') and not C4Rx(R.Out, 'FrKid\.dfm:5:\d+: refused'), string.Join(' ', Ed));
      Ck(not C4Rx(R.Out, 'FrFrame\.dfm:\d+:\d+') and not AnyEditIn(Ed, 'FrFrame.dfm:'), R.Out);
      Ck(C4Rx(R.Out, 'FrMain\.dfm:' + Own.ToString + ':\d+: refused \[dfm-name-unbound\]'), R.Out);
      // ---- T: the IDE's stall budget during the gate
      if TT4eDcc.Available then
      begin
        Fx.CopyFixture(FX_DFMREN + '\frdemo', 'slow');
        var G: string:= Fx.P('slow');
        var Gp: string:= TPath.Combine(G, 'FrDemo.dproj');
        TFile.WriteAllText(Gp, TFile.ReadAllText(Gp).Replace('<PropertyGroup Condition="''$(Base)''!=''''">',
          '<PropertyGroup Condition="''$(Base)''!=''''">'#13#10'        <PreBuildEvent>ping -n ' + (SLOW_SECONDS + 1).ToString +
          ' 127.0.0.1 &gt;nul</PreBuildEvent>'), TEncoding.ASCII);
        var Gdb: string:= TPath.Combine(G, 'p.sqlite');
        Fx.IndexProj(Gp, Gdb, ['--library-db', 'none']);
        var Slot: IT4eSlot:= TT4eDcc.Slot;  // dl:ok write-only-local@e1b8 -- REVIEWED 2026-12-21 INT21: the reference IS the held dcc gate slot; dropping it releases the slot
        var Sw: TStopwatch:= TStopwatch.StartNew;
        var P: TDLAsyncProcess:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['rename', '--kind', 'symbol', '--name', 'FrMain.TFrmMain.BtnGo', '--to',
          'BtnRun', '--db', Gdb, '--library-db', Lib, '--project', Gp, '--rsvars', T4E_RSVARS, '--build-timeout', '600', '--build-in-project', '--apply', '--no-backup'],
          Fx.Work);
        try
          var Last: Int64:= 0;
          var Len: Integer:= 0;
          var MaxGapMs: Int64:= 0;
          while P.Running do
          begin
            Sleep(POLL_MS);
            var Now: Integer:= Length(P.StdOutSoFar) + Length(P.StdErrSoFar);
            if Now <> Len then
            begin
              MaxGapMs:= Max(MaxGapMs, Sw.ElapsedMilliseconds - Last);
              Last:= Sw.ElapsedMilliseconds;
              Len:= Now;
            end;
          end;
          MaxGapMs:= Max(MaxGapMs, Sw.ElapsedMilliseconds - Last);
          var All: string:= P.StdOutSoFar + P.StdErrSoFar;
          Ck(P.ExitCode = 0, Format('exit %d after %d ms: %s', [P.ExitCode, Sw.ElapsedMilliseconds, All]));
          Ck(TRegEx.Matches(All, ' -- 1\d s ').Count >= 2, All);
          Ck(MaxGapMs <= MAX_SILENT_SECONDS * MS_PER_SECOND, Format('largest silence %d ms: %s', [MaxGapMs, All]));
        finally
          P.Free;
        end;
        Slot:= nil;
      end
      else
      begin
        for var I: Integer:= Idx to High(Nm) do
          Ck(True, 'SKIP T: no rsvars.bat (' + T4E_RSVARS + ')');
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c18V152RenresTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c18V152RenresTest.T1V152RenresCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152RenresCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c18V152RenresTest);

end.