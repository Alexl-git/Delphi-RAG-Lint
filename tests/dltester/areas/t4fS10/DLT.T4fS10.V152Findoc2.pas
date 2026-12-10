unit DLT.T4fS10.V152Findoc2;

/// <summary>Twin of run_v152_FINDOC2.ps1 (1.52 lane FINDOC2): the doc-apply follow-ups of FINDOC. STALE: `document --project` on an index whose fact sources changed since indexing (a callee unit rewritten, no reindex) REPORTS it in a dry run (a WARN naming the file, exit 0, the preview still rendered; --json carries staleFactSources), REFUSES --apply and document-all --apply (exit 1, every file byte-identical) and works with --apply --reindex. REIDX-JSON: `--apply --reindex --json` prints ONE JSON document on stdout. D2-JSON: the D-2 stale-anchor retry under --json (--qname and --unit) keeps stdout one JSON document while its line goes to stderr. TEXT-CTRL: text mode keeps the Reindexing and D-2 lines on stdout.</summary>
/// <remarks>Twin of run_v152_FINDOC2.ps1. 24 checks, 1:1 with the runner. Every engine call is a spawned process in the fixture folder with stdout and stderr kept apart (the runner writes the ErrorRecords to a file); "ONE JSON document" is asserted strictly (exactly one top-level value and nothing else on stdout). Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FINDOC2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V152Findoc2Test = class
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
    procedure T1S10Findoc2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdJsonCtl = 'STALE-JSON control: fresh index -> staleFactSources is 0';
  IdDryCtl = 'STALE-DRY control: fresh preview cites ECoreFail';
  IdDryExit = 'STALE-DRY exit 0 (report, not refuse)';
  IdDryWarn = 'STALE-DRY names the stale fact source in a WARN';
  IdDryPrev = 'STALE-DRY the preview is still rendered';
  IdDryNone = 'STALE-DRY wrote nothing';
  IdJsonOne = 'STALE-JSON stdout is ONE JSON document';
  IdJsonGe1 = 'STALE-JSON staleFactSources >= 1';
  IdApplyRef = 'STALE-APPLY refused, exit 1';
  IdApplySame = 'STALE-APPLY every file byte-identical';
  IdAllRef = 'STALE-ALL document-all --apply refused, exit 1';
  IdAllSame = 'STALE-ALL every file byte-identical';
  IdFixExit = 'STALE-FIX --apply --reindex: exit 0';
  IdFixCite = 'STALE-FIX the written block cites ECoreFail';
  IdReOne = 'REIDX-JSON stdout parses as ONE JSON document';
  IdReCtl = 'REIDX-JSON control: the run applied';
  IdTextRe = 'TEXT-CTRL text mode still prints the Reindexing notes on stdout';
  IdD2OneQ = 'D2-JSON --qname stdout parses as ONE JSON document';
  IdD2RetQ = 'D2-JSON --qname control: the D-2 retry fired (stderr)';
  IdD2WrQ = 'D2-JSON --qname control: the unit was written';
  IdD2OneU = 'D2-JSON --unit stdout parses as ONE JSON document';
  IdD2RetU = 'D2-JSON --unit control: the D-2 retry fired (stderr)';
  IdD2WrU = 'D2-JSON --unit control: the unit was written';
  IdTextD2 = 'TEXT-CTRL text mode still prints the D-2 line on stdout';
  ShiftLines = 6;

type
  /// <summary>One fixture project: root, DB, project and the two units.</summary>
  TFix = record
    Root: string;
    Db: string;
    Proj: string;
    Core: string;
    App: string;
  end;

  /// <summary>One engine call with stdout and stderr apart.</summary>
  TOut = record
    Out: string;
    Err: string;
    Code: Integer;
  end;

var
  GEng: string;
  GFx: TC4Fx;

procedure WriteAscii(const pPath: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

function NewFixture(const pName: string): TFix;
begin
  Result.Root:= GFx.P(pName);
  TDirectory.CreateDirectory(Result.Root + '\_D-RAG');
  Result.Core:= Result.Root + '\uCore.pas';
  Result.App:= Result.Root + '\uApp.pas';
  Result.Proj:= Result.Root + '\App.dpr';
  Result.Db:= TT4fDb.Guard(Result.Root + '\_D-RAG\App.sqlite');
  WriteAscii(Result.Core, ['unit uCore;', 'interface', 'uses System.SysUtils;', 'type', '  ECoreFail = class(Exception);',
    'procedure Raiser(const N: Integer);', 'implementation', 'procedure Raiser(const N: Integer);', 'begin',
    '  if N > 1 then raise ECoreFail.Create(''core'');', 'end;', 'end.']);
  WriteAscii(Result.App, ['unit uApp;', 'interface', '/// <summary>Runs the app.</summary>', 'function AppDo(const N: Integer): Integer;',
    'implementation', 'uses uCore;', 'function AppDo(const N: Integer): Integer;', 'begin', '  Raiser(N);', '  Result := N;', 'end;', 'end.']);
  WriteAscii(Result.Proj, ['program App;', 'uses', '  uCore in ''uCore.pas'',', '  uApp in ''uApp.pas'';', 'begin', '  Writeln(AppDo(1));', 'end.']);
  TDLProcess.Run(GEng, ['index', '--project', Result.Proj, '--db', Result.Db], Result.Root);
end;

function Cat(const pA, pB: array of string): TArray<string>;
begin
  SetLength(Result, Length(pA) + Length(pB));
  for var I: Integer:= 0 to High(pA) do Result[I]:= pA[I];
  for var I: Integer:= 0 to High(pB) do Result[Length(pA) + I]:= pB[I];
end;

function Run(const pFx: TFix; const pArgs: array of string): TOut;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, Cat(pArgs, ['--db', pFx.Db]), pFx.Root);
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.Code:= R.ExitCode;
end;

{ True when pText is exactly ONE JSON document (one top-level object or array, nothing else but white space) that parses. }
function IsOneJson(const pText: string): Boolean;
begin
  var Depth: Integer:= 0;
  var Tops: Integer:= 0;
  var InStr: Boolean:= False;
  var Esc: Boolean:= False;
  for var C: Char in pText do
  begin
    if InStr then
    begin
      if Esc then Esc:= False
      else if C = '\' then Esc:= True
      else if C = '"' then InStr:= False;
    end
    else if C = '"' then
    begin
      if Depth = 0 then Exit(False);
      InStr:= True;
    end
    else if (C = '{') or (C = '[') then
    begin
      if Depth = 0 then Inc(Tops);
      Inc(Depth);
    end
    else if (C = '}') or (C = ']') then Dec(Depth)
    else if (Depth = 0) and not CharInSet(C, [' ', #9, #10, #13]) then Exit(False);
  end;
  if (Tops <> 1) or (Depth <> 0) then Exit(False);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  Result:= V <> nil;
  V.Free;
end;

{ The numeric staleFactSources of a one-document output (-1 when absent or no document). }
function StaleCount(const pText: string): Integer;
begin
  Result:= -1;
  if not IsOneJson(pText) then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if (V is TJSONObject) and (TJSONObject(V).GetValue('staleFactSources') <> nil) then
      Result:= StrToIntDef(TJSONObject(V).GetValue('staleFactSources').Value, -1);
  finally
    V.Free;
  end;
end;

procedure ShiftImpl(const pPath: string; pN: Integer);
begin
  var L: TList<string>:= TList<string>.Create;
  L.AddRange(TFile.ReadAllLines(pPath));
  try
    var I: Integer:= L.IndexOf('implementation');
    for var K: Integer:= 0 to pN - 1 do L.Insert(I + 1, '{ shifted ' + IntToStr(K) + ' }');
    WriteAscii(pPath, L.ToArray);
  finally
    L.Free;
  end;
end;

function Snap(const pFx: TFix): string;
begin
  Result:= TFile.ReadAllText(pFx.Core) + '|' + TFile.ReadAllText(pFx.App);
end;

function Rx(const pText, pPat: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPat, [roIgnoreCase]);
end;

function FirstLineMatching(const pText, pPat: string): string;
begin
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, pPat) then Exit(L);
  Result:= '';
end;

procedure D2Mode(pRec: TC4Rec; const pMode, pIdOne, pIdRetry, pIdWritten: string);
begin
  var Fx: TFix:= NewFixture('d2' + pMode);
  TFile.WriteAllText(Fx.App, '{ shifted }'#13#10 + TFile.ReadAllText(Fx.App), TEncoding.ASCII);
  var Sel: TArray<string>:= ['--unit', Fx.App];
  if pMode = 'qname' then Sel:= ['--qname', 'uApp.AppDo'];
  var Args1: TArray<string>:= Cat(['document'], Sel);
  var Args2: TArray<string>:= Cat(Args1, ['--apply', '--json', '--no-backup']);
  var C: TOut:= Run(Fx, Args2);
  pRec.Add(pIdOne, IsOneJson(C.Out), 'out=' + Copy(C.Out, 1, 200));  // dl:ok large-magic-number@fcf2, magic-literal@fcf2 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  pRec.Add(pIdRetry, Rx(C.Err, 'reindexing and retrying once'));
  pRec.Add(pIdWritten, Rx(TFile.ReadAllText(Fx.App), 'drag-lint:auto'), 'exit ' + IntToStr(C.Code));
end;

procedure TDLT4fS10V152Findoc2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GFx:= TC4Fx.Create('t4fS10-findoc2');
  try
    GEng:= TT3.Exe;
    // (a)+(d) stale fact sources: dry run reports, --apply refuses
    var Fx: TFix:= NewFixture('stale');
    var Fresh: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--json']);
    FRec.Add(IdJsonCtl, StaleCount(Fresh.Out) = 0, 'out=' + Fresh.Out.Trim);
    var F0: TOut:= Run(Fx, ['document', '--project', Fx.Proj]);
    FRec.Add(IdDryCtl, Rx(F0.Out, 'ECoreFail'));

    ShiftImpl(Fx.Core, ShiftLines);
    var Before: string:= Snap(Fx);
    var D: TOut:= Run(Fx, ['document', '--project', Fx.Proj]);
    var All: string:= D.Out + D.Err;
    FRec.Add(IdDryExit, D.Code = 0, 'exit ' + IntToStr(D.Code));
    FRec.Add(IdDryWarn, Rx(All, 'WARN -- \d+ file\(s\) this run reads facts from changed since it was indexed[^\r\n]*uCore\.pas'), FirstLineMatching(All, 'WARN|REFUSED'));
    FRec.Add(IdDryPrev, Rx(D.Out, 'pass --apply to write'));
    FRec.Add(IdDryNone, Snap(Fx) = Before);

    var DJ: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--json']);
    FRec.Add(IdJsonOne, IsOneJson(DJ.Out), 'out=' + DJ.Out.Trim);
    FRec.Add(IdJsonGe1, StaleCount(DJ.Out) >= 1);

    var A: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--apply', '--no-backup']);
    FRec.Add(IdApplyRef, (A.Code = 1) and Rx(A.Out + A.Err, 'REFUSED'), 'exit ' + IntToStr(A.Code));
    FRec.Add(IdApplySame, Snap(Fx) = Before);

    var AA: TOut:= Run(Fx, ['document-all', '--apply', '--no-backup']);
    FRec.Add(IdAllRef, (AA.Code = 1) and Rx(AA.Out + AA.Err, 'REFUSED'), 'exit ' + IntToStr(AA.Code));
    FRec.Add(IdAllSame, Snap(Fx) = Before);

    var R: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--apply', '--reindex', '--no-backup']);
    FRec.Add(IdFixExit, R.Code = 0, 'exit ' + IntToStr(R.Code) + ' ' + FirstLineMatching(R.Out + R.Err, 'REFUSED'));
    FRec.Add(IdFixCite, Rx(TFile.ReadAllText(Fx.App), 'cref="ECoreFail"'));

    // (b) --apply --reindex --json: one JSON document
    Fx:= NewFixture('reidx');
    var B: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--apply', '--reindex', '--json', '--no-backup']);
    FRec.Add(IdReOne, IsOneJson(B.Out), 'non-JSON lines on stdout: ' + Copy(B.Out, 1, 200));  // dl:ok large-magic-number@3f9a, magic-literal@3f9a -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
    FRec.Add(IdReCtl, (B.Code = 0) and Rx(TFile.ReadAllText(Fx.App), 'drag-lint:auto'), 'exit ' + IntToStr(B.Code));
    Fx:= NewFixture('reidxt');
    var BT: TOut:= Run(Fx, ['document', '--project', Fx.Proj, '--apply', '--reindex', '--no-backup']);
    FRec.Add(IdTextRe, Rx(BT.Out, 'Reindexing \(INCREMENTAL\)'));

    // (c) D-2 stale-anchor retry under --json
    D2Mode(FRec, 'qname', IdD2OneQ, IdD2RetQ, IdD2WrQ);
    D2Mode(FRec, 'unit', IdD2OneU, IdD2RetU, IdD2WrU);
    Fx:= NewFixture('d2text');
    TFile.WriteAllText(Fx.App, '{ shifted }'#13#10 + TFile.ReadAllText(Fx.App), TEncoding.ASCII);
    var CT: TOut:= Run(Fx, ['document', '--qname', 'uApp.AppDo', '--apply', '--no-backup']);
    FRec.Add(IdTextD2, Rx(CT.Out, 'reindexing and retrying once'));
  finally
    FreeAndNil(GFx);
  end;
end;

procedure TDLT4fS10V152Findoc2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V152Findoc2Test.T1S10Findoc2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10Findoc2Check', [IdJsonCtl, IdDryCtl, IdDryExit, IdDryWarn, IdDryPrev, IdDryNone, IdJsonOne, IdJsonGe1, IdApplyRef, IdApplySame, IdAllRef, IdAllSame,
    IdFixExit, IdFixCite, IdReOne, IdReCtl, IdTextRe, IdD2OneQ, IdD2RetQ, IdD2WrQ, IdD2OneU, IdD2RetU, IdD2WrU, IdTextD2]);
  TDUnitX.RegisterTestFixture(TDLT4fS10V152Findoc2Test);

end.
