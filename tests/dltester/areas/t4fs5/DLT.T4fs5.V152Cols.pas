unit DLT.T4fs5.V152Cols;

/// <summary>Twin of run_v152_COLS.ps1 (1.52 COLS): the consumers of index columns after EXTGAPS2 made every .pas index column a CHARACTER (UTF-16) column while tree-sitter still reports UTF-8 BYTE columns. Every fixture is a BOM-less Windows-1252 file with e-acute characters EARLIER on the line than the name under test. (L) LSP definition on `B.Foo` resolves TB.Foo, rename on `B.Foo` renames TB.Foo (not TA.Foo) and the call-line edit sits on the UTF-16 column, an ASCII line still resolves; (N) `method-pascalcase --fix --apply` renames a method declared after non-ASCII text (decl, impl header, call) and the ASCII-line method too, the non-ASCII comment survives byte for byte; (U) `unwith --plan` qualifies a with-member after non-ASCII text.</summary>
/// <remarks>11 checks as the runner (1:1; the U arm is the runner's SKIP without the platform library). The runner's -LibraryDb is a scratch COPY of the platform library DB (DLT.T3s5b.Common TT3s5bLib: one copy per process, never the real file). The LSP arm is a scripted stdin session (TT4fRpc.LspSession) on a scratch project DB. DRAGLINT_RENAME_TEST_UNGATED=1 is set for the spawned engines and restored. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_COLS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5V152ColsTest = class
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
    procedure T1V152ColsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

const
  UngatedVar = 'DRAGLINT_RENAME_TEST_UNGATED';
  IdFixL = 'L: fixture indexed';
  IdL1 = 'L1: definition on B.Foo after four non-ASCII chars names Foo (TB.Foo among the answers)';
  IdL3 = 'L3: control -- definition on A.Foo (ASCII line) names Foo';
  IdL2 = 'L2: rename on B.Foo after non-ASCII chars renames TB.Foo (its decl lines + the call)';
  IdL2c = 'L2: the call-line edit sits on the UTF-16 column of Foo';
  IdFixN = 'N: fixture indexed';
  IdN1 = 'N1: the method after non-ASCII text is renamed (decl, impl header, call)';
  IdN2 = 'N2: control -- the ASCII-line method is renamed too';
  IdN3 = 'N3: the non-ASCII comment survives byte for byte';
  IdU1 = 'U1: the with-site is a candidate (nothing refused)';
  IdU2 = 'U2: Alpha (after the non-ASCII comment) and Beta are both bound and prefixed';
  TextL = 'unit uCols;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA = class'#13#10'    procedure Foo;'#13#10'  end;'#13#10'  TB = class'#13#10'    procedure Foo;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TA.Foo;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure TB.Foo;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Driver;'#13#10'var'#13#10'  A: TA;'#13#10'  B: TB;'#13#10 +
    'begin'#13#10'  A := TA.Create;'#13#10'  B := TB.Create;'#13#10'  { ~~~~ } B.Foo;'#13#10'  A.Foo;'#13#10'end;'#13#10#13#10'end.'#13#10;
  TextN = 'unit uNam;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TNam = class'#13#10'  public'#13#10'    { caf~ } procedure doIt;'#13#10'    procedure goOn;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TNam.doIt;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure TNam.goOn;'#13#10'begin'#13#10'  doIt;'#13#10'end;'#13#10#13#10'end.'#13#10;
  TextU = 'unit uWith;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TRec = record'#13#10'    Alpha: Integer;'#13#10'    Beta : Integer;'#13#10'  end;'#13#10#13#10'procedure Run(var R: TRec);'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Run(var R: TRec);'#13#10'begin'#13#10'  with R do'#13#10'  begin'#13#10'    { caf~~ } Alpha := 1;'#13#10'    Beta := 2;'#13#10'  end;'#13#10'end;'#13#10#13#10'end.'#13#10;
  LspLineTA = 6;
  LspLineTB = 9;
  IdFirst = 11;

function Cp1252: TEncoding;
begin
  Result:= TEncoding.GetEncoding(1252);
end;

procedure WriteAnsi(const pPath, pText: string);
begin
  var E: TEncoding:= Cp1252;
  try
    TFile.WriteAllBytes(pPath, E.GetBytes(pText.Replace('~', Char($E9))));
  finally
    E.Free;
  end;
end;

function ReadAnsi(const pPath: string): string;
begin
  var E: TEncoding:= Cp1252;
  try
    Result:= E.GetString(TFile.ReadAllBytes(pPath));
  finally
    E.Free;
  end;
end;

function LineOf(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern) then Exit(I);
  Result:= -1;
end;

{ Every location line a definition answer names (Location or LocationLink; a single object or an array). }
function DefLines(pV: TJSONValue): TArray<Integer>;
begin
  var Acc: TArray<Integer>:= nil;
  var Add: TProc<TJSONValue>:= procedure(pE: TJSONValue)
    begin
      if not (pE is TJSONObject) then Exit;
      var Rng: TJSONValue:= TJSONObject(pE).GetValue('targetRange');
      if Rng = nil then Rng:= TJSONObject(pE).GetValue('range');
      if Rng is TJSONObject then
      begin
        var St: TJSONValue:= TJSONObject(Rng).GetValue('start');
        if St is TJSONObject then Acc:= Acc + [StrToIntDef(TJSONObject(St).GetValue('line').Value, -1)];
      end;
    end;
  if pV is TJSONArray then
    for var E: TJSONValue in TJSONArray(pV) do Add(E)
  else Add(pV);
  Result:= Acc;
end;

function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  for var L: Integer in pList do
    if L = pLine then Exit(True);
  Result:= False;
end;

function JoinInts(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pList do Result:= Result + IntToStr(L) + ',';
end;

procedure TDLT4fs5V152ColsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-cols');
  var Saved: string:= GetEnvironmentVariable(UngatedVar);
  Winapi.Windows.SetEnvironmentVariable(UngatedVar, '1');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;

    // L: LSP client columns are UTF-16
    var SrcL: string:= Fx.P('lsp');
    TDirectory.CreateDirectory(SrcL);
    var FileL: string:= TPath.Combine(SrcL, 'uCols.pas');
    WriteAnsi(FileL, TextL);
    var DbL: string:= TT4fDb.Guard(Fx.P('lsp.sqlite'));
    var IdxL: TDLProcResult:= TDLProcess.Run(Eng, ['index', SrcL, '--db', DbL], Work);
    FRec.Add(IdFixL, (IdxL.ExitCode = 0) and TFile.Exists(DbL));
    var LinesL: TArray<string>:= ReadAnsi(FileL).Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TT4fRpc.FileUri(FileL);
    var LBFoo: Integer:= LineOf(LinesL, '\} B\.Foo;');
    var LAFoo: Integer:= LineOf(LinesL, '^\s*A\.Foo;');
    var CBFoo: Integer:= Pos('Foo', LinesL[LBFoo]) - 1;
    var CAFoo: Integer:= Pos('Foo', LinesL[LAFoo]) - 1;
    var LTADecl: Integer:= LineOf(LinesL, '^procedure TA\.Foo;');
    var LTBDecl: Integer:= LineOf(LinesL, '^procedure TB\.Foo;');
    var S: TT4fRpcResult:= TT4fRpc.LspSession(Eng, Work, DbL,
      [TT4fLspReq.Req('textDocument/definition', TT4fRpc.PosParams(Uri, LBFoo, CBFoo + 1)),
       TT4fLspReq.Req('textDocument/definition', TT4fRpc.PosParams(Uri, LAFoo, CAFoo + 1)),
       TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"position":{"line":' + IntToStr(LBFoo) + ',"character":' + IntToStr(CBFoo + 1) +
         '},"newName":"Bar"}')], []);
    try
      var D1: TArray<Integer>:= DefLines(S.ResultOf(IdFirst));
      FRec.Add(IdL1, Has(D1, LspLineTB) or Has(D1, LTBDecl), 'got lines ' + JoinInts(D1) + ' (TB: ' + IntToStr(LspLineTB) + '/' + IntToStr(LTBDecl) + ', TA: ' + IntToStr(LspLineTA) + '/' + IntToStr(LTADecl) + ')');
      var D2: TArray<Integer>:= DefLines(S.ResultOf(IdFirst + 1));
      FRec.Add(IdL3, Has(D2, LTADecl) or Has(D2, LspLineTA), 'got lines ' + JoinInts(D2));
      var EditLines: TArray<Integer>:= nil;
      var CallCols: TArray<Integer>:= nil;
      var Rn: TJSONValue:= S.ResultOf(IdFirst + 2);
      if (Rn is TJSONObject) and (TJSONObject(Rn).GetValue('changes') is TJSONObject) then
        for var P: TJSONPair in TJSONObject(TJSONObject(Rn).GetValue('changes')) do
          if P.JsonValue is TJSONArray then
            for var E: TJSONValue in TJSONArray(P.JsonValue) do
            begin
              var St: TJSONObject:= TJSONObject(TJSONObject(E).GetValue('range')).GetValue('start') as TJSONObject;
              var Ln: Integer:= StrToIntDef(St.GetValue('line').Value, -1);
              EditLines:= EditLines + [Ln];
              if Ln = LBFoo then CallCols:= CallCols + [StrToIntDef(St.GetValue('character').Value, -1)];
            end;
      FRec.Add(IdL2, Has(EditLines, LspLineTB) and Has(EditLines, LTBDecl) and Has(EditLines, LBFoo) and not Has(EditLines, LspLineTA) and not Has(EditLines, LTADecl), 'edit lines: ' + JoinInts(EditLines));
      FRec.Add(IdL2c, (Length(CallCols) = 1) and (CallCols[0] = CBFoo), 'want ' + IntToStr(CBFoo) + ' got ' + JoinInts(CallCols));
    finally
      S.Free;
    end;

    // N: naming fix
    var SrcN: string:= Fx.P('naming');
    TDirectory.CreateDirectory(SrcN);
    var FileN: string:= TPath.Combine(SrcN, 'uNam.pas');
    WriteAnsi(FileN, TextN);
    var DbN: string:= TT4fDb.Guard(Fx.P('naming.sqlite'));
    var IdxN: TDLProcResult:= TDLProcess.Run(Eng, ['index', SrcN, '--db', DbN], Work);
    FRec.Add(IdFixN, IdxN.ExitCode = 0);
    var CfgN: string:= Fx.P('naming.json');
    TFile.WriteAllText(CfgN, '{ "autofix": ["method-pascalcase"] }');
    var OutN: TDLProcResult:= TDLProcess.Run(Eng, ['lint-all', '--db', DbN, '--config', CfgN, '--rule', 'method-pascalcase', '--fix', '--apply', '--quiet'], Work);
    var TextNow: string:= ReadAnsi(FileN);
    FRec.Add(IdN1, (TRegEx.Matches(TextNow, '\bDoIt\b').Count = 3) and not TRegEx.IsMatch(TextNow, '\bdoIt\b'), 'file now:' + #10 + TextNow + #10 + 'out: ' + OutN.Both);
    FRec.Add(IdN2, TRegEx.Matches(TextNow, '\bGoOn\b').Count = 2);
    FRec.Add(IdN3, TextNow.Contains('{ caf' + Char($E9) + ' }'));

    // U: unwith (needs the platform library; the runner SKIPs without it)
    if TT3s5bLib.Available then
    begin
      var SrcU: string:= Fx.P('unwith');
      TDirectory.CreateDirectory(SrcU);
      var FileU: string:= TPath.Combine(SrcU, 'uWith.pas');
      WriteAnsi(FileU, TextU);
      var DbU: string:= TT4fDb.Guard(Fx.P('unwith.sqlite'));
      TDLProcess.Run(Eng, ['index', SrcU, '--db', DbU], Work);
      var OU: TDLProcResult:= TDLProcess.Run(Eng, ['unwith', '--db', DbU, '--library-db', TT3s5bLib.Path, '--in', FileU, '--plan', '--json'], Work);
      var Json: string:= '';
      for var L: string in OU.Both.Replace(#13#10, #10).Split([#10]) do
        if L.StartsWith('{') then Json:= L;
      var Plan: TJSONValue:= TJSONObject.ParseJSONValue(Json);
      try
        var Cand: Integer:= -1;
        var Refused: Integer:= -1;
        var AlphaOk: Integer:= 0;
        var BetaOk: Integer:= 0;
        if Plan is TJSONObject then
        begin
          Cand:= StrToIntDef(TJSONObject(Plan).GetValue('candidates').Value, -1);
          Refused:= StrToIntDef(TJSONObject(Plan).GetValue('refused').Value, -1);
          if TJSONObject(Plan).GetValue('sites') is TJSONArray then
            for var Site: TJSONValue in TJSONArray(TJSONObject(Plan).GetValue('sites')) do
              if (Site is TJSONObject) and (TJSONObject(Site).GetValue('bindings') is TJSONArray) then
                for var B: TJSONValue in TJSONArray(TJSONObject(Site).GetValue('bindings')) do
                  if (B is TJSONObject) and (TJSONObject(B).GetValue('prefixed') is TJSONBool) and TJSONBool(TJSONObject(B).GetValue('prefixed')).AsBoolean then
                  begin
                    var Nm: string:= TJSONObject(B).GetValue('name').Value;
                    var Bf: string:= if TJSONObject(B).GetValue('before') <> nil then TJSONObject(B).GetValue('before').Value else '';
                    if (Nm = 'Alpha') and Bf.StartsWith('uWith.TRec.Alpha') then Inc(AlphaOk);
                    if Nm = 'Beta' then Inc(BetaOk);
                  end;
        end;
        FRec.Add(IdU1, (Cand = 1) and (Refused = 0), 'plan: ' + Json);
        FRec.Add(IdU2, (AlphaOk = 1) and (BetaOk = 1), 'plan: ' + Json);
      finally
        Plan.Free;
      end;
    end;
  finally
    if Saved = '' then Winapi.Windows.SetEnvironmentVariable(UngatedVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(UngatedVar, PChar(Saved));
    Fx.Free;
  end;
end;

procedure TDLT4fs5V152ColsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5V152ColsTest.T1V152ColsCheck(const pId: string);
begin
  if ((pId = IdU1) or (pId = IdU2)) and not TT3s5bLib.Available then
  begin
    Assert.Pass('SKIP U: no platform library ' + TT3s5bLib.Source);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152ColsCheck', [IdFixL, IdL1, IdL3, IdL2, IdL2c, IdFixN, IdN1, IdN2, IdN3, IdU1, IdU2]);
  TDUnitX.RegisterTestFixture(TDLT4fs5V152ColsTest);

end.
