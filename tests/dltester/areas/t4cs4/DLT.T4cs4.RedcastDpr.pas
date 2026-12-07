unit DLT.T4cs4.RedcastDpr;

/// <summary>Twin of run_redcast_dpr.ps1 (wave 150 Y3): redundant-cast on a .dpr, and the implementation-only overload twins it depends on. Every cast line of tests\fixtures\refactor\redcast-dpr\Gx.dpr gets the outcome its marker says (FIX / REFUSE kind; GxOv(1) is REFUSE overloaded-operand); the two GxOv bodies of the program are two symbols; on a generated unit impl-only overload twins are two symbols, a forward + body, interface declaration + body and a declared overload pair stay one symbol per routine, and a free routine sharing the name of an earlier NESTED routine is its own symbol.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1. The plan is `lint --fix --fix-rule redundant-cast --library-db none ... --format json` (a dry run, spawned engine); symbol shapes are read with `sql --json`. Nothing here touches a library DB. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_redcast_dpr.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4RedcastDprTest = class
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
    procedure T1RedcastDprCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_I1 = 'I1 index of the fixture exits 0';
  ID_S1 = 'S1 the .dpr GxOv bodies are two symbols, both parented to the program';
  ID_D0 = 'D0 the dry run exits 0';
  ID_C1 = 'C1 control: the markers hold FIX and REFUSE overloaded-operand';
  ID_D1 = 'D1 every .dpr cast line gets the marked outcome (GxOv(1) is REFUSE overloaded-operand)';
  ID_I2 = 'I2 index of the generated unit exits 0';
  ID_S2 = 'S2 impl-only overload twins IOv are two symbols';
  ID_S3 = 'S3 a forward declaration + its body stay ONE symbol (Fw)';
  ID_S4 = 'S4 interface declarations + their bodies stay one symbol each (IntOnly 1, IntOv 2)';
  ID_S5 = 'S5 a free Nest after a nested Nest is its own symbol (parents: routine + unit)';
  MARKER_RX = '//\s*((FIX|NONE|REFUSE\s+[a-z-]+)(\s+(FIX|REFUSE\s+[a-z-]+))*)\s*$';

  OV_UNIT: array[0..40] of string = (
    'unit OvU;', '', 'interface', '',
    'procedure IntOnly;', 'function IntOv(pAt: Integer): Integer; overload;', 'function IntOv(const pAt: string): Integer; overload;', '',
    'implementation', '',
    'procedure Fw; forward;', '',
    'function IOv(pAt: Integer): Integer; overload;', 'begin', '  Result:= pAt;', 'end;', '',
    'function IOv(const pAt: string): Integer; overload;', 'begin', '  Result:= Length(pAt);', 'end;', '',
    'procedure Fw;', 'begin', 'end;', '',
    'procedure IntOnly;', 'begin', 'end;', '',
    'function IntOv(pAt: Integer): Integer;', 'begin', '  Result:= pAt;', 'end;', '',
    'function IntOv(const pAt: string): Integer;', 'begin', '  Result:= Length(pAt);', 'end;', '',
    'procedure Outer;');

  OV_TAIL: array[0..11] of string = (
    '  procedure Nest;', '  begin', '  end;', 'begin', '  Nest;', 'end;', '',
    'procedure Nest;', 'begin', 'end;', '', 'end.');

/// <summary>The runner's Read-Markers: line number -> the marker words of that line.</summary>
function ReadMarkers(const pPath: string): TDictionary<Integer, TArray<string>>;
begin
  Result:= TDictionary<Integer, TArray<string>>.Create;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    var M: TMatch:= TRegEx.Match(L, MARKER_RX);
    if M.Success then
    begin
      var Words: TArray<string>:= nil;
      for var W: TMatch in TRegEx.Matches(M.Groups[1].Value, 'FIX|NONE|REFUSE\s+[a-z-]+') do
        Words:= Words + [TRegEx.Replace(W.Value, '\s+', ' ')];
      Result.Add(N, Words);
    end;
  end;
end;

function CountRows(const pRows: TTwinRows; const pName: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if SameText(pRows.Cell(I, 'name'), pName) then
      Inc(Result);
end;

procedure TDLT4cs4RedcastDprTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4redcastdpr');
  try
    Fx.CopyFixture('tests\fixtures\refactor\redcast-dpr', 'dpr');
    var Db: string:= Fx.P('dpr\p.sqlite');
    var Proj: string:= Fx.P('dpr\Gx.dproj');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    FRec.Add(ID_I1, Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Ov: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT s.name, p.kind AS pkind FROM symbols s JOIN symbols p ON p.id = s.parent_id JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%Gx.dpr'' AND s.name = ''GxOv'' AND s.kind = ''function''');
    FRec.Add(ID_S1, (Ov.Count = 2) and (Ov.CountWhere(['pkind', 'program']) = 2), 'got ' + IntToStr(Ov.Count));
    var Plan: TDLProcResult:= TT3.Go(Fx, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--library-db', 'none', '--db', Db, '--project', Proj, '--format', 'json']);
    FRec.Add(ID_D0, Plan.ExitCode = 0, 'exit ' + IntToStr(Plan.ExitCode));
    var Want: TDictionary<Integer, TArray<string>>:= ReadMarkers(Fx.P('dpr\Gx.dpr'));
    var Got: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Plan.StdOut);
    try
      var HasFix: Boolean:= False;
      var HasRefuse: Boolean:= False;
      for var W: TPair<Integer, TArray<string>> in Want do
        for var X: string in W.Value do
        begin
          HasFix:= HasFix or (X = 'FIX');
          HasRefuse:= HasRefuse or (X = 'REFUSE overloaded-operand');
        end;
      FRec.Add(ID_C1, HasFix and HasRefuse, 'markers=' + IntToStr(Want.Count));
      if J <> nil then
      begin
        for var F: TJSONObject in C4Objs(J, 'fixes') do
          if SameText(ExtractFileName(C4Str(F, 'file').Replace('/', '\')), 'Gx.dpr') then
          begin
            var Line: Integer:= C4Int(F, 'line');
            var Old: string;
            Got.TryGetValue(Line, Old);
            Got.AddOrSetValue(Line, (if Old = '' then '' else Old + ',') + 'FIX');
          end;
        for var F: TJSONObject in C4Objs(J, 'refused') do
          if SameText(ExtractFileName(C4Str(F, 'file').Replace('/', '\')), 'Gx.dpr') then
          begin
            var Line: Integer:= C4Int(F, 'line');
            var Old: string;
            Got.TryGetValue(Line, Old);
            Got.AddOrSetValue(Line, (if Old = '' then '' else Old + ',') + 'REFUSE ' + C4Str(F, 'kind'));
          end;
      end;
      var Bad: TStringList:= TStringList.Create;
      try
        for var W: TPair<Integer, TArray<string>> in Want do
        begin
          var Wanted: string:= string.Join(',', W.Value);
          var Have: string;
          if not Got.TryGetValue(W.Key, Have) then
            Have:= '';
          if Wanted <> Have then
            Bad.Add('line ' + IntToStr(W.Key) + ': want [' + Wanted + '] got [' + Have + ']');
        end;
        for var G: TPair<Integer, string> in Got do
          if not Want.ContainsKey(G.Key) then
            Bad.Add('line ' + IntToStr(G.Key) + ': unmarked [' + G.Value + ']');
        FRec.Add(ID_D1, Bad.Count = 0, #10 + Bad.Text);
      finally
        Bad.Free;
      end;
    finally
      J.Free;
      Got.Free;
      Want.Free;
    end;
    var Lines: TStringList:= TStringList.Create;
    try
      for var S: string in OV_UNIT do
        Lines.Add(S);
      for var S: string in OV_TAIL do
        Lines.Add(S);
      var UDir: string:= Fx.P('unit');
      TDirectory.CreateDirectory(UDir);
      TFile.WriteAllText(TPath.Combine(UDir, 'OvU.pas'), Lines.Text.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
      var UDb: string:= TPath.Combine(UDir, 'u.sqlite');
      var Ix2: TDLProcResult:= TT3.Go(Fx, ['index', UDir, '--db', UDb, '--library-db', 'none']);
      FRec.Add(ID_I2, Ix2.ExitCode = 0, 'exit ' + IntToStr(Ix2.ExitCode));
      var Rows: TTwinRows:= TT3.Sql(Fx, UDb, 'SELECT s.name, s.start_line AS line, p.kind AS pkind FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.kind IN (''procedure'', ''function'')');
      FRec.Add(ID_S2, CountRows(Rows, 'IOv') = 2, 'got ' + IntToStr(CountRows(Rows, 'IOv')));
      FRec.Add(ID_S3, CountRows(Rows, 'Fw') = 1, 'got ' + IntToStr(CountRows(Rows, 'Fw')));
      FRec.Add(ID_S4, (CountRows(Rows, 'IntOnly') = 1) and (CountRows(Rows, 'IntOv') = 2),
        'got IntOnly=' + IntToStr(CountRows(Rows, 'IntOnly')) + ' IntOv=' + IntToStr(CountRows(Rows, 'IntOv')));
      var Units: Integer:= 0;
      for var I: Integer:= 0 to Rows.Count - 1 do
        if SameText(Rows.Cell(I, 'name'), 'Nest') and SameText(Rows.Cell(I, 'pkind'), 'unit') then
          Inc(Units);
      FRec.Add(ID_S5, (CountRows(Rows, 'Nest') = 2) and (Units = 1), 'got ' + IntToStr(CountRows(Rows, 'Nest')));
    finally
      Lines.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4RedcastDprTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4RedcastDprTest.T1RedcastDprCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RedcastDprCheck', [ID_I1, ID_S1, ID_D0, ID_C1, ID_D1, ID_I2, ID_S2, ID_S3, ID_S4, ID_S5]);
  TDUnitX.RegisterTestFixture(TDLT4cs4RedcastDprTest);

end.
