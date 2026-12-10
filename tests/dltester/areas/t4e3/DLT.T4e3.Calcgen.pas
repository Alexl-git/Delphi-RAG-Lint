unit DLT.T4e3.Calcgen;

/// <summary>Twin of run_fieldrepo_calcgen.ps1 : CalcGenTests.exe (built gated) plus repo gen-calc on the calcgen fixture form (the volatile OnCalcFields region, dependency order, hand edits, cycle, gen-handlers conversion and skip, --select, --json, usage) with the generated form compiled by dcc64 (gated) and run; 29 checks -> 29 tests.</summary>
/// <remarks>Port of run_fieldrepo_calcgen.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner never stops on a red check; the twin mirrors that. The runner's "FATAL exe not found" (exit 2) is F0, its "rsvars.bat not found" throw is F1. An exception inside a step is the runner's catch ("runner" check): it is recorded red and ends the sequence. The runner's SkipUnit / SkipCompile switches are not set, so U0 / U1 / K0 / K3 / K5c always run. Unit sources are read and written as Windows-1252 like the runner. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_calcgen.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3CalcgenTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3CalcgenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common;

const
  CHECKS: array[0..28] of string = (
    'F0 engine exe present',
    'F1 Delphi toolchain present (rsvars.bat)',
    'U0 the unit tests build',
    'U1 unit tests (Summary pass>=1 fail=0, exit 0)',
    'K0 control: the untouched fixture compiles and runs without calculated values',
    'K1 dry run: one change, the plan line, nothing written, exit 0',
    'K2a --apply writes the unit and a backup',
    'K2b ONE region, volatile, no hash',
    'K2c the bodies in dependency order TOTAL, VAT, GROSS (the DFM says GROSS, VAT, TOTAL)',
    'K2d macros expanded to the field components',
    'K2e the hand code before the region is kept',
    'K2f 7-bit ASCII, CRLF only',
    'K3 FORM COMPILE: the generated handler compiles (dcc64) and computes in dependency order',
    'K4 a second run writes nothing',
    'K5a the hand edit inside is overwritten and counted',
    'K5b the hand code after the region survives',
    'K5c ... and the unit still compiles and runs',
    'K6 a cycle refuses the dataset and names it (exit 1), nothing written',
    'K7a control: gen-handlers writes its HASHED region where there is none',
    'K7b gen-calc converts it to volatile (reported)',
    'K8 gen-handlers SKIPS a handler with a volatile region: no second region, file untouched',
    'K9a a selection of another plan: exit 1, nothing written',
    'K9b a selection without the plan line: exit 2, nothing written',
    'K9c --dry-run wins over --select',
    'K9d the plan line and id 1 write the region',
    'K10 --json: verb, plan, one change, mode dry-run, one inserted region',
    'K11a no --dfm: exit 2',
    'K11b a repository that does not exist: exit 1',
    'K12 an unassigned OnCalcFields is skipped and named, never created');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  WANT = 'total=7.5 vat=1.5 gross=9 calls=TRUE';
  ERR_RX = 'Error: [EF]\d+';
  DEFAULT_VAT = '{{VAT}}.AsFloat := {{TOTAL}}.AsFloat * 0.2;';

var
  GWork: string;
  GFixDir: string;
  GAnsi: TEncoding;

function JsonFromText(const pText: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function ReadText(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, GAnsi);
end;

procedure WriteText(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, GAnsi);
end;

procedure EditText(const pFile, pFrom, pTo: string);
begin
  var T: string:= ReadText(pFile);
  if not T.Contains(pFrom) then
    raise Exception.Create('Edit: ' + pFrom + ' is not in ' + pFile);  // dl:ok raise-bare-exception@28f9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the path comes from the area scratch folder or the repo tree the twin is testing, never from outside input
  WriteText(pFile, T.Replace(pFrom, pTo));
end;

function FieldRow(const pName, pKind: string; const pBody: array of string): TArray<string>;
begin
  Result:= ['[DL_FIELDS_INFO LINES|' + pName + ']', 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false'];
  if pKind <> '' then
    Result:= Result + ['FIELD_KIND=' + pKind];
  Result:= Result + ['PRIMARY_KEY=false', 'CUSTOM_TYPE=false', 'ISCALCULATED=' + (if pKind = '2' then 'true' else 'false'), 'ISLOOKUP=false', 'ISENUM=false'];
  if Length(pBody) > 0 then
  begin
    Result:= Result + ['CALC_BODY:'];
    for var B: string in pBody do
      Result:= Result + [' |' + B];
  end;
  Result:= Result + [''];
end;

function NewRepo(const pName, pVat: string): string;
begin
  var Empty: string:= TPath.Combine(GWork, pName + '.empty.dlrepo');
  var Bk: string:= TPath.Combine(GWork, pName + '.txt');
  Eng(['repo', 'init', '--repo', Empty]);
  Eng(['repo', 'backup', '--repo', Empty, '--output', Bk]);
  var Fields: TArray<TArray<string>>:= [
    FieldRow('GROSS', '2', ['{{GROSS}}.AsFloat := {{TOTAL}}.AsFloat + {{VAT}}.AsFloat;']),
    FieldRow('ID', '', []),
    FieldRow('PRICE', '', []),
    FieldRow('QTY', '', []),
    FieldRow('TOTAL', '2', ['if {{QTY}}.IsNull or {{PRICE}}.IsNull then', '  {{TOTAL}}.Clear', 'else',
      '  {{TOTAL}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;']),
    FieldRow('VAT', '2', [pVat])];
  var Out_: TArray<string>:= [];
  for var L: string in TFile.ReadAllLines(Bk) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$', [roIgnoreCase]);
    if L = '#end DL_FIELDS_INFO 0' then
    begin
      for var Row: TArray<string> in Fields do
        Out_:= Out_ + Row;
      Out_:= Out_ + ['#end DL_FIELDS_INFO ' + IntToStr(Length(Fields))];
    end
    else if M.Success then
      Out_:= Out_ + ['[DL_META schema_read_at_utc]', 'META_VALUE=2026-11-30T00:00:00Z', '', '#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1)]
    else
      Out_:= Out_ + [L];
  end;
  var Txt: string:= string.Join(#10, Out_) + #10;
  var Mm: TMatch:= TRegEx.Match(Txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)', [roIgnoreCase]);
  if Mm.Success then
    Txt:= Txt.Replace(Mm.Value, Mm.Groups[2].Value + Mm.Groups[1].Value);
  TT4e3.WriteUtf8(Bk, Txt);
  Result:= TPath.Combine(GWork, pName + '.dlrepo');
  var R: TDLProcResult:= Eng(['repo', 'restore', '--repo', Result, '--in', Bk]);
  if R.ExitCode <> 0 then
    raise Exception.Create('restore of ' + pName + ' failed: ' + R.StdOut);  // dl:ok raise-bare-exception@6ad1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
end;

function NewForm(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uCalc.pas', 'uCalc.dfm', 'CalcProbe.dpr'] do
    TFile.Copy(TPath.Combine(GFixDir, F), TPath.Combine(Result, F), True);
end;

function ProbeOut(const pDir: string): string;
begin
  var C: TDLProcResult:= TT4eDcc.Dcc64(pDir, 'CalcProbe.dpr', '-NSSystem;Winapi;System.Win;Data;FireDAC');
  var Exe: string:= TPath.Combine(pDir, 'bin\CalcProbe.exe');
  var Log: string:= '';
  var N: Integer:= 0;
  for var L: string in TT4e3.Lines(C.Both) do
    if (N < 5) and TT4e3.Rx(L, 'Error|Fatal') then // dl:ok magic-literal@7b00 -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own first-5-error-lines window
    begin
      Log:= Log + ' ' + L;
      Inc(N);
    end;
  if not (TT4eDcc.BuildOk(C.Both, ['BUILD_EXITCODE=0'], ERR_RX) and TFile.Exists(Exe)) then
    Exit('NOT COMPILED ' + Log.Trim);
  var R: TDLProcResult:= TT4e3.RunExe(Exe, [], pDir);
  var Ls: TArray<string>:= TT4e3.Lines(R.StdOut);
  while (Length(Ls) > 0) and (Ls[High(Ls)] = '') do
    SetLength(Ls, Length(Ls) - 1);
  Result:= string.Join('|', Ls);
end;

function Gen(const pDir, pRepo: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'gen-calc', '--repo', pRepo, '--dfm', TPath.Combine(pDir, 'uCalc.dfm')];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function Regions(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '(?m)^ *\{\$REGION ''DLFR memLines\.OnCalcFields[ '']').Count;
end;

function Backups(const pDir: string): Integer;
begin
  Result:= 0;
  for var F: string in TDirectory.GetFiles(pDir, 'uCalc.pas*') do
    if not SameText(TPath.GetFileName(F), 'uCalc.pas') then
      Inc(Result);
end;

procedure PartTwoA(pSeq: TT4e3Seq; const pX: string);
begin
  var D: string:= NewForm('form');
  var Pas: string:= TPath.Combine(D, 'uCalc.pas');
  var Old: string:= ReadText(Pas);
  var Got: string:= ProbeOut(D);
  pSeq.Add(Got = 'total= vat= gross= calls=TRUE', Got);
  var R: TDLProcResult:= Gen(D, pX, []);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '(?m)^# plan [0-9a-f]{16}\r?$')
    and TT4e3.Rx(R.StdOut, '(?m)^\[1\] insert memLines\.OnCalcFields \(TdmCalc\.memLinesCalcFields\)\r?$') and TT4e3.Rx(R.StdOut, 'dry run') and (ReadText(Pas) = Old), R.StdOut);
  R:= Gen(D, pX, ['--apply']);
  var New_: string:= ReadText(Pas);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'written .*uCalc\.pas') and (New_ <> Old) and (Backups(D) = 1), R.StdOut);
  pSeq.Add((Regions(New_) = 1) and New_.Contains('{$REGION ''DLFR memLines.OnCalcFields volatile''}') and not TT4e3.Rx(New_, 'hash='), New_);
  var IT: Integer:= Pos('begin // TOTAL', New_) - 1;
  var IV: Integer:= Pos('begin // VAT', New_) - 1;
  var IG: Integer:= Pos('begin // GROSS', New_) - 1;
  pSeq.Add((IT > 0) and (IT < IV) and (IV < IG), Format('%d %d %d', [IT, IV, IG]));
  pSeq.Add(New_.Contains('memLinesGROSS.AsFloat := memLinesTOTAL.AsFloat + memLinesVAT.AsFloat;') and not TT4e3.Rx(New_, '\{\{'));
  pSeq.Add(New_.Contains('begin'#13#10'  Inc(Calls);'#13#10'  {$REGION'));
  var Bytes: TBytes:= TFile.ReadAllBytes(Pas);
  var High8: Integer:= 0;
  for var B: Byte in Bytes do
    if B > 127 then // dl:ok magic-literal@caf6, large-magic-number@caf6 -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own 7-bit ASCII test; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Inc(High8);
  var Bare: string:= New_.Replace(#13#10, '');
  pSeq.Add((High8 = 0) and (Pos(#13, Bare) = 0) and (Pos(#10, Bare) = 0));  // dl:ok pos-for-contains@e8c8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner Pos test one-to-one
  Got:= ProbeOut(D);
  pSeq.Add(Got = WANT, Got);
  var H: string:= TT4e3.HashOf(Pas);
  R:= Gen(D, pX, ['--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '0 changes, 1 unchanged') and TT4e3.Rx(R.StdOut, 'written 0') and (TT4e3.HashOf(Pas) = H), R.StdOut);
  EditText(Pas, '  {$ENDREGION ''DLFR memLines.OnCalcFields''}'#13#10'end;',
    '  {$ENDREGION ''DLFR memLines.OnCalcFields''}'#13#10'  if memLinesGROSS.AsFloat > 100 then'#13#10'    memLinesGROSS.AsFloat := 100;'#13#10'end;');
  EditText(Pas, '* 0.2;', '* 0.3; // mine');
  R:= Gen(D, pX, ['--apply']);
  var After: string:= ReadText(Pas);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '\[1\] update memLines\.OnCalcFields') and TT4e3.Rx(R.StdOut, 'volatile: 1 hand-edited lines replaced')
    and not After.Contains('// mine') and After.Contains('* 0.2;'), R.StdOut);
  pSeq.Add(After.Contains('{$ENDREGION ''DLFR memLines.OnCalcFields''}'#13#10'  if memLinesGROSS.AsFloat > 100 then'#13#10'    memLinesGROSS.AsFloat := 100;'#13#10'end;'));
  Got:= ProbeOut(D);
  pSeq.Add(Got = WANT, Got);
end;

procedure PartTwoB(pSeq: TT4e3Seq; const pX: string);
begin
  var Cyc: string:= NewRepo('cyc', '{{VAT}}.AsFloat := {{GROSS}}.AsFloat * 0.2;');
  var C: string:= NewForm('cycle');
  var Cpas: string:= TPath.Combine(C, 'uCalc.pas');
  var H: string:= TT4e3.HashOf(Cpas);
  var R: TDLProcResult:= Gen(C, Cyc, ['--apply']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'REFUSED memLines\.OnCalcFields .*calc cycle (GROSS -> VAT -> GROSS|VAT -> GROSS -> VAT)') and (TT4e3.HashOf(Cpas) = H), R.StdOut);
  var K: string:= NewForm('convert');
  var Kpas: string:= TPath.Combine(K, 'uCalc.pas');
  R:= Eng(['repo', 'gen-handlers', '--repo', pX, '--dfm', TPath.Combine(K, 'uCalc.dfm'), '--apply']);
  var Hashed: string:= ReadText(Kpas);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'inserted memLines\.OnCalcFields') and TT4e3.Rx(Hashed, '\{\$REGION ''DLFR memLines\.OnCalcFields hash=[0-9a-f]{16}''\}'), R.StdOut);
  R:= Gen(K, pX, ['--apply']);
  var Conv: string:= ReadText(Kpas);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '\[1\] update memLines\.OnCalcFields') and TT4e3.Rx(R.StdOut, 'note: converted: the hashed region is volatile now')  // dl:ok boolean-expression-complexity@cd4d -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and (Regions(Conv) = 1) and Conv.Contains('memLines.OnCalcFields volatile''}') and not TT4e3.Rx(Conv, 'hash='), R.StdOut);
  H:= TT4e3.HashOf(Kpas);
  R:= Eng(['repo', 'gen-handlers', '--repo', pX, '--dfm', TPath.Combine(K, 'uCalc.dfm'), '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'skipped memLines\.OnCalcFields .*volatile') and (TT4e3.HashOf(Kpas) = H), R.StdOut);
end;

procedure PartTwoC(pSeq: TT4e3Seq; const pX: string);
begin
  var S: string:= NewForm('select');
  var Spas: string:= TPath.Combine(S, 'uCalc.pas');
  var R: TDLProcResult:= Gen(S, pX, []);
  var Plan: string:= TRegEx.Match(R.StdOut, '(?m)^# plan ([0-9a-f]{16})\r?$').Groups[1].Value;
  var Sel: string:= TPath.Combine(GWork, 'sel.txt');
  TT4e3.WriteUtf8(Sel, '# plan 0000000000000000'#13#10'1'#13#10);
  var H: string:= TT4e3.HashOf(Spas);
  R:= Gen(S, pX, ['--select', Sel]);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'make the selection from a new dry run') and (TT4e3.HashOf(Spas) = H), R.StdOut);
  TT4e3.WriteUtf8(Sel, '1'#13#10);
  R:= Gen(S, pX, ['--select', Sel]);
  pSeq.Add((R.ExitCode = 2) and (TT4e3.HashOf(Spas) = H), R.StdOut);
  TT4e3.WriteUtf8(Sel, '# plan ' + Plan + #13#10'1'#13#10);
  R:= Gen(S, pX, ['--select', Sel, '--dry-run']);
  pSeq.Add((R.ExitCode = 0) and (TT4e3.HashOf(Spas) = H), R.StdOut);
  R:= Gen(S, pX, ['--select', Sel]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 1, written 1') and (Regions(ReadText(Spas)) = 1), R.StdOut);
  var J: string:= NewForm('json');
  R:= Gen(J, pX, ['--json']);
  var O: TJSONObject:= JsonFromText(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (O <> nil) and (TT4e3.JsonStr(O, 'verb') = 'gen-calc') and TT4e3.Rx(TT4e3.JsonStr(O, 'plan'), '^[0-9a-f]{16}$')  // dl:ok boolean-expression-complexity@0df9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(O, 'changes') = '1') and (TT4e3.JsonStr(O, 'mode') = 'dry-run') and (TT4e3.JsonStr(O, 'regions[0].state') = 'inserted')
      and (TT4e3.JsonStr(O, 'regions[0].id') = '1') and (TT4e3.JsonStr(O, 'written') = 'false'), R.StdOut);
  finally
    O.Free;
  end;
  R:= Eng(['repo', 'gen-calc', '--repo', pX]);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, '--dfm'), R.StdOut);
  R:= Gen(J, TPath.Combine(GWork, 'nope.dlrepo'), []);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'does not exist'), R.StdOut);
  var N: string:= NewForm('unassigned');
  EditText(TPath.Combine(N, 'uCalc.dfm'), '    OnCalcFields = memLinesCalcFields'#13#10, '');
  H:= TT4e3.HashOf(TPath.Combine(N, 'uCalc.pas'));
  R:= Gen(N, pX, ['--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'skipped memLines\.OnCalcFields .*assigns no OnCalcFields') and (TT4e3.HashOf(TPath.Combine(N, 'uCalc.pas')) = H), R.StdOut);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  GFixDir:= TDLPaths.Repo('tests\fixtures\fieldrepo\calcgen');
  GAnsi:= TEncoding.GetEncoding(1252); // dl:ok magic-literal@c83d, large-magic-number@c83d -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own Windows-1252 code page for the unit sources; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  try
    try
      if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine exe not found', True) then
        Exit;
      if not pSeq.Add(TT4eDcc.Available, 'rsvars.bat not found (no Delphi toolchain)', True) then
        Exit;
      TT4e3.BuildSoft(pSeq, 'build\_build_fieldrepo_calcgen_tests_local.bat', [pWork], ERR_RX);
      var UExe: string:= TPath.Combine(pWork, 'CalcGenTests.exe');
      var Sum: string:= '';
      var Code: Integer:= -1;
      if TFile.Exists(UExe) then
      begin
        var U: TDLProcResult:= TT4e3.RunExe(UExe, [], pWork);
        Code:= U.ExitCode;
        Sum:= TT4e3.LastLine(U.StdOut, '^Summary: ');
      end;
      pSeq.Add((Code = 0) and TT4e3.Rx(Sum, 'pass=[1-9]\d* fail=0$'), 'exit=' + IntToStr(Code) + ' ' + Sum);
      var X: string:= NewRepo('x', DEFAULT_VAT);
      PartTwoA(pSeq, X);
      PartTwoB(pSeq, X);
      PartTwoC(pSeq, X);
    except
      on E: Exception do
        pSeq.Add(False, 'runner: ' + E.Message, True);
    end;
  finally
    GAnsi.Free;
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3calcgen');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3CalcgenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3CalcgenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3CalcgenTest.T4e3CalcgenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3CalcgenCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3CalcgenTest);

end.