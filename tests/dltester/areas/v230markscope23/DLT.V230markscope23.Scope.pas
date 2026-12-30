unit DLT.V230markscope23.Scope;

/// <summary>2.3 lane MARKSCOPE23: `lint &lt;file&gt;` called a `dl:ok` marker for a project-wide rule
/// (unit-used-by-no-unit, unused-global, unused-public-symbol, taint-*) review-marker-unused although a single-file
/// run cannot evaluate that rule; lint-all can, and still judges it.</summary>
/// <remarks>Fixture: UA uses UB..UF; each of UB..UE carries a marker on line 1 for a rule that finds nothing there
/// (UB unit-used-by-no-unit, UC unused-global, UD taint-sql-injection, UE unused-public-symbol). UF carries a marker for
/// a FILE rule (try-except-swallowed) that suppresses nothing: the positive control, unused in both scopes. RED on
/// base 72e684fed: UB..UE read review-marker-unused in the file scope. Category v230markscope23.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be built.</summary>
  EMarkScope23Setup = class(Exception);

  /// <summary>review-marker-unused on line 1 of each fixture unit, per scope.</summary>
  [TestFixture]
  [Category('v230markscope23')]
  TDLV230Markscope23Scope = class
  strict private
    FWork, FSrc, FDb, FSetupError, FAllOut: string;
    FFileOut: array[0..4] of string;
  public
    /// <summary>Writes and indexes the fixture, then runs lint-all once and lint per unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Whether review-marker-unused is reported on line 1 of one unit in one scope.</summary>
    /// <param name="pScope">all = lint-all; file = lint &lt;unit&gt;.</param>
    /// <param name="pUnit">UB..UF.</param>
    /// <param name="pExpected">1 = reported, 0 = silent.</param>
    [Test]
    [TestCase('B unit-used-by-no-unit, lint-all', 'all,UB,1')]
    [TestCase('B unit-used-by-no-unit, file', 'file,UB,0')]
    [TestCase('C unused-global, lint-all', 'all,UC,1')]
    [TestCase('C unused-global, file', 'file,UC,0')]
    [TestCase('D taint-sql-injection, lint-all', 'all,UD,1')]
    [TestCase('D taint-sql-injection, file', 'file,UD,0')]
    [TestCase('E unused-public-symbol, lint-all', 'all,UE,1')]
    [TestCase('E unused-public-symbol, file', 'file,UE,0')]
    [TestCase('F file rule control, lint-all', 'all,UF,1')]
    [TestCase('F file rule control, file', 'file,UF,1')]
    procedure Line1Unused(const pScope, pUnit: string; pExpected: Integer);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

const
  MSG_LEN = 900;
  UNITS: array[0..4] of string = ('UB', 'UC', 'UD', 'UE', 'UF');
  MARKS: array[0..4] of string = ('unit-used-by-no-unit', 'unused-global', 'taint-sql-injection',
    'unused-public-symbol', 'try-except-swallowed');

{ unit pName; with a line-1 marker for pRule. }
function UnitText(const pName, pRule: string): string;
begin
  Result:= 'unit ' + pName + ';  // dl:ok ' + pRule + ' -- MARKSCOPE23 fixture'#10#10'interface'#10#10 +
           'procedure P' + pName + ';'#10#10'implementation'#10#10'procedure P' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

procedure TDLV230Markscope23Scope.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230markscope23');
  try
    FSrc:= TPath.Combine(FWork, 'src');
    TDirectory.CreateDirectory(FSrc);
    var Dpr: string:= 'program PMs23;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  UA in ''UA.pas'',';
    var UA: string:= 'unit UA;'#10#10'interface'#10#10'implementation'#10#10'uses'#10;
    for var I: Integer:= 0 to High(UNITS) do
    begin
      TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, UNITS[I] + '.pas'), UnitText(UNITS[I], MARKS[I]));
      Dpr:= Dpr + #10'  ' + UNITS[I] + ' in ''' + UNITS[I] + '.pas''' + (if I < High(UNITS) then ',' else ';');
      UA:= UA + '  ' + UNITS[I] + (if I < High(UNITS) then ','#10 else ';'#10);
    end;
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, 'UA.pas'), UA + #10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, 'PMs23.dpr'), Dpr + #10'begin'#10'end.'#10);
    FDb:= TPath.Combine(FWork, 'ms23.sqlite');
    var Run: TDLRunResult:= TDLEngine.Run(['index', FSrc, '--db', FDb, '--quiet'], FWork);
    if not TFile.Exists(FDb) then raise EMarkScope23Setup.Create('index made no db: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    FAllOut:= TDLEngine.Run(['lint-all', '--db', FDb, '--rule', 'review-marker-unused', '--enable', 'taint-sql-injection,unused-public-symbol', '--json'], FWork).StdOut;
    for var I: Integer:= 0 to High(UNITS) do
      FFileOut[I]:= TDLEngine.Run(['lint', TPath.Combine(FSrc, UNITS[I] + '.pas'), '--db', FDb, '--rule', 'review-marker-unused', '--json'], FWork).StdOut;
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 MARKSCOPE23: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230Markscope23Scope.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ 1 when pJson (a lint --json array) holds a review-marker-unused on line 1 of pUnit. }
function UnusedAtLine1(const pJson, pUnit: string): Integer;
begin
  Result:= 0;
  var At: Integer:= pJson.IndexOf('[');
  if At < 0 then raise EMarkScope23Setup.Create('no JSON array: ' + Copy(pJson, 1, MSG_LEN));
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(At));
  try
    if Root is not TJSONArray then raise EMarkScope23Setup.Create('not a JSON array: ' + Copy(pJson, 1, MSG_LEN));
    for var V: TJSONValue in TJSONArray(Root) do
      if SameText(ExtractFileName(V.GetValue<string>('file_path')), pUnit + '.pas') and
         (V.GetValue<Integer>('start_line') = 1) and (V.GetValue<string>('rule') = 'review-marker-unused') then
        Result:= 1;
  finally
    Root.Free;
  end;
end;

procedure TDLV230Markscope23Scope.Line1Unused(const pScope, pUnit: string; pExpected: Integer);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Json: string:= FAllOut;
  if pScope = 'file' then
    for var I: Integer:= 0 to High(UNITS) do
      if UNITS[I] = pUnit then Json:= FFileOut[I];
  Assert.AreEqual(pExpected, UnusedAtLine1(Json, pUnit), pScope + ' ' + pUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Markscope23Scope);

end.
