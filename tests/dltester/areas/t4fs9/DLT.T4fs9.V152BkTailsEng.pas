unit DLT.T4fs9.V152BkTailsEng;

/// <summary>Twin of run_v152_BK-TAILS-ENG.ps1: three engine tails of 1.52 -- X: an unindexed .groupproj peer that lists a unit withholds unused-global / member-could-be-private and says so once on stderr; C: columns are CHARACTER (UTF-16) columns after non-ASCII text (a .dfm parse DIAG, invisible-char after a non-BMP character, deprecated-rtl-function and field-by-name-in-loop after a blanked inactive directive); R: `var B:= Br[K]` on a generic dictionary types B as the dictionary's value type.</summary>
/// <remarks>Twin of run_v152_BK-TAILS-ENG.ps1. 17 checks as the runner (1:1: X1-X5, C1, C2, C2c, C3, C3c, C4, C4c, R1-R5, same conditions). Every call is spawned on the hermetic engine copy against scratch folders (the runner's tests\lint\xproj copy and generated C / R fixtures); no real DB is read. The Windows-1252 and UTF-8 sources are written as bytes exactly as the runner does. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TAILS-ENG.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9V152BkTailsEngTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TailsEngCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  UG = 'unused-global';
  MP = 'member-could-be-private';
  WinCodePage = 1252;
  E9 = #$E9;
  DiagColumn = 19;
  FirstStrPasLine = 16;
  FirstFieldLine = 18;
  DetailLen = 300;
  ColAfterNonBmp = 6;
  ColAsciiTwin = 5;
  RegexWord = '\b';

type
  TFinding = record
    Rule: string;
    Msg: string;
    Line: Integer;
    Col: Integer;
  end;

  TLintOut = record
    F: TArray<TFinding>;
    Err: string;
  end;

function ParseFindings(const pRaw: string): TArray<TFinding>;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pRaw.Trim);
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
      begin
        var F: TFinding;
        F.Rule:= '';
        F.Msg:= '';
        F.Line:= 0;
        F.Col:= 0;
        E.TryGetValue<string>('rule', F.Rule);
        E.TryGetValue<string>('message', F.Msg);
        E.TryGetValue<Integer>('start_line', F.Line);
        E.TryGetValue<Integer>('start_col', F.Col);
        Result:= Result + [F];
      end;
  finally
    V.Free;
  end;
end;

function Hits(const pF: TArray<TFinding>; const pRule, pWord: string): Integer;
begin
  Result:= 0;
  for var F: TFinding in pF do
    if (F.Rule = pRule) and TRegEx.IsMatch(F.Msg, RegexWord + pWord + RegexWord, [roIgnoreCase]) then
      Inc(Result);
end;

function At(const pF: TArray<TFinding>; const pRule: string; pLine: Integer): TArray<TFinding>;
begin
  Result:= nil;
  for var F: TFinding in pF do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Result:= Result + [F];
end;

function PeerLines(const pErr: string): Integer;
begin
  Result:= 0;
  for var L: string in pErr.Split([#10]) do
    if TRegEx.IsMatch(L, 'App2', [roIgnoreCase]) and TRegEx.IsMatch(L, 'no index', [roIgnoreCase]) then
      Inc(Result);
end;

function ColsOf(const pF: TArray<TFinding>): string;
begin
  Result:= '';
  for var F: TFinding in pF do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(F.Col);
end;

procedure TDLT4fs9V152BkTailsEngTest.SetupFixture;
const
  UnitLines: array[0..21] of string = ('unit uCol;', '', 'interface', '', 'procedure P1(PC: PChar; Q: TObject);', '', 'implementation', '', 'uses SysUtils, DB;', '',
    'procedure P1(PC: PChar; Q: TObject);', 'var', '  S: string;', '  I: Integer;', 'begin',
    '  {$IFDEF NEVER_DEFINED_X} ~~~ {$ENDIF} S:= StrPas(PC);',
    '  {$IFDEF NEVER_DEFINED_X} eee {$ENDIF} S:= StrPas(PC);',
    '  for I:= 0 to 3 do begin {$IFDEF NEVER_DEFINED_X} ~~~ {$ENDIF} S:= TDataSet(Q).FieldByName(''a'').AsString; end;',
    '  for I:= 0 to 3 do begin {$IFDEF NEVER_DEFINED_X} eee {$ENDIF} S:= TDataSet(Q).FieldByName(''b'').AsString; end;',
    'end;', '', 'end.');
  GenLines: array[0..31] of string = ('unit uGen;', '', 'interface', '', 'uses System.Generics.Collections;', '', 'type', '  TBranch = class', '  public', '    Side: string;', '  end;', '',
    'procedure Go(const D: TDictionary<string, TBranch>; const Lst: TList<TBranch>; const Rev: TDictionary<TBranch, string>);', '', 'implementation', '',
    'procedure Go(const D: TDictionary<string, TBranch>; const Lst: TList<TBranch>; const Rev: TDictionary<TBranch, string>);', 'begin',
    '  var Br:= TObjectDictionary<string, TBranch>.Create;', '  var B:= Br[''x''];', '  B.Side:= ''r1'';', '  var C:= D[''y''];', '  C.Side:= ''r2'';',
    '  var G: TBranch:= Br[''v''];', '  G.Side:= ''r3'';', '  var L0:= Lst[0];', '  L0.Side:= ''r4'';', '  var K:= Rev[nil];', '  K.Side:= ''r5'';', 'end;', '', 'end.');
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-tailseng');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    // ---------------- X: unindexed groupproj peer ----------------
    Fx.CopyFixture('tests\lint\xproj', 'x');
    var P1: string:= Fx.P('x\App1\App1.dproj');
    var Real1: string:= TT4fDb.Guard(Fx.P('x\App1\_D-RAG\App1.sqlite'));
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Real1));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', P1, '--db', Real1], True);
    Assert.AreEqual(0, Ix.ExitCode, 'FATAL: index App1 failed ' + Copy(Ix.Both, 1, DetailLen));
    var LintX: TFunc<string, TLintOut>:= function(pRule: string): TLintOut
      begin
        var R: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Real1, '--project', P1, '--json', '--no-stand-down', '--rule', pRule], True);
        Result.F:= ParseFindings(R.StdOut);
        Result.Err:= R.StdErr;
      end;
    var U: TLintOut:= LintX(UG);
    FRec.Add('X1 unindexed peer lists UShared: UsedOnlyByApp2 + UsedNowhere withheld', (Hits(U.F, UG, 'UsedOnlyByApp2') = 0) and (Hits(U.F, UG, 'UsedNowhere') = 0),
      'only=' + IntToStr(Hits(U.F, UG, 'UsedOnlyByApp2')) + ' nowhere=' + IntToStr(Hits(U.F, UG, 'UsedNowhere')));
    FRec.Add('X2 one stderr info line names the unindexed peer App2', PeerLines(U.Err) = 1, 'lines=' + IntToStr(PeerLines(U.Err)) + ' err=' + Copy(U.Err, 1, DetailLen));
    var M: TLintOut:= LintX(MP);
    FRec.Add('X3 member-could-be-private: WriteChunk + OnlyLocal withheld', (Hits(M.F, MP, 'WriteChunk') = 0) and (Hits(M.F, MP, 'OnlyLocal') = 0),
      'wc=' + IntToStr(Hits(M.F, MP, 'WriteChunk')) + ' ol=' + IntToStr(Hits(M.F, MP, 'OnlyLocal')));
    // X4: App2 still unindexed, but it no longer lists UShared (dproj + dpr stripped).
    var D2: string:= Fx.P('x\App2\App2.dproj');
    var P2: string:= Fx.P('x\App2\App2.dpr');
    var SdBytes: TBytes:= TFile.ReadAllBytes(D2);
    var SpBytes: TBytes:= TFile.ReadAllBytes(P2);
    var Utf8: TEncoding:= TUTF8Encoding.Create(False);
    try
      var Sd: string:= TFile.ReadAllText(D2);
      var Sp: string:= TFile.ReadAllText(P2);
      TFile.WriteAllText(D2, TRegEx.Replace(Sd, '^\s*<DCCReference Include="\.\.\\App1\\UShared\.pas"/>\r?\n', '', [roMultiLine]), Utf8);
      TFile.WriteAllText(P2, Sp.Replace('UShared in ''..\App1\UShared.pas'',', ''), Utf8);
      var U4: TLintOut:= LintX(UG);
      FRec.Add('X4 control: unindexed peer NOT listing UShared -> UsedOnlyByApp2 fires, no peer line', (Hits(U4.F, UG, 'UsedOnlyByApp2') = 1) and (PeerLines(U4.Err) = 0),
        'hits=' + IntToStr(Hits(U4.F, UG, 'UsedOnlyByApp2')) + ' lines=' + IntToStr(PeerLines(U4.Err)));
    finally
      Utf8.Free;
      TFile.WriteAllBytes(D2, SdBytes);
      TFile.WriteAllBytes(P2, SpBytes);
    end;
    // X5: no groupproj -> App2 is no peer at all -> the finding fires (pre-1.52 behaviour).
    TFile.Move(Fx.P('x\Group.groupproj'), Fx.P('x\Group.groupproj.off'));
    var U5: TLintOut:= LintX(UG);
    FRec.Add('X5 control: no groupproj -> UsedOnlyByApp2 fires', Hits(U5.F, UG, 'UsedOnlyByApp2') = 1, 'hits=' + IntToStr(Hits(U5.F, UG, 'UsedOnlyByApp2')));

    // ---------------- C: character columns ----------------
    var Cp: TEncoding:= TEncoding.GetEncoding(WinCodePage);
    var Bom8: TEncoding:= TUTF8Encoding.Create(False);
    try
      var UnitText: string:= string.Join(#13#10, UnitLines).Replace('~', E9);
      TDirectory.CreateDirectory(Fx.P('c'));
      TFile.WriteAllBytes(Fx.P('c\uCol.pas'), Cp.GetBytes(UnitText));
      var DfmText: string:= 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Caption = ''~~~'' @@@'#13#10'end'#13#10;
      TFile.WriteAllBytes(Fx.P('c\uCol.dfm'), Cp.GetBytes(DfmText.Replace('~', E9)));
      var Txt: string:= 'unit uTxt;'#13#10'interface'#13#10'implementation'#13#10'// ' + #$D83D#$DE00 + #$200B + 'x'#13#10'// a' + #$200B + 'x'#13#10'end.'#13#10;
      var Body: TBytes:= Bom8.GetBytes(Txt);
      TFile.WriteAllBytes(Fx.P('c\uTxt.pas'), TEncoding.UTF8.GetPreamble + Body);
      var CDb: string:= TT4fDb.Guard(Fx.P('c.sqlite'));
      var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('c'), '--db', CDb], True);
      var DCol: Integer:= -1;
      var DiagFirst: string:= '';
      for var L: string in Idx.Both.Split([#10]) do
        if TRegEx.IsMatch(L, 'uCol\.dfm\((\d+),(\d+)\): parse error', [roIgnoreCase]) then
        begin
          DiagFirst:= L;
          DCol:= StrToInt(TRegEx.Match(L, 'uCol\.dfm\((\d+),(\d+)\)', [roIgnoreCase]).Groups[2].Value);
          Break;
        end;
      FRec.Add('C1 .dfm parse-error DIAG prints the character column 19 (byte column 22)', DCol = DiagColumn, 'got=' + IntToStr(DCol) + ' line=' + DiagFirst);
      var LintC: TFunc<string, TArray<TFinding>>:= function(pFile: string): TArray<TFinding>
        begin
          Result:= ParseFindings(TT3.Go(Fx, ['lint', Fx.P('c\' + pFile), '--db', CDb, '--json'], True).StdOut);
        end;
      var T: TArray<TFinding>:= LintC('uTxt.pas');
      var I4: TArray<TFinding>:= At(T, 'invisible-char', 4);
      var I5: TArray<TFinding>:= At(T, 'invisible-char', 5);
      FRec.Add('C2 invisible-char after U+1F600 is at UTF-16 column 6', (Length(I4) = 1) and (I4[0].Col = ColAfterNonBmp), 'got=' + ColsOf(I4));
      FRec.Add('C2c control: ASCII twin stays at column 5', (Length(I5) = 1) and (I5[0].Col = ColAsciiTwin), 'got=' + ColsOf(I5));
      var Lines: TArray<string>:= UnitText.Split([#13#10]);
      var UF: TArray<TFinding>:= LintC('uCol.pas');
      var Want16: Integer:= Lines[15].IndexOf('StrPas') + 1;
      var Want17: Integer:= Lines[16].IndexOf('StrPas') + 1;
      var R16: TArray<TFinding>:= At(UF, 'deprecated-rtl-function', FirstStrPasLine);
      var R17: TArray<TFinding>:= At(UF, 'deprecated-rtl-function', FirstStrPasLine + 1);
      FRec.Add('C3 deprecated-rtl-function after a blanked non-ASCII directive: character column', (Length(R16) = 1) and (R16[0].Col = Want16), 'want=' + IntToStr(Want16) + ' got=' + ColsOf(R16));
      FRec.Add('C3c control: ASCII twin column', (Length(R17) = 1) and (R17[0].Col = Want17), 'want=' + IntToStr(Want17) + ' got=' + ColsOf(R17));
      var Want18: Integer:= Lines[17].IndexOf('FieldByName') + 1;
      var Want19: Integer:= Lines[18].IndexOf('FieldByName') + 1;
      var F18: TArray<TFinding>:= At(UF, 'field-by-name-in-loop', FirstFieldLine);
      var F19: TArray<TFinding>:= At(UF, 'field-by-name-in-loop', FirstFieldLine + 1);
      FRec.Add('C4 field-by-name-in-loop after a blanked non-ASCII directive: character column', (Length(F18) = 1) and (F18[0].Col = Want18), 'want=' + IntToStr(Want18) + ' got=' + ColsOf(F18));
      FRec.Add('C4c control: ASCII twin column', (Length(F19) = 1) and (F19[0].Col = Want19), 'want=' + IntToStr(Want19) + ' got=' + ColsOf(F19));
    finally
      Cp.Free;
      Bom8.Free;
    end;

    // ---------------- R: generic dictionary indexer types an inline var ----------------
    Fx.Put('r\uGen.pas', string.Join(#13#10, GenLines));
    var RDb: string:= TT4fDb.Guard(Fx.P('r.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('r'), '--db', RDb], True);
    var Q: string:= 'SELECT r.receiver_text AS rcv, s.qualified_name AS target FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.name_text = ''Side'' AND r.receiver_text IS NOT NULL AND r.receiver_text <> ''''';
    var Raw: string:= TT3.Go(Fx, ['sql', '--db', RDb, '--query', Q, '--json'], True).StdOut;
    var Bound: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
    try
      var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Trim);
      try
        if J <> nil then
        begin
          var Names: TArray<string>:= nil;
          var Cs: TJSONValue:= J.FindValue('columns');
          if Cs is TJSONArray then
            for var C: TJSONValue in TJSONArray(Cs) do
              Names:= Names + [(if C is TJSONString then TJSONString(C).Value else C.GetValue<string>('name', ''))];
          var IRcv: Integer:= -1;
          var ITg: Integer:= -1;
          for var K: Integer:= 0 to High(Names) do
          begin
            if SameText(Names[K], 'rcv') and (IRcv < 0) then IRcv:= K;
            if SameText(Names[K], 'target') and (ITg < 0) then ITg:= K;
          end;
          var Rs: TJSONValue:= J.FindValue('rows');
          if (Rs is TJSONArray) and (IRcv >= 0) and (ITg >= 0) then
            for var Row: TJSONValue in TJSONArray(Rs) do
              if Row is TJSONArray then
              begin
                var A: TJSONArray:= TJSONArray(Row);
                var Rcv: string:= (if A.Items[IRcv] is TJSONNull then '' else A.Items[IRcv].Value);
                var Tg: string:= (if A.Items[ITg] is TJSONNull then '' else A.Items[ITg].Value);
                if Tg <> '' then
                  Bound.AddOrSetValue(Rcv, Tg)
                else if not Bound.ContainsKey(Rcv) then
                  Bound.Add(Rcv, '');
              end;
        end;
      finally
        J.Free;
      end;
      var Got: TFunc<string, string>:= function(pRcv: string): string
        begin
          if not Bound.TryGetValue(pRcv, Result) then
            Result:= '';
        end;
      FRec.Add('R1 var B:= Br[K] (Br an inline TObjectDictionary) -> B.Side binds TBranch.Side', Got('B') = 'uGen.TBranch.Side', 'got=''' + Got('B') + '''');
      FRec.Add('R2 var C:= D[K] (D a TDictionary parameter) -> C.Side binds', Got('C') = 'uGen.TBranch.Side', 'got=''' + Got('C') + '''');
      FRec.Add('R3 control: written type var G: TBranch:= Br[K] binds', Got('G') = 'uGen.TBranch.Side', 'got=''' + Got('G') + '''');
      FRec.Add('R4 control: var L0:= Lst[0] on TList<TBranch> binds', Got('L0') = 'uGen.TBranch.Side', 'got=''' + Got('L0') + '''');
      FRec.Add('R5 negative: TDictionary<TBranch, string>[K] is a string -- K.Side stays unbound', Got('K') <> 'uGen.TBranch.Side', 'got=''' + Got('K') + '''');
    finally
      Bound.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9V152BkTailsEngTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9V152BkTailsEngTest.T1TailsEngCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TailsEngCheck', ['X1 unindexed peer lists UShared: UsedOnlyByApp2 + UsedNowhere withheld', 'X2 one stderr info line names the unindexed peer App2',
    'X3 member-could-be-private: WriteChunk + OnlyLocal withheld', 'X4 control: unindexed peer NOT listing UShared -> UsedOnlyByApp2 fires, no peer line',
    'X5 control: no groupproj -> UsedOnlyByApp2 fires', 'C1 .dfm parse-error DIAG prints the character column 19 (byte column 22)',
    'C2 invisible-char after U+1F600 is at UTF-16 column 6', 'C2c control: ASCII twin stays at column 5',
    'C3 deprecated-rtl-function after a blanked non-ASCII directive: character column', 'C3c control: ASCII twin column',
    'C4 field-by-name-in-loop after a blanked non-ASCII directive: character column', 'C4c control: ASCII twin column',
    'R1 var B:= Br[K] (Br an inline TObjectDictionary) -> B.Side binds TBranch.Side', 'R2 var C:= D[K] (D a TDictionary parameter) -> C.Side binds',
    'R3 control: written type var G: TBranch:= Br[K] binds', 'R4 control: var L0:= Lst[0] on TList<TBranch> binds',
    'R5 negative: TDictionary<TBranch, string>[K] is a string -- K.Side stays unbound']);
  TDUnitX.RegisterTestFixture(TDLT4fs9V152BkTailsEngTest);

end.
