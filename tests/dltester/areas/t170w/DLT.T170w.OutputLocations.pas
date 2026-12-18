unit DLT.T170w.OutputLocations;

/// <summary>Twin of run_output_locations.ps1: every symbol / caller answer says WHERE, as a path that can be opened. `query --name` text rows carry
/// `(path:line)` before the [impl-only] suffix; `find-callers --resolved` carries the full `path` key (before `resolution`, which stays last) and a
/// `(path:site line)` text row; the MCP find_symbol tool returns `path:line:col`.</summary>
/// <remarks>All 11 checks of the runner, one test case each (the ids are the runner's messages; the three checks the runner makes only when exactly one
/// resolved caller came back are recorded as failures when it did not). A one-unit scratch folder is indexed into a scratch DB; the MCP call is a spawned
/// `serve` with the request on stdin. Category t170w.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_output_locations.ps1 twin.</summary>
  [TestFixture]
  [Category('t170w')]
  TDLT170wOutputLocationsTest = class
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
    procedure T1OutputLocationsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common;

const
  CUnit =
    'unit uWhere;'#13#10#13#10'interface'#13#10#13#10'procedure Target;'#13#10'procedure Caller;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Hidden;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Target;'#13#10'begin'#13#10'  Hidden;'#13#10'end;'#13#10#13#10 +
    'procedure Caller;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10#13#10'end.'#13#10;
  CTargetDecl = 5;
  CHiddenDecl = 10;
  CCallSite = 21;

procedure TDLT170wOutputLocationsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170w-outloc');
  try
    Fx.OutOnly:= True;
    Fx.Put('src\uWhere.pas', CUnit);
    var Unit_: string:= Fx.P('src\uWhere.pas');
    var Db: string:= Fx.P('where.sqlite');
    var Idx: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--quiet']);
    FRec.Add('precondition: index exits 0', Idx.Code = 0, 'exit=' + IntToStr(Idx.Code));
    var Esc: string:= TRegEx.Escape(Unit_);
    var Q: string:= Fx.Run(['query', '--name', 'Target', '--db', Db, '--exact']).Out;
    var Row: string:= '';
    var NRows: Integer:= 0;
    for var L: string in Q.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'uWhere\.Target') then
      begin
        Row:= L;
        Inc(NRows);
      end;
    FRec.Add('the row is present', NRows = 1, 'rows: ' + Q);
    FRec.Add('ASSERT: the row names (full path:declaration line)', (NRows = 1) and TRegEx.IsMatch(Row, '\(' + Esc + ':' + IntToStr(CTargetDecl) + '\)',
      [roIgnoreCase]), 'got: ' + Row);
    var Qi: string:= '';
    for var L: string in Fx.Run(['query', '--name', 'Hidden', '--db', Db, '--exact']).Out.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'uWhere\.Hidden') then
        Qi:= L;
    FRec.Add('CONTROL: the location sits BEFORE the [impl-only] suffix, which stays last before the place token',
      TRegEx.IsMatch(Qi, '\(' + Esc + ':' + IntToStr(CHiddenDecl) + '\)', [roIgnoreCase]) and TRegEx.IsMatch(Qi, '\[impl-only\] place=project\s*$'), 'got: ' + Qi);

    var J: string:= Fx.Run(['query', 'find-callers', '--name', 'Target', '--resolved', '--json', '--db', Db]).Out;
    var V: TJSONValue:= TJSONObject.ParseJSONValue(J);
    var Arr: TJSONArray:= nil;
    if V is TJSONArray then
      Arr:= TJSONArray(V);
    try
      var One: Boolean:= (Arr <> nil) and (Arr.Count = 1);
      FRec.Add('one resolved caller', One, 'json: ' + J);
      var O: TJSONObject:= nil;
      if One and (Arr.Items[0] is TJSONObject) then
        O:= TJSONObject(Arr.Items[0]);
      FRec.Add('CONTROL: `file` is still the file NAME (the contract consumers diff on)', (O <> nil) and (O.GetValue<string>('file', '') = 'uWhere.pas'),
        'one=' + BoolToStr(One, True));
      FRec.Add('ASSERT: `path` is the full path of the caller file', (O <> nil) and SameText(O.GetValue<string>('path', ''), Unit_),
        'want=' + Unit_);
      var PathAt: Integer:= -1;
      var ResAt: Integer:= -1;
      var Last: string:= '';
      if O <> nil then
        for var I: Integer:= 0 to O.Count - 1 do
        begin
          Last:= O.Pairs[I].JsonString.Value;
          if Last = 'path' then
            PathAt:= I;
          if Last = 'resolution' then
            ResAt:= I;
        end;
      FRec.Add('CONTROL: `resolution` is still the LAST key and `path` sits before it', (O <> nil) and (Last = 'resolution') and (PathAt >= 0) and (PathAt < ResAt),
        'last=' + Last);
    finally
      V.Free;
    end;
    var T: string:= Fx.Run(['query', 'find-callers', '--name', 'Target', '--resolved', '--db', Db]).Out;
    FRec.Add('ASSERT: the text row prints (full path:site line)', TRegEx.IsMatch(T, '\(' + Esc + ':' + IntToStr(CCallSite) + '\)', [roIgnoreCase]), 'got: ' + T);

    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Db, [TT4s7.CallLine(1, 'find_symbol', '{"name":"Target"}')], []);
    try
      var Text: string:= TT4s7.ToolText(R, 1);
      FRec.Add('find_symbol answered', TRegEx.IsMatch(Text, 'uWhere\.Target'), 'text: ' + Text);
      FRec.Add('ASSERT: find_symbol returns path:line:col, as its description promises', TRegEx.IsMatch(Text, Esc + ':' + IntToStr(CTargetDecl) + ':\d+',
        [roIgnoreCase]), 'text: ' + Text);
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170wOutputLocationsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170wOutputLocationsTest.T1OutputLocationsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutputLocationsCheck', ['precondition: index exits 0',
    'the row is present',
    'ASSERT: the row names (full path:declaration line)',
    'CONTROL: the location sits BEFORE the [impl-only] suffix, which stays last before the place token',
    'one resolved caller',
    'CONTROL: `file` is still the file NAME (the contract consumers diff on)',
    'ASSERT: `path` is the full path of the caller file',
    'CONTROL: `resolution` is still the LAST key and `path` sits before it',
    'ASSERT: the text row prints (full path:site line)',
    'find_symbol answered',
    'ASSERT: find_symbol returns path:line:col, as its description promises']);
  TDUnitX.RegisterTestFixture(TDLT170wOutputLocationsTest);

end.
