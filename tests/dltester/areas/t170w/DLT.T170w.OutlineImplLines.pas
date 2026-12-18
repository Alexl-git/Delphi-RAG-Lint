unit DLT.T170w.OutlineImplLines;

/// <summary>Twin of run_outline_impl_lines.ps1 (GAP-OUTLINE-IMPL): `outline --json` carries end_line / impl_start_line / impl_end_line, the outline
/// text and the `query` text append `[impl A-B]` to a row with a body, and a field (no body) gets impl 0 and no tag.</summary>
/// <remarks>All 12 checks of the runner, one test case each (the ids are the runner's messages). One 25-line unit is indexed into a scratch DB; only
/// stdout is read, as the runner's 2&gt;$null. Category t170w.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_outline_impl_lines.ps1 twin.</summary>
  [TestFixture]
  [Category('t170w')]
  TDLT170wOutlineImplLinesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OutlineImplLinesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions;

const
  CSrc =
    'unit ImplLines;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TBox = class'#13#10'    FCount: Integer;'#13#10'    procedure Bump;'#13#10 +
    '    function Total: Integer;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TBox.Bump;'#13#10'begin'#13#10'  Inc(FCount);'#13#10'end;'#13#10#13#10 +
    'function TBox.Total: Integer;'#13#10'begin'#13#10'  Result := FCount;'#13#10'  Inc(Result);'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>The outline row of a qualified name from the parsed outline array (nil when absent).</summary>
function Row(pArr: TJSONArray; const pQName: string): TJSONObject;
begin
  Result:= nil;
  if pArr <> nil then
    for var I: TJSONValue in pArr do
      if (I is TJSONObject) and (TJSONObject(I).GetValue<string>('qname', '') = pQName) then
        Exit(TJSONObject(I));
end;

/// <summary>One field of an outline row as text, the runner's Num: '&lt;not found&gt;' / '&lt;absent&gt;' for a missing row / member.</summary>
function Num(pRow: TJSONObject; const pField: string): string;
begin
  if pRow = nil then
    Exit('<not found>');
  var V: TJSONValue:= pRow.GetValue(pField);
  if V = nil then
    Exit('<absent>');
  Result:= V.Value;
end;

/// <summary>The first line of a text answer that matches a pattern ('' when none).</summary>
function FirstMatch(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then
      Exit(L);
end;

procedure TDLT170wOutlineImplLinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170w-implines');
  try
    Fx.OutOnly:= True;
    Fx.Put('ImplLines.pas', CSrc);
    var U: string:= Fx.P('ImplLines.pas');
    var Db: string:= Fx.P('impllines.sqlite');
    Fx.Run(['index', U, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db), Db);
    var V: TJSONValue:= TJSONObject.ParseJSONValue(Fx.Run(['outline', '--file', U, '--db', Db, '--format', 'json']).Out);
    try
      var A: TJSONArray:= nil;
      if V is TJSONArray then
        A:= TJSONArray(V);
      var B: TJSONObject:= Row(A, 'ImplLines.TBox.Bump');
      var T: TJSONObject:= Row(A, 'ImplLines.TBox.Total');
      var F: TJSONObject:= Row(A, 'ImplLines.TBox.FCount');
      FRec.Add('Bump line stays the declaration (8)', Num(B, 'line') = '8', 'got: ' + Num(B, 'line'));
      FRec.Add('Bump impl_start_line=14', Num(B, 'impl_start_line') = '14', 'got: ' + Num(B, 'impl_start_line'));
      FRec.Add('Bump impl_end_line=17', Num(B, 'impl_end_line') = '17', 'got: ' + Num(B, 'impl_end_line'));
      FRec.Add('Total impl_start_line=19', Num(T, 'impl_start_line') = '19', 'got: ' + Num(T, 'impl_start_line'));
      FRec.Add('Total impl_end_line=23', Num(T, 'impl_end_line') = '23', 'got: ' + Num(T, 'impl_end_line'));
      FRec.Add('class TBox end_line=10', Num(Row(A, 'ImplLines.TBox'), 'end_line') = '10');
      FRec.Add('positive control: field FCount impl_start_line=0', Num(F, 'impl_start_line') = '0', 'got: ' + Num(F, 'impl_start_line'));
    finally
      V.Free;
    end;
    var Ot: string:= Fx.Run(['outline', '--file', U, '--db', Db]).Out;
    var TB: string:= FirstMatch(Ot, '\sImplLines\.TBox\.Bump\s');
    var TF: string:= FirstMatch(Ot, '\sImplLines\.TBox\.FCount\s');
    FRec.Add('outline text: Bump row reads "8  [impl 14-17]"', TRegEx.IsMatch(TB, '\s8\s+\[impl 14-17\]'), 'row: ' + TB);
    FRec.Add('positive control: field row has no [impl tag', (TF <> '') and not TRegEx.IsMatch(TF, '\[impl'), 'row: ' + TF);
    var Qt: string:= Fx.Run(['query', '--name', 'Total', '--db', Db]).Out;
    FRec.Add('query text: Total row carries [impl 19-23]', TRegEx.IsMatch(Qt, '\[impl 19-23\]'), Qt.Trim);
    var Qf: string:= Fx.Run(['query', '--name', 'FCount', '--db', Db]).Out;
    FRec.Add('positive control: query text for a field has no [impl tag', Qf.Contains('FCount') and not TRegEx.IsMatch(Qf, '\[impl'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170wOutlineImplLinesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170wOutlineImplLinesTest.T1OutlineImplLinesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutlineImplLinesCheck', ['fixture indexed',
    'Bump line stays the declaration (8)',
    'Bump impl_start_line=14',
    'Bump impl_end_line=17',
    'Total impl_start_line=19',
    'Total impl_end_line=23',
    'class TBox end_line=10',
    'positive control: field FCount impl_start_line=0',
    'outline text: Bump row reads "8  [impl 14-17]"',
    'positive control: field row has no [impl tag',
    'query text: Total row carries [impl 19-23]',
    'positive control: query text for a field has no [impl tag']);
  TDUnitX.RegisterTestFixture(TDLT170wOutlineImplLinesTest);

end.
