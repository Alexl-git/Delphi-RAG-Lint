unit DLT.T4e3.FieldrepoHandlers;

/// <summary>Twin of run_fieldrepo_handlers.ps1 : HandlersTests.exe (scanner, regions, renumbering, generated text) plus the CLI scenarios of `repo gen-handlers` (G0..G16), `repo gen-maxlen` (M1..M8) and `repo renumber-regions` (N1..N5), including the dcc32 / dcc64 compile-and-run probes; one test per check of the runner.</summary>
/// <remarks>Port of the runner (PS24-04, TT-HANDLERS 1.54). Every compile goes through the dcc gate (DLT.T4e.Dcc). The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. A missing toolchain or exe is a red check, never a skip. The runner's -SkipUnit / -Exe parameters are not twinned (the battery runs it with neither). A check after an uncaught exception of the runner (its catch) is recorded red with "not reached". Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_handlers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoHandlersTest = class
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
    procedure T4e3FieldrepoHandlersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:unit DLT.T4e.Dcc accepted
  DLT.T4e3.Common;

const
  CHECKS: array[0..65] of string = (
    'U0 the unit tests build',
    'U1 unit tests: SUMMARY pass=N fail=0 and exit 0',
    'G0 control: the untouched fixture runs without generated values',
    'G1 dry run: 5 regions planned, nothing written',
    'G10a a shared handler is refused and named (exit 1)',
    'G10b an event without handler is skipped',
    'G10c code the handler holds by hand is not generated',
    'G2 --apply writes one unit',
    'G3 dcc32: the generated unit compiles and runs',
    'G3 dcc64: the generated unit compiles and runs',
    'G4 outside the regions every byte is kept',
    'G4b the regions are the five expected ones',
    'G4c the copies in the comment and the string are there unchanged',
    'G4d 7-bit ASCII, CRLF only',
    'G5 a second run writes nothing',
    'G6a one region updated, four unchanged',
    'G6b hand code around it survives',
    'G6c compiles and runs with the new body',
    'G16a read-dfm proposes no body for generated code',
    'G16b ... and names the region it left out',
    'G16c repo check: no cycle and no macro finding for member macros',
    'G7a a hand-edited region is refused and named',
    'G7b ... also when the repository now says the same',
    'G7c two hand-edited regions, nothing else to do: file untouched',
    'G7d beside a hand-edited region another one is still written',
    'G8 an end marker that is commented out: refused, file untouched',
    'G9 ANSI text in the unit: refused, not one byte changed',
    'G9 UTF-8 text in the unit: refused, not one byte changed',
    'G9 a BOM: refused, unchanged',
    'G11 --json is one object with the same facts',
    'G12a no --dfm = 2',
    'G12b a missing repository = 1',
    'G12c an unknown dataset = 1',
    'G12d no unit beside the DFM = 1, none created',
    'G12e --dry-run wins over --apply',
    'G13 a handler that AfterScroll names too: refused, not filled',
    'G14a locked: named as not written, the other one as written, exit 1',
    'G14b locked: it is as it was, the other one is done',
    'G14c locked: no temporary file is left',
    'G14d locked: --json says the same',
    'G14a readonly: named as not written, the other one as written, exit 1',
    'G14b readonly: it is as it was, the other one is done',
    'G14c readonly: no temporary file is left',
    'G14d readonly: --json says the same',
    'G15 a form named twice is planned and written once',
    'M1 dry run; the hand-kept constant is noted',
    'M2a written; outside the region every byte is kept',
    'M2b dcc32: the unit compiles, the constants are there',
    'M2b dcc64: the unit compiles, the constants are there',
    'M3 a second run writes nothing',
    'M3b a changed length: updated, compiles, outside kept',
    'M4 a hand-edited region is refused, unchanged',
    'M5 not ASCII: refused, unchanged',
    'M6 no --code-dir = 2; a folder that is missing = 2; a named table without unit = 1',
    'M7 a table named twice: one unit, written',
    'M8 A$B,A_B: the unit of two tables is refused once, both are named, unchanged',
    'M8 A_B: the unit of two tables is refused once, both are named, unchanged',
    'N1 dry run: one region of one unit, nothing written',
    'N2a renamed: exactly the two markers, the comment stays',
    'N2b a second run writes nothing',
    'N2c gen-maxlen finds the renamed section 2; compiles',
    'N2d update-orm regenerates DLFR 2 exactly as DB-RAD 2; DLFR 2a stays',
    'N2e update-orm keeps a region with an unknown id as hand code, unchanged, exit 0',
    'N5 a unit named twice is renamed and written once',
    'N3 not ASCII: refused, unchanged',
    'N4 neither --code-dir nor --in = 2');

  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-04: the runner's own $rsvars (RAD Studio 37.0)
  WANT = 'change=q3|total=7.5 vat=1.5 handy=7|text=<q3>|set=ABC|validate=negative|null=TRUE|calls=TRUE';

type
  /// <summary>One run of the runner: its work folder, engine, fixture and the ordered check recorder.</summary>
  TH = class  // dl:ok god-class@c96f, high-response@c96f -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: one helper class per ported runner script calls many engine entry points by design; its size is the runner size
  strict private
    FSeq: TT4e3Seq;
    FExe: string;
    FWork: string;
    FFix: string;
    FAnsi: TEncoding;
    FCompileLog: string;
    FPas: string;  // dl:ok field-could-be-local@d29c -- REVIEWED 2026-12-23 LINTSWEEP24: test fixture: per-part state kept as fields beside the other Part<N> state, as the runner script variables
    FNew: string;
    FOld: string;  // dl:ok field-could-be-local@d766 -- REVIEWED 2026-12-23 LINTSWEEP24: test fixture: per-part state kept as fields beside the other Part<N> state, as the runner script variables
    FX: string;
    FY: string;
    FInew: string;  // dl:ok field-could-be-local@d2f0 -- REVIEWED 2026-12-23 LINTSWEEP24: test fixture: per-part state kept as fields beside the other Part<N> state, as the runner script variables
    FIold: string;
    FIu: string;
    FO: string;
    FM1: string;  // dl:ok field-could-be-local@2246 -- REVIEWED 2026-12-23 LINTSWEEP24: test fixture: per-part state kept as fields beside the other Part<N> state, as the runner script variables
    function Eng(const pArgs: array of string): TDLProcResult;
    function Out(const pRes: TDLProcResult): string;
    function ReadText(const pFile: string): string;
    procedure WriteText(const pFile, pText: string);
    function Hash(const pFile: string): string;
    procedure Edit(const pFile, pFrom, pTo: string);
    function Outside(const pText: string): string;
    function Dlfr(const pText: string): string;
    function FieldRow(const pName: string; const pKind: string = ''; const pBody: TArray<string> = nil; const pLen: string = '';
      const pEvents: TArray<TArray<string>> = nil): TArray<string>;
    function NewRepo(const pName: string; const pVat: string = '0.2'; const pNoteLen: string = '40'; const pMore: TArray<TArray<string>> = nil): string;
    function Compile(const pDir, pDpr, pDcc: string): Boolean;
    function ProbeOut(const pDir, pDpr, pDcc: string): string;
    function NewForm(const pName: string): string;
    function Gen(const pDir, pRepo: string; const pMore: array of string): TDLProcResult;
    function Two(const pA, pB: string; const pMore: array of string): TDLProcResult;
    function Len(const pMore: array of string; const pRepo: string = ''): TDLProcResult;
    function Renumber(const pMore: array of string): TDLProcResult;
    function Update(const pRepo: string): TDLProcResult;
    function Rx(const pText, pPattern: string): Boolean;
    procedure Part1;
    procedure Part2;
    procedure Part2b;
    procedure Part2c;
    procedure Part3;
    procedure Part4;
  public
    /// <summary>Creates the harness.</summary>
    /// <param name="pSeq">Check recorder; not owned.</param>
    /// <param name="pWork">Private work folder.</param>
    constructor Create(pSeq: TT4e3Seq; const pWork: string);
    /// <summary>Frees the encoding.</summary>
    destructor Destroy; override;
    /// <summary>Runs all four parts of the runner.</summary>
    procedure Execute;
  end;

constructor TH.Create(pSeq: TT4e3Seq; const pWork: string);
begin
  inherited Create;
  FSeq:= pSeq;
  FWork:= pWork;
  FAnsi:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@0943 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
  FFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\handlers');
  FExe:= TDLPaths.EngineExe;
end;

destructor TH.Destroy;
begin
  FAnsi.Free;
  inherited Destroy;
end;

function TH.Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FWork);
end;

function TH.Out(const pRes: TDLProcResult): string;  // dl:ok method-could-be-static@c3cf -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
begin
  Result:= pRes.Both.Replace(#13#10, #10).TrimRight([#10]);
end;

function TH.ReadText(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, FAnsi);
end;

procedure TH.WriteText(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, FAnsi);
end;

function TH.Hash(const pFile: string): string;  // dl:ok method-could-be-static@3043 -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
begin
  Result:= TT4e3.HashOf(pFile);
end;

procedure TH.Edit(const pFile, pFrom, pTo: string);
begin
  var T: string:= ReadText(pFile);
  if not T.Contains(pFrom) then
    raise Exception.Create('Edit: ''' + pFrom + ''' is not in ' + pFile);  // dl:ok raise-bare-exception@7b94 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-04: the runner's own throw; the catch records the failure
  WriteText(pFile, T.Replace(pFrom, pTo));
end;

function TH.Rx(const pText, pPattern: string): Boolean;  // dl:ok method-could-be-static@978a -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]); // the runner's patterns carry (?m) wherever they anchor
end;

function TH.Outside(const pText: string): string;  // dl:ok method-could-be-static@5ddd -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
begin
  Result:= TRegEx.Replace(pText, '^ *\{\$REGION ''DLFR \S+ hash=(?!0123456789abcdef)[0-9a-f]{16}''\}\r\n(?:(?!^ *\{\$ENDREGION).*\r\n)*^ *\{\$ENDREGION ''DLFR \S+''\}\r\n', '', [roMultiLine]);
end;

function TH.Dlfr(const pText: string): string;  // dl:ok method-could-be-static@60b3 -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
begin
  Result:= pText.Replace('{$REGION ''DB-RAD 2''}', '{$REGION ''DLFR 2''}').Replace('{$REGION ''DB-RAD 2 hash=', '{$REGION ''DLFR 2 hash=');
  Result:= Result.Replace('{$ENDREGION ''DB-RAD 2''}', '{$ENDREGION ''DLFR 2''}');
end;

function TH.FieldRow(const pName, pKind: string; const pBody: TArray<string>; const pLen: string;  // dl:ok method-could-be-static@112c -- REVIEWED 2026-12-23 LINTSWEEP24: test helper kept on the fixture class beside its state, mirroring the runner functions
  const pEvents: TArray<TArray<string>>): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Add('[DL_FIELDS_INFO ORDERS|' + pName + ']');
    L.Add('VISIBLE=true');
    L.Add('TRIGGERED=false');
    L.Add('BG_COLOR=false');
    L.Add('FG_COLOR=false');
    L.Add('UNIQUE_FLAG=false');
    if pKind <> '' then
      L.Add('FIELD_KIND=' + pKind);
    L.Add('PRIMARY_KEY=false');
    L.Add('CUSTOM_TYPE=false');
    L.Add('ISCALCULATED=' + (if pKind = '2' then 'true' else 'false'));
    L.Add('ISLOOKUP=false');
    L.Add('ISENUM=false');
    if Length(pBody) > 0 then
    begin
      L.Add('CALC_BODY:');
      for var B: string in pBody do
        L.Add(' |' + B);
    end;
    if pLen <> '' then
      L.Add('CHAR_LENGTH=' + pLen);
    // pEvents: pairs [column, line1, line2 ...] in the fixed order of the runner (GETTEXT, SETTEXT, VALIDATE, CHANGE)
    for var C: string in ['ONGETTEXT_BODY', 'ONSETTEXT_BODY', 'ONVALIDATE_BODY', 'ONCHANGE_BODY'] do
      for var E: TArray<string> in pEvents do
        if (Length(E) > 0) and (E[0] = C) then
        begin
          L.Add(C + ':');
          for var I: Integer:= 1 to High(E) do
            L.Add(' |' + E[I]);
        end;
    L.Add('');
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

function TH.NewRepo(const pName, pVat, pNoteLen: string; const pMore: TArray<TArray<string>>): string;
begin
  var Empty: string:= TPath.Combine(FWork, pName + '.empty.dlrepo');
  var Bk: string:= TPath.Combine(FWork, pName + '.txt');
  Eng(['repo', 'init', '--repo', Empty]);
  Eng(['repo', 'backup', '--repo', Empty, '--output', Bk]);
  var Rows: TArray<TArray<string>>:= [];
  for var M: TArray<string> in pMore do
    Rows:= Rows + [M];
  Rows:= Rows + [
    FieldRow('HANDY', '2', ['{{HANDY}}.AsInteger := 7;']),
    FieldRow('ID', '', [], '', [['ONGETTEXT_BODY', 'Text := {{ID}}.AsString;']]),
    FieldRow('NOTE', '', [], pNoteLen, [['ONGETTEXT_BODY', 'var VOpen := ''<'';', 'Text := VOpen + {{NOTE}}.AsString + ''>'';'],
      ['ONSETTEXT_BODY', '{{NOTE}}.AsString := UpperCase(Text);']]),
    FieldRow('PRICE'),
    FieldRow('QTY', '', [], '', [['ONCHANGE_BODY', '{{NOTE}}.AsString := ''q'' + {{QTY}}.AsString;'],
      ['ONVALIDATE_BODY', 'if {{QTY}}.AsInteger < 0 then', '  raise Exception.Create(''negative'');']]),
    FieldRow('REFNO', '', [], '12'),
    FieldRow('TOTAL', '2', ['if {{QTY}}.IsNull or {{PRICE}}.IsNull then', '  {{TOTAL}}.Clear', 'else',
      '  {{TOTAL}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;']),
    FieldRow('VAT', '2', ['{{VAT}}.AsFloat := {{TOTAL}}.AsFloat * ' + pVat + ';'], '', [['ONGETTEXT_BODY', 'Text := {{VAT}}.AsString;']])];
  var Acc: TStringList:= TStringList.Create;
  try
    for var Line: string in TFile.ReadAllLines(Bk) do
      if Line = '#end DL_FIELDS_INFO 0' then
      begin
        for var Rw: TArray<string> in Rows do
          for var S: string in Rw do
            Acc.Add(S);
        Acc.Add('#end DL_FIELDS_INFO ' + IntToStr(Length(Rows)));
      end
      else if TRegEx.IsMatch(Line, '^#end DL_META \d+$') then  // dl:ok regex-created-in-loop@089e -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      begin
        Acc.Add('[DL_META schema_read_at_utc]');
        Acc.Add('META_VALUE=2026-11-23T00:00:00Z');
        Acc.Add('');
        Acc.Add('#end DL_META ' + IntToStr(StrToInt(Line.Substring(Length('#end DL_META '))) + 1));
      end
      else
        Acc.Add(Line);
    var Txt: string:= string.Join(#10, Acc.ToStringArray) + #10;
    var M: TMatch:= TRegEx.Match(Txt, '(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)', [roSingleLine]);
    if M.Success then
      Txt:= Txt.Replace(M.Value, M.Groups[2].Value + M.Groups[1].Value);
    TT4e3.WriteUtf8(Bk, Txt);
  finally
    Acc.Free;
  end;
  Result:= TPath.Combine(FWork, pName + '.dlrepo');
  var R: TDLProcResult:= Eng(['repo', 'restore', '--repo', Result, '--in', Bk]);
  if R.ExitCode <> 0 then
    raise Exception.Create('restore of ' + pName + ' failed: ' + Out(R));  // dl:ok raise-bare-exception@eb64 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-04: the runner's own throw; the catch records the failure
end;

function TH.Compile(const pDir, pDpr, pDcc: string): Boolean;
begin
  var Cb: string:= TPath.Combine(pDir, 'c_' + pDcc + '.bat');
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'o_' + pDcc));
  TFile.WriteAllText(Cb, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /D "' + pDir + '"'#13#10 +
    pDcc + ' -B -NUo_' + pDcc + ' -Eo_' + pDcc + ' -NSSystem;Winapi;System.Win;Data;FireDAC ' + pDpr + #13#10'echo BUILD_EXITCODE=%errorlevel%'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TT4eDcc.GatedRun('cmd.exe', ['/c', Cb], pDir, T4E_BUILD_TIMEOUT_MS);
  var T: string:= R.Both;
  FCompileLog:= '';
  var N: Integer:= 0;
  for var L: string in TT4e3.Lines(T) do
    if (N < 5) and TRegEx.IsMatch(L, 'Error|Fatal', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@c9b8 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
    begin
      FCompileLog:= FCompileLog + L + ' ';  // dl:ok concat-in-loop@0295 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
      Inc(N);
    end;
  Result:= T.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(T, 'Error: [EF]\d+', [roIgnoreCase]);
end;

function TH.ProbeOut(const pDir, pDpr, pDcc: string): string;
begin
  if not Compile(pDir, pDpr, pDcc) then
    Exit('NOT COMPILED ' + FCompileLog.Trim);
  var Exe: string:= TPath.Combine(pDir, 'o_' + pDcc + '\' + TPath.GetFileNameWithoutExtension(pDpr) + '.exe');
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], pDir);
  var Ls: TArray<string>:= TT4e3.Lines(R.Both);
  while (Length(Ls) > 0) and (Ls[High(Ls)] = '') do
    SetLength(Ls, Length(Ls) - 1);
  Result:= string.Join('|', Ls);
end;

function TH.NewForm(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uGen.pas', 'uGen.dfm', 'HandlersProbe.dpr'] do
    TFile.Copy(TPath.Combine(FFix, F), TPath.Combine(Result, F), True);
end;

function TH.Gen(const pDir, pRepo: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'gen-handlers', '--repo', pRepo, '--dfm', TPath.Combine(pDir, 'uGen.dfm')];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function TH.Two(const pA, pB: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'gen-handlers', '--repo', FX, '--dfm', TPath.Combine(pA, 'uGen.dfm') + ';' + TPath.Combine(pB, 'uGen.dfm')];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function TH.Len(const pMore: array of string; const pRepo: string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'gen-maxlen', '--repo', (if pRepo = '' then FX else pRepo), '--code-dir', FO];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function TH.Renumber(const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'renumber-regions', '--repo', FX, '--code-dir', FO];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function TH.Update(const pRepo: string): TDLProcResult;
begin
  Result:= Eng(['repo', 'update-orm', '--repo', pRepo, '--code-dir', FO, '--table', 'ORDERS', '--apply', '--no-backup', '--overwrite-edited', '2']);
end;

procedure TH.Part1;
begin
  var Bat: string:= TDLPaths.Repo('build\_build_fieldrepo_handlers_tests_local.bat');
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, [FWork]);
  FSeq.Add(B.Both.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(B.Both, 'Error: [EF]\d+'), 'build: ' + Copy(B.Both, Length(B.Both) - 1200, 1200));  // dl:ok large-magic-number@21cf -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
  var U: TDLProcResult:= TT4e3.RunExe(TPath.Combine(FWork, 'HandlersTests.exe'), [], FWork);
  var Sum: string:= TT4e3.LastLine(U.StdOut, '^Summary: ');
  FSeq.Add((U.ExitCode = 0) and TT4e3.Cs(Sum, 'pass=[1-9]\d* fail=0$'), Sum + ' exit=' + IntToStr(U.ExitCode) + ' ' + TT4e3.LastLine(U.StdOut, '^FAIL'));
end;

procedure TH.Part2;
begin
  FX:= NewRepo('x');
  var D: string:= NewForm('form');
  FPas:= TPath.Combine(D, 'uGen.pas');
  FOld:= ReadText(FPas);
  var G0: string:= ProbeOut(D, 'HandlersProbe.dpr', 'dcc64');
  FSeq.Add(G0 = 'change=|total= vat= handy=7|text=|set=|validate=none|null=TRUE|calls=TRUE', G0);
  var R: TDLProcResult:= Gen(D, FX, []);
  var O: string:= Out(R);
  FSeq.Add(Rx(O, '5 inserted') and Rx(O, 'dry run') and (ReadText(FPas) = FOld), O);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED memOrdersID\.OnGetText \(SharedGetText\): .*more than one event'), O);
  FSeq.Add(Rx(O, 'skipped memOrdersVAT\.OnGetText .*assigns no OnGetText'), O);
  FSeq.Add(Rx(O, 'HANDY: the handler holds the same code'), O);
  R:= Gen(D, FX, ['--apply']);
  O:= Out(R);
  FNew:= ReadText(FPas);
  FSeq.Add(Rx(O, 'written: 1 units') and (FNew <> FOld), O);
  for var Dcc: string in ['dcc32', 'dcc64'] do
  begin
    var Got: string:= ProbeOut(D, 'HandlersProbe.dpr', Dcc);
    FSeq.Add(Got = WANT, Got);
  end;
  var Outs: string:= Outside(FNew).Replace('begin Inc(Calls); '#13#10'end;', 'begin Inc(Calls); end;').Replace('  comment } '#13#10'end;', '  comment } end;');
  FSeq.Add(Outs = FOld, 'differs');
  FSeq.Add(TRegEx.Matches(FNew, '^ *\{\$REGION ''DLFR (memOrders\.OnCalcFields|memOrdersNOTE\.OnGetText|memOrdersNOTE\.OnSetText|memOrdersQTY\.OnValidate|memOrdersQTY\.OnChange) hash=(?!0123456789abcdef)',
    [roMultiLine, roIgnoreCase]).Count = 5);
  FSeq.Add(TRegEx.Matches(FNew, 'hash=0123456789abcdef', [roIgnoreCase]).Count = 3);
  var HighByte: Boolean:= False;
  for var Bt: Byte in TFile.ReadAllBytes(FPas) do
    if Bt > 127 then  // dl:ok large-magic-number@7ec2 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
      HighByte:= True;
  FSeq.Add((not HighByte) and not TRegEx.IsMatch(FNew.Replace(#13#10, ''), '[\r\n]'));
  var H: string:= Hash(FPas);
  var T0: TDateTime:= TFile.GetLastWriteTimeUtc(FPas);
  R:= Gen(D, FX, ['--apply']);
  O:= Out(R);
  FSeq.Add(Rx(O, 'written: 0 units') and Rx(O, '5 unchanged') and (Hash(FPas) = H) and (TFile.GetLastWriteTimeUtc(FPas) = T0), O);  // dl:ok float-equality-comparison@9a39 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
  Edit(FPas, '  {$ENDREGION ''DLFR memOrders.OnCalcFields''}'#13#10'end;', '  {$ENDREGION ''DLFR memOrders.OnCalcFields''}'#13#10'  if memOrdersHANDY.AsInteger = 0 then'#13#10'    Calls := 0;'#13#10'end;');
  var Before: string:= ReadText(FPas);
  FY:= NewRepo('y', '0.5');
  R:= Gen(D, FY, ['--apply']);
  O:= Out(R);
  var After: string:= ReadText(FPas);
  FSeq.Add(Rx(O, '1 updated') and Rx(O, '4 unchanged') and Rx(O, 'written: 1 units'), O);
  FSeq.Add(Outside(After) = Outside(Before), 'differs');
  var G6: string:= ProbeOut(D, 'HandlersProbe.dpr', 'dcc64');
  FSeq.Add(G6 = WANT.Replace('vat=1.5', 'vat=3.75'), G6);
  R:= Eng(['repo', 'read-dfm', '--repo', FY, '--dfm', TPath.Combine(D, 'uGen.dfm'), '--direction', 'dfm-to-repo']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and not Rx(O, '^\[\d+\] [^\n]*\|(NOTE|QTY|VAT|TOTAL|HANDY)[ :][^\n]*_BODY[:=]'), O);
  FSeq.Add(Rx(O, 'no CALC_BODY: its code is in the generated region DLFR memOrders\.OnCalcFields') and Rx(O, 'NOTE\.OnGetText: not read: its code is in the generated region DLFR memOrdersNOTE\.OnGetText'), O);
  R:= Eng(['repo', 'check', '--repo', FY]);
  FSeq.Add(not Rx(Out(R), 'calc-|event-'), Out(R));
end;

procedure TH.Part2b;
begin
  var E: string:= NewForm('edited');
  var Epas: string:= TPath.Combine(E, 'uGen.pas');
  Gen(E, FX, ['--apply']);
  Edit(Epas, '* 0.2;', '* 0.3;');
  var M1: string:= TRegEx.Match(ReadText(Epas), '  \{\$REGION ''DLFR memOrders\.OnCalcFields hash=(?!0123).*?ENDREGION ''DLFR memOrders\.OnCalcFields''\}', [roSingleLine, roIgnoreCase]).Value;
  var R: TDLProcResult:= Gen(E, FY, ['--apply']);
  var O: string:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED memOrders\.OnCalcFields .*hand-edited') and (M1 <> '') and ReadText(Epas).Contains(M1), O);
  var Z: string:= NewRepo('z', '0.3');
  O:= Out(Gen(E, Z, ['--apply']));
  FSeq.Add(Rx(O, 'REFUSED memOrders\.OnCalcFields .*hand-edited') and Rx(O, 'written: 0 units'), O);
  Edit(Epas, 'UpperCase(Text)', 'LowerCase(Text)');
  var H: string:= Hash(Epas);
  O:= Out(Gen(E, FX, ['--apply']));
  FSeq.Add(Rx(O, '3 refused') and (Hash(Epas) = H), O);
  var E2: string:= NewForm('edited2');
  var E2pas: string:= TPath.Combine(E2, 'uGen.pas');
  Gen(E2, FX, ['--apply']);
  var T: string:= TRegEx.Replace(ReadText(E2pas), '  \{\$REGION ''DLFR memOrdersNOTE\.OnSetText.*?ENDREGION ''DLFR memOrdersNOTE\.OnSetText''\}'#13#10, '', [roSingleLine, roIgnoreCase]);
  T:= T.Replace('Text := VOpen +', 'Text := ''?'' + VOpen +');
  WriteText(E2pas, T);
  O:= Out(Gen(E2, FX, ['--apply']));
  FSeq.Add(Rx(O, 'REFUSED memOrdersNOTE\.OnGetText') and Rx(O, 'inserted memOrdersNOTE\.OnSetText') and ReadText(E2pas).Contains('''?'' + VOpen'), O);
  var C: string:= NewForm('commented');
  var Cpas: string:= TPath.Combine(C, 'uGen.pas');
  Gen(C, FX, ['--apply']);
  T:= ReadText(Cpas);
  var I: Integer:= T.LastIndexOf('  {$ENDREGION ''DLFR memOrders.OnCalcFields''}');
  WriteText(Cpas, T.Substring(0, I) + '//' + T.Substring(I));
  H:= Hash(Cpas);
  R:= Gen(C, FY, ['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED') and (Hash(Cpas) = H), O);
  for var Idx: Integer:= 0 to 1 do
  begin
    var N: string:= NewForm('nonascii' + (if Idx = 0 then 'ANSI' else 'UTF-8'));
    var Npas: string:= TPath.Combine(N, 'uGen.pas');
    var Ext: string:= (if Idx = 0 then Char($E9) else Char($C3) + Char($A9));
    Edit(Npas, '// hand', '// hand ' + Ext);
    H:= Hash(Npas);
    R:= Gen(N, FX, ['--apply']);
    O:= Out(R);
    FSeq.Add((R.ExitCode = 1) and Rx(O, 'not 7-bit ASCII') and (Hash(Npas) = H), O);
  end;
  var Nb: string:= NewForm('bom');
  var Nbpas: string:= TPath.Combine(Nb, 'uGen.pas');
  TFile.WriteAllBytes(Nbpas, TBytes.Create($EF, $BB, $BF) + TFile.ReadAllBytes(Nbpas));
  H:= Hash(Nbpas);
  R:= Gen(Nb, FX, ['--apply']);
  FSeq.Add((R.ExitCode = 1) and (Hash(Nbpas) = H), Out(R));
  R:= Gen(NewForm('json'), FX, ['--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.Both);
  try
    var Ins: Integer:= 0;
    if Assigned(J) then
    begin
      var Rg: TJSONArray:= J.FindValue('units[0].regions') as TJSONArray;
      if Assigned(Rg) then
        for var K: Integer:= 0 to Rg.Count - 1 do
          if Rg.Items[K].GetValue<string>('state') = 'inserted' then
            Inc(Ins);
    end;
    FSeq.Add(Assigned(J) and (TT4e3.JsonStr(J, 'refused') = '1') and (TT4e3.JsonStr(J, 'not_written') = '0') and (TT4e3.JsonStr(J, 'units[0].written') = 'false') and  // dl:ok boolean-expression-complexity@a782 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the and-chain is the runner assertion transcribed one to one
      (TT4e3.JsonStr(J, 'written') = '0') and (Ins = 5), Out(R));
  finally
    J.Free;
  end;
  FSeq.Add(Eng(['repo', 'gen-handlers', '--repo', FX]).ExitCode = 2);
  FSeq.Add(Gen(TPath.Combine(FWork, 'form'), TPath.Combine(FWork, 'nope.dlrepo'), []).ExitCode = 1);
  FSeq.Add(Gen(TPath.Combine(FWork, 'form'), FX, ['--dataset', 'nope']).ExitCode = 1);
  var Nn: string:= NewForm('nounit');
  TFile.Delete(TPath.Combine(Nn, 'uGen.pas'));
  FSeq.Add((Gen(Nn, FX, ['--apply']).ExitCode = 1) and not TFile.Exists(TPath.Combine(Nn, 'uGen.pas')));
  var Nd: string:= NewForm('dry');
  H:= Hash(TPath.Combine(Nd, 'uGen.pas'));
  R:= Gen(Nd, FX, ['--apply', '--dry-run']);
  FSeq.Add((Hash(TPath.Combine(Nd, 'uGen.pas')) = H) and Rx(Out(R), 'dry run'), Out(R));
  var Nm: string:= NewForm('multi');
  Edit(TPath.Combine(Nm, 'uGen.dfm'), '    OnCalcFields = memOrdersCalcFields', '    AfterScroll = memOrdersCalcFields'#13#10'    OnCalcFields = memOrdersCalcFields');
  R:= Gen(Nm, FX, ['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED memOrders\.OnCalcFields \(memOrdersCalcFields\): .*more than one event') and
    not Rx(ReadText(TPath.Combine(Nm, 'uGen.pas')), 'DLFR memOrders\.OnCalcFields hash=(?!0123)'), O);
end;

procedure TH.Part2c;
begin
  for var How: string in ['locked', 'readonly'] do
  begin
    var A: string:= NewForm(How + 'A');
    var B: string:= NewForm(How + 'B');
    var Apas: string:= TPath.Combine(A, 'uGen.pas');
    var H: string:= Hash(Apas);
    var Lock: TFileStream:= nil;
    if How = 'locked' then
      Lock:= TFileStream.Create(Apas, fmOpenRead or fmShareDenyWrite)
    else
      FileSetAttr(Apas, faReadOnly);
    try
      var R: TDLProcResult:= Two(A, B, ['--apply']);
      var O: string:= Out(R);
      FSeq.Add((R.ExitCode = 1) and Rx(O, 'NOT WRITTEN ' + TRegEx.Escape(Apas) + ': ') and Rx(O, '^  written ' + TRegEx.Escape(TPath.Combine(B, 'uGen.pas'))) and
        Rx(O, 'written: 1 units, NOT WRITTEN: 1 units') and Rx(O, '10 inserted'), O);
      FSeq.Add((Hash(Apas) = H) and (ReadText(TPath.Combine(B, 'uGen.pas')) = FNew));
      FSeq.Add((Length(TDirectory.GetFileSystemEntries(A)) = 3) and (Length(TDirectory.GetFileSystemEntries(B)) = 3));
      R:= Two(A, B, ['--apply', '--json']);
      var J: TJSONObject:= TT4e3.JsonObj(R.Both);
      try
        FSeq.Add((R.ExitCode = 1) and Assigned(J) and (TT4e3.JsonStr(J, 'not_written') = '1') and (TT4e3.JsonStr(J, 'written') = '0') and  // dl:ok boolean-expression-complexity@1a76 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the and-chain is the runner assertion transcribed one to one
          (TT4e3.JsonStr(J, 'units[0].error') <> '') and (TT4e3.JsonStr(J, 'units[1].error') = ''), Out(R));
      finally
        J.Free;
      end;
    finally
      if Assigned(Lock) then
        Lock.Free
      else
        FileSetAttr(Apas, faNormal);
    end;
  end;
  var Ta: string:= NewForm('twice');
  var R2: TDLProcResult:= Two(Ta, Ta.ToUpper, ['--apply']);
  var O2: string:= Out(R2);
  FSeq.Add(Rx(O2, '^1 units, 1 to write, 0 unchanged, 5 inserted') and Rx(O2, 'written: 1 units') and (ReadText(TPath.Combine(Ta, 'uGen.pas')) = FNew), O2);
end;

procedure TH.Part3;
begin
  FO:= TPath.Combine(FWork, 'orm');
  TDirectory.CreateDirectory(FO);
  FIu:= TPath.Combine(FO, 'iORDERS.pas');
  TFile.Copy(TPath.Combine(FFix, 'iORDERS.pas'), FIu);
  FIold:= ReadText(FIu);
  var R: TDLProcResult:= Len([]);
  var O: string:= Out(R);
  FSeq.Add((R.ExitCode = 0) and (ReadText(FIu) = FIold) and Rx(O, 'ORDERS_REFNO_MAXLEN is declared by hand as 11, the repository says 12') and Rx(O, 'inserted 2a \(ORDERS\)'), O);
  R:= Len(['--apply']);
  O:= Out(R);
  FInew:= ReadText(FIu);
  FSeq.Add((R.ExitCode = 0) and (FInew <> FIold) and (Outside(FInew) = FIold), O);
  TFile.WriteAllText(TPath.Combine(FO, 'P.dpr'), 'program P;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses iORDERS in ''iORDERS.pas'';'#13#10'begin'#13#10 +
    '  Writeln(ORDERS_NOTE_MAXLEN, '' '', ORDERS_REFNO_MAXLEN);'#13#10'end.'#13#10, TEncoding.ASCII);
  for var Dcc: string in ['dcc32', 'dcc64'] do
  begin
    var Got: string:= ProbeOut(FO, 'P.dpr', Dcc);
    FSeq.Add(Got = '40 11', Got);
  end;
  var H: string:= Hash(FIu);
  O:= Out(Len(['--apply']));
  FSeq.Add(Rx(O, 'written: 0 units') and (Hash(FIu) = H), O);
  var Q: string:= NewRepo('q', '0.2', '50');
  O:= Out(Len(['--apply'], Q));
  var Got3: string:= ProbeOut(FO, 'P.dpr', 'dcc64');
  FSeq.Add((Got3 = '50 11') and (Outside(ReadText(FIu)) = FIold), Got3 + ' ' + O);
  Edit(FIu, 'NOTE_MAXLEN = 50', 'NOTE_MAXLEN = 51');
  H:= Hash(FIu);
  R:= Len(['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED 2a .*hand-edited') and (Hash(FIu) = H), O);
  WriteText(FIu, FIold.Replace('Hand-kept', 'Hand-k' + Char($E9) + 'pt'));
  H:= Hash(FIu);
  R:= Len(['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'not 7-bit ASCII') and (Hash(FIu) = H), O);
  FSeq.Add((Eng(['repo', 'gen-maxlen', '--repo', FX]).ExitCode = 2) and (Eng(['repo', 'gen-maxlen', '--repo', FX, '--code-dir', TPath.Combine(FWork, 'nope')]).ExitCode = 2) and
    (Len(['--table', 'NOPE']).ExitCode = 1));
  WriteText(FIu, FIold);
  R:= Len(['--table', 'ORDERS,orders', '--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and Rx(O, '^1 units, 1 to write') and Rx(O, 'written: 1 units') and (ReadText(FIu) = FInew), O);
  var Ab: string:= TPath.Combine(FO, 'iA_B.pas');
  WriteText(Ab, FIold.Replace('iORDERS', 'iA_B'));
  H:= Hash(Ab);
  var More: TArray<TArray<string>>:= [];
  for var Pair: Integer:= 0 to 1 do
  begin
    var Rw: TArray<string>:= FieldRow('F', '', [], (if Pair = 0 then '5' else '6'));
    for var K: Integer:= 0 to High(Rw) do
      Rw[K]:= Rw[K].Replace('ORDERS', (if Pair = 0 then 'A$B' else 'A_B'));
    More:= More + [Rw];
  end;
  var Two2: string:= NewRepo('two', '0.2', '40', More);
  for var Tn: string in ['A$B,A_B', 'A_B'] do
  begin
    R:= Len(['--table', Tn, '--apply'], Two2);
    O:= Out(R);
    FSeq.Add((R.ExitCode = 1) and Rx(O, 'REFUSED iA_B.pas: the unit belongs to more than one table: A\$B, A_B') and Rx(O, '^1 units, 0 to write') and (Hash(Ab) = H), O);
  end;
  TFile.Delete(Ab);
end;

procedure TH.Part4;
begin
  WriteText(FIu, FIold);
  var R: TDLProcResult:= Renumber([]);
  var O: string:= Out(R);
  FSeq.Add((R.ExitCode = 0) and Rx(O, 'updated 1 regions') and (ReadText(FIu) = FIold), O);
  R:= Renumber(['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and (ReadText(FIu) = Dlfr(FIold)), O);
  var H: string:= Hash(FIu);
  R:= Renumber(['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and Rx(O, 'written: 0 units') and (Hash(FIu) = H), O);
  R:= Len(['--apply']);
  var Got: string:= ProbeOut(FO, 'P.dpr', 'dcc64');
  FSeq.Add(Got = '40 11', Got + ' ' + Out(R));
  FM1:= TRegEx.Match(ReadText(FIu), '\{\$REGION ''DLFR 2a hash=.*?ENDREGION ''DLFR 2a''\}', [roSingleLine, roIgnoreCase]).Value;
  var U: string:= NewRepo('u', '0.2', '40', [FieldRow('AAA', '1')]);
  R:= Update(U);
  var Upd: string:= ReadText(FIu);
  WriteText(FIu, FIold);
  Len(['--apply']);
  var R2: TDLProcResult:= Update(U);
  FSeq.Add((R.ExitCode = 0) and Rx(Out(R), '1 changed') and Rx(Out(R2), '1 changed') and (Upd <> Dlfr(FIold)) and (Upd = Dlfr(ReadText(FIu))) and (FM1 <> '') and Upd.Contains(FM1),  // dl:ok boolean-expression-complexity@63a7 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the and-chain is the runner assertion transcribed one to one
    Out(R) + ' ' + Out(R2));
  WriteText(FIu, FIold.Replace('''DB-RAD 2''', '''DB-RAD 99'''));
  H:= Hash(FIu);
  R:= Update(U);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and not Rx(O, 'REFUSED') and Rx(O, '1 unchanged') and (Hash(FIu) = H), O);
  WriteText(FIu, FIold);
  R:= Eng(['repo', 'renumber-regions', '--repo', FX, '--in', FIu + ';' + FIu.ToUpper, '--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 0) and Rx(O, '^1 units, 1 to write') and Rx(O, 'written: 1 units') and (ReadText(FIu) = Dlfr(FIold)), O);
  WriteText(FIu, FIold.Replace('Hand-kept', 'Hand-k' + Char($E9) + 'pt'));
  H:= Hash(FIu);
  R:= Renumber(['--apply']);
  O:= Out(R);
  FSeq.Add((R.ExitCode = 1) and Rx(O, 'not 7-bit ASCII') and (Hash(FIu) = H), O);
  FSeq.Add(Eng(['repo', 'renumber-regions', '--repo', FX]).ExitCode = 2);
end;

procedure TH.Execute;
begin
  if not TFile.Exists(RSVARS) then
  begin
    FSeq.Add(False, 'rsvars.bat not found (no Delphi toolchain)', True);
    Exit;
  end;
  try
    Part1;
    Part2;
    Part2b;
    Part2c;
    Part3;
    Part4;
  except
    on E: Exception do
      FSeq.Add(False, 'exception: ' + E.Message, True);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3fieldrepohandlers');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  var H: TH:= TH.Create(Seq, Fx.Work);
  try
    H.Execute;
  finally
    H.Free;
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoHandlersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoHandlersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoHandlersTest.T4e3FieldrepoHandlersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoHandlersCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoHandlersTest);

end.
