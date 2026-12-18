unit DLT.T2h1.TargetCompilerD5;

/// <summary>Delphi 5 and older as a target compiler: tokens 5 / D5 / Delphi 5 / VER130 (and D1..D4, VER<N>) map to CompilerVersion 13 while a bare 13 stays Delphi 13 (37) and unknown tokens refuse naming the D5 tokens; `auto` on a .dpr with no sibling .dproj assumes D5 with one note on stderr (a sibling .dproj still decides, no project at all still refuses); below 14 the preprocessor describes that compiler's own symbols (WIN32 and VER130 on; CONDITIONALEXPRESSIONS, UNICODE, MSWINDOWS, WIN64 off whatever --platform says), the symbols above 13 did not move, and the lint status line says Delphi 5.</summary>
/// <remarks>Twin of tests\autotest\run_target_compiler_d5.ps1 (55 tests, same expectations). Token loops are one test per token (the runner prints one check per token). Engine runs are in-process (TDLEngine, stdout and stderr apart); the index runs pass --library-db none so no real library index is opened. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_target_compiler_d5.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TargetCompilerD5Test = class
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
    procedure H1TargetCompilerD5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2h1.Common;

type
  TTokenCase = record
    Token: string;
    Want: string;
  end;

function TC(const pToken, pWant: string): TTokenCase;
begin
  Result.Token:= pToken;
  Result.Want:= pWant;
end;

function Lns(const pL: array of string): string;
begin
  Result:= '';
  for var L: string in pL do
    Result:= Result + L + #10;
end;

function TargetOf(pFx: TC4Fx; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['rules', '--json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TT2h.Eng(pFx, Args);
  if R.ExitCode <> 0 then
    Exit('exit' + IntToStr(R.ExitCode));
  var B: Integer:= R.StdOut.IndexOf('{');
  var J: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(R.StdOut.Substring(B)) else nil);
  try
    Result:= C4Str(J, 'target_compiler');
  finally
    J.Free;
  end;
end;

/// <summary>Records one check per token case, as the runner prints one check per token.</summary>
procedure RecordTokens(pFx: TC4Fx; pRec: TC4Rec; const pPrefix: string; const pCases: array of TTokenCase);
begin
  for var I: Integer:= 0 to High(pCases) do
  begin
    var Got: string:= TargetOf(pFx, ['--target-compiler', pCases[I].Token]);
    pRec.Add(pPrefix + Format('%.2d', [I + 1]), Got = pCases[I].Want, 'token ''' + pCases[I].Token + ''' -> ' + Got + ' (want ' + pCases[I].Want + ')');
  end;
end;

function ConstNames(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= ',';
  for var N: string in TT2h.Col0(pFx, pDb, 'SELECT name FROM symbols WHERE kind = ''const''') do
    Result:= Result + N + ',';
end;

function Absent(const pNames: string; const pList: array of string): string;
begin
  Result:= '';
  for var K: string in pList do
    if not pNames.Contains(',' + K + ',') then
      Result:= Result + K + ' ';
end;

function Present(const pNames: string; const pList: array of string): string;
begin
  Result:= '';
  for var K: string in pList do
    if pNames.Contains(',' + K + ',') then
      Result:= Result + K + ' ';
end;

procedure TDLT2h1TargetCompilerD5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hd5');
  try
    RecordTokens(Fx, FRec, 'tok', [TC('5', '13'), TC('D5', '13'), TC('d5', '13'), TC('Delphi 5', '13'), TC('5.0', '13'), TC('VER130', '13'),
      TC('ver130', '13'), TC('4', '12'), TC('D4', '12'), TC('VER120', '12'), TC('3', '10'), TC('VER100', '10'), TC('2', '9'), TC('VER90', '9'),
      TC('1', '8'), TC('VER80', '8'), TC('VER110', '11'), TC('VER125', '12'), TC('VER140', '14'), TC('VER185', '18'), TC('VER370', '37')]);
    RecordTokens(Fx, FRec, 'ctl', [TC('13', '37'), TC('12', '36'), TC('8', '16'), TC('7', '15'), TC('6', '14'), TC('14', '14'), TC('37', '37')]);
    var BadTokens: TArray<string>:= ['0', '38', 'VER133', 'VER70', 'VER380', 'VER', 'D9', 'florence2'];
    for var B: Integer:= 0 to High(BadTokens) do
    begin
      var R: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', BadTokens[B]]);
      FRec.Add('unk' + Format('%.2d', [B + 1]), (R.ExitCode = 2) and C4Rx(R.StdErr, 'unknown version') and C4Rx(R.StdErr, 'VER130'),
        'unknown token ''' + BadTokens[B] + ''' must refuse naming the D5 tokens: exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr.Trim);
    end;

    Fx.Put('src\UD5.pas', Lns(['unit UD5;', '', 'interface', '', '{$IFDEF VER130}', 'const K_VER130 = 1;', '{$ENDIF}', '{$IFDEF VER370}',
      'const K_VER370 = 1;', '{$ENDIF}', '{$IFDEF WIN32}', 'const K_WIN32 = 1;', '{$ENDIF}', '{$IFDEF WIN64}', 'const K_WIN64 = 1;', '{$ENDIF}',
      '{$IFDEF MSWINDOWS}', 'const K_MSWINDOWS = 1;', '{$ENDIF}', '{$IFDEF UNICODE}', 'const K_UNICODE = 1;', '{$ENDIF}',
      '{$IFDEF CONDITIONALEXPRESSIONS}', 'const K_CONDEXPR = 1;', '{$ENDIF}', '{$IF CompilerVersion = 13}', 'const K_CV13 = 1;', '{$IFEND}',
      '', 'implementation', '', 'end.']));
    var Dpr: string:= Fx.P('src\D5App.dpr');
    Fx.Put('src\D5App.dpr', Lns(['program D5App;', '', 'uses', '  UD5 in ''UD5.pas'';', '', 'begin', 'end.']));
    Fx.Put('sib\Modern.dpr', Lns(['program Modern;', '', 'begin', 'end.']));
    Fx.Put('sib\Modern.dproj', '<Project><PropertyGroup><ProjectVersion>20.4</ProjectVersion></PropertyGroup></Project>'#10);

    var A: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', 'auto', '--project', Dpr]);
    var AJ: string:= (if A.ExitCode = 0 then A.StdOut else '');
    var AB: Integer:= AJ.IndexOf('{');
    var AV: TJSONValue:= (if AB >= 0 then TJSONObject.ParseJSONValue(AJ.Substring(AB)) else nil);
    var AGot: string;
    try
      AGot:= (if A.ExitCode = 0 then C4Str(AV, 'target_compiler') else 'exit' + IntToStr(A.ExitCode));
    finally
      AV.Free;
    end;
    FRec.Add('auto_dpr', AGot = '13', 'auto on a .dpr with no .dproj: got ' + AGot + '; ' + A.StdErr.Trim);
    FRec.Add('auto_dpr_note', C4Cnt(A.StdErr, 'assuming Delphi 5') = 1, 'the D5 assumption is not noted exactly once on stderr: ' + A.StdErr.Trim);
    var S: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', 'auto', '--project', Fx.P('sib\Modern.dpr')]);
    var SB: Integer:= S.StdOut.IndexOf('{');
    var SV: TJSONValue:= (if SB >= 0 then TJSONObject.ParseJSONValue(S.StdOut.Substring(SB)) else nil);
    var SGot: string;
    try
      SGot:= (if S.ExitCode = 0 then C4Str(SV, 'target_compiler') else 'exit' + IntToStr(S.ExitCode));
    finally
      SV.Free;
    end;
    FRec.Add('auto_sib', SGot = '37', 'auto on a .dpr with a sibling .dproj: got ' + SGot);
    FRec.Add('auto_sib_nonote', not C4Rx(S.StdErr, 'assuming'), 'a sibling .dproj still produced an assumption note: ' + S.StdErr.Trim);
    var N: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', 'auto']);
    FRec.Add('auto_noproj', (N.ExitCode = 2) and C4Rx(N.StdErr, 'needs the owning') and C4Rx(N.StdErr, 'target-compiler 5'),
      'auto with no project: exit=' + IntToStr(N.ExitCode) + ' ' + N.StdErr.Trim);

    var Db5: string:= Fx.P('d5.sqlite');
    var I5: TDLRunResult:= TT2h.Eng(Fx, ['index', '--project', Dpr, '--db', Db5, '--target-compiler', '5', '--library-db', 'none']);
    FRec.Add('idx5_exit', I5.ExitCode = 0, 'index --target-compiler 5: exit=' + IntToStr(I5.ExitCode) + ' ' + I5.StdErr.Trim);
    var Names: string:= ConstNames(Fx, Db5);
    for var K: string in ['K_VER130', 'K_WIN32', 'K_CV13'] do
      FRec.Add('act_' + K, Absent(Names, [K]) = '', 'D5 constant ' + K + ' is not active (have ' + Names + ')');
    for var K: string in ['K_VER370', 'K_WIN64', 'K_MSWINDOWS', 'K_UNICODE', 'K_CONDEXPR'] do
      FRec.Add('ina_' + K, Present(Names, [K]) = '', 'D5 constant ' + K + ' must be inactive (have ' + Names + ')');

    var Db5p: string:= Fx.P('d5p.sqlite');
    TT2h.Eng(Fx, ['index', '--project', Dpr, '--db', Db5p, '--target-compiler', 'VER130', '--platform', 'Win64', '--library-db', 'none']);
    Names:= ConstNames(Fx, Db5p);
    FRec.Add('ver130_win64', Names.Contains(',K_WIN32,') and not Names.Contains(',K_WIN64,'), 'VER130 with --platform Win64: ' + Names);

    var DbAuto: string:= Fx.P('auto.sqlite');
    var IA: TDLRunResult:= TT2h.Eng(Fx, ['index', '--project', Dpr, '--db', DbAuto, '--target-compiler', 'auto', '--library-db', 'none']);
    Names:= ConstNames(Fx, DbAuto);
    FRec.Add('auto_index', (IA.ExitCode = 0) and Names.Contains(',K_VER130,'), 'index auto on the .dpr: exit=' + IntToStr(IA.ExitCode) + ' ' + Names);

    var Db37: string:= Fx.P('d37.sqlite');
    TT2h.Eng(Fx, ['index', '--project', Dpr, '--db', Db37, '--target-compiler', '13', '--library-db', 'none', '--platform', 'Win64']);
    Names:= ConstNames(Fx, Db37);
    FRec.Add('ctl_target13', Names.Contains(',K_VER370,') and Names.Contains(',K_UNICODE,') and Names.Contains(',K_WIN64,') and
      Names.Contains(',K_CONDEXPR,') and not Names.Contains(',K_VER130,'), 'target 13 constants: ' + Names);
    var Db14: string:= Fx.P('d14.sqlite');
    TT2h.Eng(Fx, ['index', '--project', Dpr, '--db', Db14, '--target-compiler', '6', '--library-db', 'none', '--platform', 'Win64']);
    Names:= ConstNames(Fx, Db14);
    FRec.Add('ctl_target6', Names.Contains(',K_WIN64,') and Names.Contains(',K_CONDEXPR,'), 'target 6 constants: ' + Names);

    var L: TDLRunResult:= TT2h.Eng(Fx, ['lint', Fx.P('src\UD5.pas'), '--db', Db5, '--target-compiler', '5', '--library-db', 'none']);
    FRec.Add('lint_status', C4Rx(L.StdErr, 'target-compiler: 13 \(Delphi 5\)'), 'lint status line: ' + L.StdErr.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TargetCompilerD5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TargetCompilerD5Test.H1TargetCompilerD5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TargetCompilerD5Check', [
    'tok01', 'tok02', 'tok03', 'tok04', 'tok05', 'tok06', 'tok07', 'tok08', 'tok09', 'tok10', 'tok11', 'tok12', 'tok13', 'tok14', 'tok15', 'tok16',
    'tok17', 'tok18', 'tok19', 'tok20', 'tok21', 'ctl01', 'ctl02', 'ctl03', 'ctl04', 'ctl05', 'ctl06', 'ctl07', 'unk01', 'unk02', 'unk03', 'unk04',
    'unk05', 'unk06', 'unk07', 'unk08', 'auto_dpr', 'auto_dpr_note', 'auto_sib', 'auto_sib_nonote', 'auto_noproj', 'idx5_exit', 'act_K_VER130',
    'act_K_WIN32', 'act_K_CV13', 'ina_K_VER370', 'ina_K_WIN64', 'ina_K_MSWINDOWS', 'ina_K_UNICODE', 'ina_K_CONDEXPR', 'ver130_win64', 'auto_index',
    'ctl_target13', 'ctl_target6', 'lint_status']);
  TDUnitX.RegisterTestFixture(TDLT2h1TargetCompilerD5Test);

end.
