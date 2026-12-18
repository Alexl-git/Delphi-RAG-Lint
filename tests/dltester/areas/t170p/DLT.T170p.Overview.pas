unit DLT.T170p.Overview;

/// <summary>Twin of run_overview.ps1: `overview`, the one bounded call for an agent's first turn. Six sections in a fixed order (freshness, counts, layers, fanin, entrypoints, forms), every section capped, every cap reported (text line "omitted by cap N; rerun with --max-rows K", JSON counts cap/omitted).</summary>
/// <remarks>Same twelve checks as the runner. Fixture: uLeaf, uMid, uTop (a 3-layer chain), uCycA and uCycB (a cycle), uForm with its .dfm (TForm1 and a click handler), App.dpr naming them all; Empty.dpr is the project with no units, the positive control for 0. Scratch folders come from TC4Fx. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_overview.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pOverviewTest = class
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
    procedure P3OverviewCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  CharsPerToken = 4;
  MaxTokens = 4000;
  Sections: array[0..5] of string = ('freshness', 'counts', 'layers', 'fanin', 'entrypoints', 'forms');

/// <summary>The runner's U(): one tiny unit with an initialization section.</summary>
function UnitText(const pName, pIntfUses, pImplUses: string): string;
begin
  var Iu: string:= '';
  var Mu: string:= '';
  if pIntfUses <> '' then
    Iu:= #10'uses ' + pIntfUses + ';'#10;
  if pImplUses <> '' then
    Mu:= #10'uses ' + pImplUses + ';'#10;
  Result:= '{ header }'#10#10'unit ' + pName + ';'#10#10'interface' + Iu + #10'procedure Go' + pName + ';'#10#10'implementation' + Mu + #10'procedure Go' + pName + ';'#10'begin'#10'end;'#10#10'initialization'#10'  Go' + pName + ';'#10#10'end.'#10;
end;

/// <summary>A section object of an overview JSON answer, or nil.</summary>
function Sec(pObj: TJSONObject; const pName: string): TJSONObject;
begin
  Result:= nil;
  if pObj <> nil then
  begin
    var V: TJSONValue:= pObj.GetValue(pName);
    if V is TJSONObject then
      Result:= TJSONObject(V);
  end;
end;

/// <summary>The "rows" array of a section object, or nil.</summary>
function RowsOf(pSec: TJSONObject): TJSONArray;
begin
  Result:= nil;
  if pSec <> nil then
  begin
    var V: TJSONValue:= pSec.GetValue('rows');
    if V is TJSONArray then
      Result:= TJSONArray(V);
  end;
end;

/// <summary>JSON text of a value; empty for nil, so a Detail argument cannot crash a green check.</summary>
function JStr(pValue: TJSONValue): string;
begin
  Result:= '';
  if pValue <> nil then
    Result:= pValue.ToJSON;
end;

/// <summary>Number of elements of a JSON array; 0 for nil.</summary>
function JCount(pArr: TJSONArray): Integer;
begin
  Result:= 0;
  if pArr <> nil then
    Result:= pArr.Count;
end;

/// <summary>Index of the first layers row whose units contain the whole word pName, else -1.</summary>
function LayerRow(pRows: TJSONArray; const pName: string): Integer;
begin
  Result:= -1;
  if pRows = nil then
    Exit;
  for var I: Integer:= 0 to pRows.Count - 1 do
  begin
    var Us: TJSONValue:= pRows.Items[I].GetValue<TJSONValue>('units', nil);
    var Txt: string:= '';
    if Us is TJSONArray then
      for var U: TJSONValue in TJSONArray(Us) do
        Txt:= Txt + ' ' + U.Value;
    if TRegEx.IsMatch(Txt, '\b' + pName + '\b', [roIgnoreCase]) then
      Exit(I);
  end;
end;

/// <summary>T2 .. T4b: the six JSON sections, the layer order, forms and entry points.</summary>
procedure JsonChecks(pRec: TC4Rec; pFx: TC4Fx; const pDb: string);
begin
    var J: TJSONObject:= nil;
    var JV: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(pFx, ['overview', '--db', pDb, '--json']).StdOut);
    if JV is TJSONObject then
      J:= TJSONObject(JV);
    try
      var Keys: string:= '';
      if J <> nil then
        for var I: Integer:= 0 to J.Count - 1 do
          Keys:= Keys + IfThen(I > 0, ',', '') + J.Pairs[I].JsonString.Value;
      pRec.Add('T2 --json has exactly the six section keys, in order', Keys = string.Join(',', Sections), 'keys=' + Keys);
      if J <> nil then
      begin
        var Rows: TJSONArray:= RowsOf(Sec(J, 'layers'));
        var A: Integer:= LayerRow(Rows, 'uLeaf');
        var B: Integer:= LayerRow(Rows, 'uMid');
        var C: Integer:= LayerRow(Rows, 'uTop');
        var D: Integer:= LayerRow(Rows, 'uCycA');
        pRec.Add('T3 layers: uLeaf < uMid < uTop', (A >= 0) and (A < B) and (B < C), Format('rows a=%d b=%d c=%d', [A, B, C]));
        pRec.Add('T3b the cycle is in the cyclic row, after the layered units', (D > C) and (Rows <> nil) and (Rows.Items[D].GetValue<string>('layer', '') = 'cyclic'), 'd=' + D.ToString);
        var Forms: TJSONObject:= Sec(J, 'forms');
        pRec.Add('T4 forms lists TForm1 / Form1', JStr(RowsOf(Forms)).Contains('Form1') and (Forms <> nil) and (Forms.GetValue<Integer>('total', 0) >= 1), JStr(Forms));
        var Eps: string:= JStr(RowsOf(Sec(J, 'entrypoints')));
        pRec.Add('T4b entrypoints list the dfm click handler and an initialization', Eps.Contains('OnClick') and Eps.Contains('initialization'), Eps);
      end;
    finally
      J.Free;
    end;

end;

/// <summary>T5, T5b and P1: the --max-rows cap in text and JSON, and the control that a large cap omits nothing.</summary>
procedure CapChecks(pRec: TC4Rec; pFx: TC4Fx; const pDb: string);
begin
    var C2: TDLRunResult:= TTwinKit.Eng(pFx, ['overview', '--db', pDb, '--max-rows', '2']);
    var C2J: TJSONObject:= nil;
    var C2V: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(pFx, ['overview', '--db', pDb, '--max-rows', '2', '--json']).StdOut);
    if C2V is TJSONObject then
      C2J:= TJSONObject(C2V);
    try
      pRec.Add('T5 --max-rows 2 text says "omitted by cap 2; rerun with --max-rows", exit unchanged', (C2.ExitCode = 0) and TRegEx.IsMatch(C2.StdOut, 'omitted by cap 2; rerun with --max-rows \d+', [roIgnoreCase]), C2.StdOut);
      var Cnt: TJSONObject:= Sec(C2J, 'counts');
      pRec.Add('T5b --max-rows 2 JSON: counts.cap=2, omitted>0, rows<=2', (Cnt <> nil) and (Cnt.GetValue<Integer>('cap', -1) = 2) and (Cnt.GetValue<Integer>('omitted', 0) > 0) and (JCount(RowsOf(Cnt)) <= 2), JStr(Cnt));
    finally
      C2J.Free;
    end;

    var P1: TDLRunResult:= TTwinKit.Eng(pFx, ['overview', '--db', pDb, '--max-rows', '500']);
    var P1J: TJSONObject:= nil;
    var P1V: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(pFx, ['overview', '--db', pDb, '--max-rows', '500', '--json']).StdOut);
    if P1V is TJSONObject then
      P1J:= TJSONObject(P1V);
    try
      var AllZero: Boolean:= P1J <> nil;
      for var S: string in Sections do
        if (Sec(P1J, S) = nil) or (Sec(P1J, S).GetValue<Integer>('omitted', -1) <> 0) then
          AllZero:= False;
      pRec.Add('P1 CONTROL --max-rows 500: no omitted line, every omitted is 0', (P1.ExitCode = 0) and not P1.StdOut.Contains('omitted by cap') and AllZero);
    finally
      P1J.Free;
    end;

end;

procedure TDLT170pOverviewTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170ovw');
  try
    Fx.Put('uLeaf.pas', UnitText('uLeaf', '', ''));
    Fx.Put('uMid.pas', UnitText('uMid', 'uLeaf', ''));
    Fx.Put('uTop.pas', UnitText('uTop', 'uMid', 'uLeaf'));
    Fx.Put('uCycA.pas', UnitText('uCycA', 'uCycB', ''));
    Fx.Put('uCycB.pas', UnitText('uCycB', '', 'uCycA'));
    Fx.Put('uForm.pas', 'unit uForm;'#10#10'interface'#10#10'uses Vcl.Forms;'#10#10'type'#10'  TForm1 = class(TForm)'#10'    procedure Button1Click(Sender: TObject);'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure TForm1.Button1Click(Sender: TObject);'#10'begin'#10'end;'#10#10'end.'#10);
    Fx.Put('uForm.dfm', 'object Form1: TForm1'#10'  Caption = ''x'''#10'  object Button1: TButton'#10'    OnClick = Button1Click'#10'  end'#10'end'#10);
    Fx.Put('App.dpr', 'program App;'#10'uses'#10'  uLeaf in ''uLeaf.pas'','#10'  uMid in ''uMid.pas'','#10'  uTop in ''uTop.pas'','#10'  uCycA in ''uCycA.pas'','#10'  uCycB in ''uCycB.pas'','#10'  uForm in ''uForm.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('Empty.dpr', 'program Empty;'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('app.sqlite');
    var DbE: string:= Fx.P('empty.sqlite');
    TTwinKit.Eng(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    TTwinKit.Eng(Fx, ['index', '--project', Fx.P('Empty.dpr'), '--db', DbE]);
    FRec.Add('V both fixture indexes were built', FileExists(Db) and FileExists(DbE));

    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['overview', '--db', Db]);
    var Pos: TArray<Integer>:= nil;
    var Ordered: Boolean:= True;
    for var S: string in Sections do
      Pos:= Pos + [R.StdOut.IndexOf('== ' + S)];
    for var I: Integer:= 0 to High(Pos) do
      if (Pos[I] < 0) or ((I > 0) and (Pos[I] < Pos[I - 1])) then
        Ordered:= False;
    FRec.Add('T1 six section headers in the fixed order', (R.ExitCode = 0) and Ordered, 'exit=' + R.ExitCode.ToString);

    JsonChecks(FRec, Fx, Db);
    FRec.Add('T6 default output under 4000 tokens', (R.StdOut.Length / CharsPerToken) < MaxTokens, 'chars=' + R.StdOut.Length.ToString);
    CapChecks(FRec, Fx, Db);

    var E: TDLRunResult:= TTwinKit.Eng(Fx, ['overview', '--db', DbE]);
    var EHeaders: Boolean:= True;
    for var S: string in Sections do
      if not E.StdOut.Contains('== ' + S) then
        EHeaders:= False;
    var EZero: Boolean:= E.StdOut.Contains('== fanin: 0 ==') and E.StdOut.Contains('== entrypoints: 0 ==') and E.StdOut.Contains('== forms: 0 ==');
    FRec.Add('P2 CONTROL empty project prints all six headers, forms/fanin/entrypoints = 0', (E.ExitCode = 0) and EHeaders and EZero, E.StdOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170pOverviewTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pOverviewTest.P3OverviewCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P3OverviewCheck', ['V both fixture indexes were built', 'T1 six section headers in the fixed order', 'T2 --json has exactly the six section keys, in order', 'T3 layers: uLeaf < uMid < uTop', 'T3b the cycle is in the cyclic row, after the layered units', 'T4 forms lists TForm1 / Form1', 'T4b entrypoints list the dfm click handler and an initialization', 'T5 --max-rows 2 text says "omitted by cap 2; rerun with --max-rows", exit unchanged', 'T5b --max-rows 2 JSON: counts.cap=2, omitted>0, rows<=2', 'T6 default output under 4000 tokens', 'P1 CONTROL --max-rows 500: no omitted line, every omitted is 0', 'P2 CONTROL empty project prints all six headers, forms/fanin/entrypoints = 0']);
  TDUnitX.RegisterTestFixture(TDLT170pOverviewTest);

end.
